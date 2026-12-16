"""Fault-injecting proxy in front of Cozy (*.localtest.me) and the JMAP backend.

Pass-through by default. Tests add rules over /__gate/* (see drive_fault_gate.dart).
A rule matches on method, host, path prefix, query pairs and a body substring.
Every match is counted in `hits`; the rule acts on the first `times` matches (all when omitted).
Actions: count (forward), status (answer `status`), hold (park until released), rewrite.
Controls: POST drive/token (the Drive token), POST drive/delete?name= (remove a saved file from Drive).
"""
import http.client, itertools, json, re, sys, threading, time, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import gate_drive_files

COZY = ('cozyt', 8080)
JMAP = ('tmail-backend', 9081)
HOLD_TIMEOUT = 120
SECRET = re.compile(r'((?:id_token|access_token|refresh_token|session_code|password|token)"?\s*[:=]\s*"?)[^"&,}\s]+')
NO_BODY = {204, 304}
HOP = {'connection', 'transfer-encoding', 'content-length', 'keep-alive'}
lock = threading.Lock()
rules = {}
ids = itertools.count(1)


class Rule:
    def __init__(self, spec):
        self.spec = spec
        self.hits = 0
        self.acted = 0
        self.parked = []  # Events of held requests
        self.released = False  # a request claimed before the release still gets woken
        self.dropped = False  # the rule was reset: a late release must not forward into the next test

    def matches(self, method, host, url, body):
        s = self.spec
        query = urllib.parse.parse_qs(url.query)
        pairs = all(query.get(k, [None])[0] == v for k, v in s.get('query', {}).items())
        return (s.get('method', method) == method
                and s.get('host', '') in host
                and url.path.startswith(s.get('path', ''))
                and pairs
                and s.get('body', '') in body.decode('utf-8', 'replace'))

    def claim(self):
        """Counts the match; true while the rule still has acts left."""
        self.hits += 1
        times = self.spec.get('times')
        if times is not None and self.acted >= times:
            return False
        self.acted += 1
        return True

    def park(self):
        event = threading.Event()
        with lock:
            if self.released:
                event.set()
            self.parked.append(event)
        return event

    def release(self):
        with lock:
            self.released = True
            events = list(self.parked)
        for event in events:
            event.set()

    def state(self):
        return {'hits': self.hits, 'held': bool(self.parked)}


def find_rule(method, host, url, body):
    with lock:
        for rule in rules.values():
            if rule.matches(method, host, url, body) and rule.claim():
                return rule
    return None


def add_rule(body):
    rule_id = str(next(ids))
    with lock:
        rules[rule_id] = Rule(json.loads(body or b'{}'))
    return rule_id


def reset_rules():
    with lock:
        gone = list(rules.values())
        rules.clear()
    for rule in gone:
        rule.dropped = True
        rule.release()


def scrub(text):  # the trace reaches CI logs, so it never carries a credential
    return SECRET.sub(r'\1***', text)


def merge_attributes(data, merge):
    try:
        doc = json.loads(data)
        doc.setdefault('data', {}).setdefault('attributes', {}).update(merge)
        return json.dumps(doc).encode()
    except (ValueError, AttributeError):
        return data


def upstream_for(host):
    return JMAP if host.startswith('jmap.') else COZY


def fetch(host, request):  # request = (command, path, headers, body); None when upstream is down
    conn = http.client.HTTPConnection(*upstream_for(host), timeout=120)
    try:
        conn.request(request[0], request[1], request[3], request[2])
        resp = conn.getresponse()
        return resp.status, resp.getheaders(), resp.read()
    except OSError:
        return None
    finally:
        conn.close()


def is_bodyless(method, status):
    return method == 'HEAD' or status in NO_BODY or status < 200


class Gate(BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def log_message(self, *args):
        pass

    def _reply(self, code, body=b'', ctype=None, cors=False):
        self.send_response(code)
        origin = self.headers.get('Origin')
        if cors and origin:  # a browser page only reads an injected answer when it is allowed to
            self.send_header('Access-Control-Allow-Origin', origin)
            self.send_header('Access-Control-Allow-Credentials', 'true')
            self.send_header('Vary', 'Origin')
        if ctype:
            self.send_header('Content-Type', ctype)
        if code in NO_BODY:
            return self.end_headers()
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _json(self, code, obj, cors=False):
        self._reply(code, json.dumps(obj).encode(), 'application/json', cors)

    def _body(self):
        if 'chunked' not in self.headers.get('Transfer-Encoding', '').lower():
            return self.rfile.read(int(self.headers.get('Content-Length') or 0))
        chunks = []
        while size := int(self.rfile.readline().split(b';')[0], 16):
            chunks.append(self.rfile.read(size))
            self.rfile.readline()
        self.rfile.readline()
        return b''.join(chunks)

    def do_GET(self):
        self._handle(b'')

    do_HEAD = do_OPTIONS = do_GET
    do_DELETE = do_PUT = do_PATCH = do_POST = lambda self: self._handle(self._body())

    def _handle(self, body):
        url = urllib.parse.urlsplit(self.path)
        if url.path.startswith('/__gate/'):
            return self._control(url, body)
        host = self.headers.get('Host', '')
        self.started = time.monotonic()
        print(self.command, host, scrub(self.path), scrub(body[:200].decode('utf-8', 'replace')),
              file=sys.stderr, flush=True)
        rule = find_rule(self.command, host, url, body)
        action = rule.spec.get('action', 'status' if 'status' in rule.spec else 'count') if rule else 'count'
        getattr(self, f'_act_{action}')(rule, host, body)

    def _act_count(self, rule, host, body, merge=None):
        headers = {k: v for k, v in self.headers.items() if k.lower() not in HOP}
        if merge:  # a gzip body cannot be merged into
            headers['Accept-Encoding'] = 'identity'
        result = fetch(host, (self.command, self.path, headers, body))
        if result is None:
            return self._reply(502)
        status, resp_headers, data = result
        data = merge_attributes(data, merge) if merge else data
        print('  ->', status, len(data), f'{(time.monotonic() - self.started) * 1000:.0f}ms',
              file=sys.stderr, flush=True)
        self._send_upstream(status, resp_headers, data)

    def _send_upstream(self, status, headers, data):
        self.send_response(status)
        for k, v in headers:
            if k.lower() not in HOP:
                self.send_header(k, v)
        if is_bodyless(self.command, status):
            return self.end_headers()
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        try:
            self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError):  # the client gave up first
            pass

    def _act_status(self, rule, host, body):
        print('  => injected', rule.spec.get('status', 503), file=sys.stderr, flush=True)
        self._json(rule.spec.get('status', 503), rule.spec.get('payload', {}), cors=True)

    def _act_rewrite(self, rule, host, body):
        self._act_count(rule, host, body, merge=rule.spec.get('rewrite', {}))

    def _act_hold(self, rule, host, body):
        parked = rule.park()
        # A request nobody releases still ends, so a failed test cannot leak a thread.
        parked.wait(HOLD_TIMEOUT)
        with lock:
            rule.parked.remove(parked)
        if rule.spec.get('release') == 'forward' and not rule.dropped:
            return self._act_count(rule, host, body)
        self._act_status(rule, host, body)

    def _control(self, url, body):
        route = f'{self.command} {url.path[len("/__gate/"):]}'
        for pattern, handler in CONTROL:
            found = pattern.fullmatch(route)
            if found:
                return handler(self, found, body)
        self._reply(404)

    def _probe(self, found, body):
        self.send_response(404)
        self.send_header('X-Fault-Gate', '1')
        self.send_header('Content-Length', '0')
        self.end_headers()

    def _add(self, found, body):
        self._json(200, {'id': add_rule(body)})

    def _reset(self, found, body):
        reset_rules()
        self._reply(204)

    def _state(self, found, body):
        rule = rules.get(found[1])
        if rule is None:
            return self._reply(404)
        self._json(200, rule.state())

    def _drive_token(self, found, body):
        gate_drive_files.set_token(body)
        self._reply(204)

    def _drive_delete(self, found, body):
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(self.path).query)
        name = query.get('name', [''])[0]
        self._reply(gate_drive_files.delete(fetch, name))

    def _release(self, found, body):
        rule = rules.get(found[1])
        if rule is None:
            return self._reply(404)
        rule.release()
        self._reply(204)


CONTROL = [
    (re.compile(r'POST rules'), Gate._add),
    (re.compile(r'POST reset'), Gate._reset),
    (re.compile(r'GET rules/none'), Gate._probe),
    (re.compile(r'GET rules/(\d+)'), Gate._state),
    (re.compile(r'POST rules/(\d+)/release'), Gate._release),
    (re.compile(r'POST drive/token'), Gate._drive_token),
    (re.compile(r'POST drive/delete'), Gate._drive_delete),
]

print('gate up', flush=True)
ThreadingHTTPServer(('0.0.0.0', 8080), Gate).serve_forever()

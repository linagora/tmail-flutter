"""Host helper for the Drive IT: the emulator reaches it at http://10.0.2.2:8098.

POST /reset  puts the stack back in a known state (gate rules, Drive files, the gate's Drive token, Chrome).
POST /verify checks the DRIVE_IT_EXPECT lines in the body against Drive.
POST /verify-nothing-saved is the same for a test that saves nothing (the smoke test).
POST /session answers with OIDC tokens of user1, so a test can start signed in.
Single-threaded: one test talks to it at a time. Nothing from a body reaches a command line
except the path of a temp file this script names.
"""
import itertools
import os
import pathlib
import subprocess
import sys
import urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

HERE = pathlib.Path(__file__).resolve().parent
WORK = pathlib.Path(os.environ['IT_WORK'])
GATE_RESET = 'http://127.0.0.1:8099/__gate/reset'
TIMEOUT = 180
counter = itertools.count(1)
# Loopback only: never route through an env proxy, like the curl calls' --noproxy.
DIRECT = urllib.request.build_opener(urllib.request.ProxyHandler({}))


def run(command):
    """None on success, else the tail of the output. The output also goes to the agent log."""
    script = pathlib.Path(command[1]).name
    try:
        done = subprocess.run(command, capture_output=True, text=True, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return f'{script} timed out after {TIMEOUT}s'
    output = (done.stdout + done.stderr).strip()
    if output:
        print(f'{script}: {output}', file=sys.stderr, flush=True)
    if done.returncode == 0:
        return None
    tail = '\n'.join(output.splitlines()[-40:])
    return tail or f'{script} exited with status {done.returncode}'


def reset_gate():
    request = urllib.request.Request(GATE_RESET, method='POST')
    try:
        with DIRECT.open(request, timeout=10):
            return None
    except OSError as error:
        return f'The fault gate is down: {error}'


def reset(_body):
    # The gate rules go first: the Drive reset runs through the gate.
    return (reset_gate()
            or run(['bash', str(HERE / 'drive-reset.sh')])
            or run(['bash', str(HERE / 'gate-token.sh')])
            or run(['bash', str(HERE / 'chrome-reset.sh')]))


def verify(body, require=True):
    lines = body.decode('utf-8', 'replace')
    expect = WORK / f'expect-{next(counter)}'
    expect.write_text(lines)
    flags = ['--require'] if require else []
    return run(['bash', str(HERE / 'drive-verify.sh'), *flags, str(expect)])


def verify_nothing_saved(body):
    return verify(body, require=False)


def session():
    """(tokens, None) or (None, error). Unlike run(), the output never reaches the agent log."""
    try:
        done = subprocess.run(['bash', str(HERE / 'oidc-session.sh')], capture_output=True, timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        return None, f'oidc-session.sh timed out after {TIMEOUT}s'
    if done.returncode != 0:
        error = done.stderr.decode('utf-8', 'replace').strip()
        print(f'oidc-session.sh: {error}', file=sys.stderr, flush=True)
        return None, error or f'oidc-session.sh exited with status {done.returncode}'
    return done.stdout, None


ROUTES = {'/reset': reset, '/verify': verify, '/verify-nothing-saved': verify_nothing_saved}


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        self.send_response(204 if self.path == '/health' else 404)
        self.end_headers()

    def _session(self):
        tokens, error = session()
        body = tokens if error is None else error.encode()
        self.send_response(200 if error is None else 500)
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        if self.path == '/session':
            self._session()
            return
        handler = ROUTES.get(self.path)
        body = self.rfile.read(min(int(self.headers.get('Content-Length') or 0), 1 << 20))
        error = handler(body) if handler else 'Unknown route'
        self.send_response(404 if handler is None else 500 if error else 204)
        self.end_headers()
        if error:
            self.wfile.write(error.encode())

    def log_message(self, fmt, *args):
        print(fmt % args, file=sys.stderr, flush=True)


if __name__ == '__main__':
    HTTPServer(('127.0.0.1', 8098), Handler).serve_forever()

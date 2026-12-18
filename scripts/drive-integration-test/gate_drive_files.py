"""Drive file control for the fault gate: tests trash a file to simulate a user removing it in Drive."""
import json
import urllib.parse

DRIVE_HOST = 'user1.localtest.me'
token = None
FOLDER = '/Downloads/Mail'


def set_token(body):  # bytes from run.sh; never printed
    global token
    token = body.decode().strip() or None


def delete(fetch, name):
    """Trashes /Downloads/Mail/<name>, as a user deleting it in Drive. Returns an HTTP status: 204 trashed, 400 bad name, 404 absent, 409 no token, 502 Drive error."""
    if not _valid_name(name):
        return 400
    if not token:
        return 409
    auth = {'Host': DRIVE_HOST, 'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.api+json'}
    status, file_id = _lookup_id(fetch, auth, name)
    if file_id is None:
        return status
    return _trash(fetch, auth, file_id)


def _valid_name(name):
    return bool(name) and '/' not in name and '..' not in name


def _lookup_id(fetch, auth, name):
    """(status, quoted id); id is None when the file is absent (404) or Drive fails (502)."""
    path = urllib.parse.quote(f'{FOLDER}/{name}', safe='/')
    found = fetch(DRIVE_HOST, ('GET', f'/files/metadata?Path={path}', auth, b''))
    status = found[0] if found else None
    if status != 200:
        return (404 if status == 404 else 502), None
    try:
        return 200, urllib.parse.quote(json.loads(found[2])['data']['id'], safe='')
    except (ValueError, KeyError, TypeError):
        return 502, None


def _trash(fetch, auth, file_id):
    # Drive LOOKUP answers null for a trashed file (ADR-0121).
    return 204 if _succeeded(fetch(DRIVE_HOST, ('DELETE', f'/files/{file_id}', auth, b''))) else 502


def _succeeded(response):
    return response is not None and response[0] < 300

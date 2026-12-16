"""Drive file control for the fault gate: tests delete a file to simulate a user removing it in Drive."""
import json
import urllib.parse

DRIVE_HOST = 'user1.localtest.me'
token = None
FOLDER = '/Downloads/Mail'


def set_token(body):  # bytes from run.sh; never printed
    global token
    token = body.decode().strip() or None


def delete(fetch, name):
    """Removes /Downloads/Mail/<name>. Returns an HTTP status: 204 deleted, 400 bad name, 404 absent, 409 no token, 502 Drive error."""
    if not name or '/' in name or '..' in name:
        return 400
    if not token:
        return 409
    auth = {'Host': DRIVE_HOST, 'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.api+json'}
    path = urllib.parse.quote(f'{FOLDER}/{name}', safe='/')
    found = fetch(DRIVE_HOST, ('GET', f'/files/metadata?Path={path}', auth, b''))
    if found is None or found[0] not in (200, 404):
        return 502
    if found[0] == 404:
        return 404
    try:
        file_id = urllib.parse.quote(json.loads(found[2])['data']['id'], safe='')
    except (ValueError, KeyError, TypeError):
        return 502
    # Trash, then destroy: a trashed file could still answer a LOOKUP.
    for target in (f'/files/{file_id}', f'/files/trash/{file_id}'):
        done = fetch(DRIVE_HOST, ('DELETE', target, auth, b''))
        if done is None or done[0] >= 300:
            return 502
    return 204

import socket, struct, sys
IP = sys.argv[1]
UP = ('8.8.8.8', 53)
def qname(d):
    i, parts = 12, []
    while d[i]:
        n = d[i]; parts.append(d[i+1:i+1+n].decode()); i += n + 1
    return '.'.join(parts).lower(), i + 1
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(('0.0.0.0', 53))
print('dns up', IP, flush=True)
while True:
    d, a = s.recvfrom(2048)
    try:
        name, end = qname(d); qtype = struct.unpack('!H', d[end:end+2])[0]; print('q', a[0], name, qtype, flush=True)
        if name.endswith('.twake.local') or name.endswith('.localtest.me') or name in ('twake.local', 'localtest.me'):
            hdr = d[:2] + b'\x81\x80' + d[4:6] + (b'\x00\x01' if qtype == 1 else b'\x00\x00') + b'\x00\x00\x00\x00'
            body = d[12:end+4]
            ans = b'\xc0\x0c\x00\x01\x00\x01\x00\x00\x00\x3c\x00\x04' + socket.inet_aton(IP) if qtype == 1 else b''
            s.sendto(hdr + body + ans, a); print('local', name, flush=True)
        else:
            u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); u.settimeout(3); u.sendto(d, UP)
            s.sendto(u.recvfrom(2048)[0], a); u.close()
    except Exception as e:
        print('err', e, flush=True)

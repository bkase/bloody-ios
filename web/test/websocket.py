"""Just enough of RFC 6455 for tests: whole messages, both ends."""
import base64, hashlib, os, socket, struct, threading

TEXT, BINARY, CLOSE, PING, PONG = 1, 2, 8, 9, 10


def accept_key(key):
    return base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()


class Connection:
    """A WebSocket after the handshake. `masks` is true for the client's end."""

    def __init__(self, sock, reader, masks):
        self.sock, self.reader, self.masks = sock, reader, masks
        self.sending = threading.Lock()

    def send(self, data, kind=None):
        kind = kind or (TEXT if isinstance(data, str) else BINARY)
        if isinstance(data, str):
            data = data.encode()
        flag = 0x80 if self.masks else 0
        n = len(data)
        head = bytes([0x80 | kind])
        if n < 126:
            head += bytes([flag | n])
        elif n < 65536:
            head += struct.pack(">BH", flag | 126, n)
        else:
            head += struct.pack(">BQ", flag | 127, n)
        if self.masks:
            key = os.urandom(4)
            head += key
            data = _mask(data, key)
        with self.sending:
            self.sock.sendall(head + data)

    def receive(self):
        """The next message as str or bytes, or None when the other end is gone."""
        parts, kind = [], None
        while True:
            head = self._exactly(2)
            if head is None:
                return None
            n = head[1] & 127
            if n == 126:
                n = struct.unpack(">H", self._exactly(2))[0]
            elif n == 127:
                n = struct.unpack(">Q", self._exactly(8))[0]
            key = self._exactly(4) if head[1] & 0x80 else None
            data = self._exactly(n) if n else b""
            if data is None:
                return None
            if key:
                data = _mask(data, key)
            code = head[0] & 15
            if code == CLOSE:
                return None
            if code == PING:
                self.send(data, PONG)
                continue
            if code == PONG:
                continue
            kind = kind or code
            parts.append(data)
            if head[0] & 0x80:
                whole = b"".join(parts)
                return whole.decode() if kind == TEXT else whole

    def _exactly(self, n):
        try:
            data = self.reader.read(n)
        except (OSError, ValueError):
            return None
        return data if data is not None and len(data) == n else None

    def close(self):
        try:
            self.sock.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        self.sock.close()


def _mask(data, key):
    n = len(data)
    whole = int.from_bytes(data, "little") ^ int.from_bytes((key * (n // 4 + 1))[:n], "little")
    return whole.to_bytes(n, "little")


def connect(host, port, path):
    sock = socket.create_connection((host, port))
    key = base64.b64encode(os.urandom(16)).decode()
    sock.sendall((f"GET {path} HTTP/1.1\r\nHost: {host}:{port}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
                  f"Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n").encode())
    reader = sock.makefile("rb")
    status = reader.readline()
    if b"101" not in status:
        raise ConnectionError(status)
    while reader.readline() not in (b"\r\n", b""):
        pass
    return Connection(sock, reader, True)

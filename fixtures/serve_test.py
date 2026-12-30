#!/usr/bin/env python3
"""Tests `bloody serve` from the outside, as a browser would use it: real HTTP, a real WebSocket,
real app processes. Only the Python standard library. On Linux and on macOS.

    sh fixtures/guests/build.sh tap
    python3 -I fixtures/serve_test.py              all tests
    python3 -I fixtures/serve_test.py reload fork  those with these words in their names
"""

import base64, collections, ctypes, hashlib, json, os, random, re, resource, select, shutil, signal, socket, struct, subprocess, sys, tempfile, time

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLOODY = os.path.join(REPO, "build/bloody")
TAP = os.path.join(REPO, "build/guests/tap")
DARWIN = sys.platform == "darwin"

RUNNING, EXITED, STARTING, CRASHED = 1, 2, 3, 4
NOBODY = 0xFFFFFFFF
SLIDE, EXIT, ABORT, CRASH, HANG, MISUSE, OVERDO = range(7)


class Failure(Exception):
    pass


class Skip(Exception):
    """This machine has no way to test that."""


def check(ok, what):
    if not ok:
        raise Failure(what)


# ---- processes, as the system knows them ----

def children_of(server):
    """The launcher and the nodes of a server."""
    if DARWIN:
        # There a node is a child of the one it is a copy of, and of nobody we know when that has ended.
        # But all of them still have the command line of the server.
        mine = f"{BLOODY} serve {server.app} "
        rows = subprocess.run(["ps", "-A", "-ww", "-o", "pid=,command="], capture_output=True, text=True, errors="replace", check=True).stdout
        found = [row.strip().partition(" ") for row in rows.splitlines()]
        return [int(pid) for pid, _, command in found if command.lstrip().startswith(mine) and int(pid) != server.process.pid]
    with open(f"/proc/{server.process.pid}/task/{server.process.pid}/children") as f:
        return [int(p) for p in f.read().split()]


def is_there(pid):
    if DARWIN:
        try:
            os.kill(pid, 0)
        except (ProcessLookupError, PermissionError):
            return False  # Somebody else's has the number of one of ours that is gone.
        return True
    return os.path.exists(f"/proc/{pid}")


def darwin_usage(pid):
    """CPU time in nanoseconds and memory in bytes of a process, or None if it is gone."""
    lib = ctypes.CDLL(None)
    # A `struct rusage_info_v0`: 16 bytes, then numbers. The first two are times, the eighth is the footprint.
    info = (ctypes.c_uint64 * 12)()
    if lib.proc_pid_rusage(ctypes.c_int(pid), ctypes.c_int(0), info) != 0:
        return None
    base = (ctypes.c_uint32 * 2)()
    lib.mach_timebase_info(base)
    return (info[2] + info[3]) * base[0] // base[1], info[9]


def cpu_ns(pid):
    """0 for one that is gone."""
    if DARWIN:
        return (darwin_usage(pid) or (0, 0))[0]
    try:
        return int(open(f"/proc/{pid}/schedstat").read().split()[0])
    except FileNotFoundError:
        return 0


def listens_at(server):
    """The one address where a server listens to its port."""
    if DARWIN:
        rows = subprocess.run(["lsof", "-nP", "-a", "-p", str(server.process.pid), f"-iTCP:{server.port}", "-sTCP:LISTEN", "-Fn"],
                              capture_output=True, text=True).stdout.splitlines()
        return " ".join(row[1:] for row in rows if row.startswith("n"))
    return subprocess.run(["ss", "-Hltn", f"sport = :{server.port}"], capture_output=True, text=True).stdout.split()[3]


# ---- pictures ----

Picture = collections.namedtuple("Picture", "node version texts boxes images")


MARK = b"BDL2"
PUSH_ID, PUSH_MATRIX, PUSH_OPACITY, PUSH_RADIUS = 1, 2, 4, 16
LINE_MITER, LINE_DASHES, PART = 16, 32, 4


class Reader:
    """The small pieces of an encoded draw.List: see draw/src/list.blood."""

    def __init__(self, b, at):
        self.b, self.at = b, at

    def raw(self, form):
        v = struct.unpack_from("<" + form, self.b, self.at)
        self.at += struct.calcsize("<" + form)
        return v[0]

    def byte(self): return self.raw("B")
    def color(self): return self.raw("I")

    def whole(self):
        out = shift = 0
        while True:
            v = self.byte()
            out |= (v & 127) << shift
            if v < 128:
                return out
            shift += 7

    def number(self):
        n = self.whole()
        if n == 0:
            return self.raw("f")
        n -= 1
        return (-(n >> 1) - 1 if n & 1 else n >> 1) / 48

    def numbers(self, n): return [self.number() for _ in range(n)]

    def path(self):
        far = self.byte()
        while True:
            verb = self.byte()
            if verb == 255:
                return
            check(verb <= 4, "a path has only pieces we know")
            for _ in range(2 * {0: 1, 1: 1, 2: 3}.get(verb, 0)):
                self.raw("f") if far else self.whole()

    def paint(self):
        kind = self.byte()
        if kind == 0:
            self.color()
        elif kind == 1:
            self.byte(), self.numbers(8)
            for _ in range(self.whole()):
                self.number(), self.color()
        elif kind == 2:
            self.raw("Q"), self.numbers(6)
            flags = self.byte()
            self.color()
            if flags & PART:
                self.numbers(4)
        elif kind == 3:
            self.numbers(3), self.numbers(self.whole())
        elif kind == 4:
            self.whole(), self.whole(), self.numbers(self.whole())
            for _ in range(self.whole()):
                self.color()
        else:
            raise Failure("paint of kind %d" % kind)

    def line(self):
        flags = self.byte()
        self.number()
        if flags & LINE_MITER:
            self.number()
        if flags & LINE_DASHES:
            self.numbers(self.whole()), self.number()

    def filter(self):
        kind = self.byte()
        if kind in (0, 4):
            self.number()
        elif kind == 1:
            self.numbers(self.whole())
        elif kind in (2, 3):
            self.numbers(3 if kind == 2 else 2), self.color()
        else:
            raise Failure("filter of kind %d" % kind)


def read_picture(b):
    """The texts, rectangles and images of an encoded draw.List, with their place on the screen."""
    node, version = struct.unpack_from("<II", b, 1)
    check(b[9:13] == MARK, "a picture starts with its mark, not %r" % b[9:13])
    count = struct.unpack_from("<I", b, 21)[0]
    r = Reader(b, 25)
    texts, boxes, images, origin = [], [], [], [(0.0, 0.0)]
    for _ in range(count):
        kind = r.byte()
        ox, oy = origin[-1]
        if kind == 1:
            flags = r.byte()
            if flags & PUSH_ID:
                r.whole()
            x, y, _, _ = r.numbers(4)
            origin.append((ox + x, oy + y))
            r.numbers((4 if flags & PUSH_MATRIX else 0) + (1 if flags & PUSH_OPACITY else 0) + (1 if flags & PUSH_RADIUS else 0))
        elif kind == 2:
            origin.pop()
        elif kind == 3:
            x, y, w, h, _ = r.numbers(5)
            boxes.append((ox + x, oy + y, w, h, r.color()))
        elif kind in (4, 5, 9):
            r.numbers(6), r.color()
        elif kind == 6:
            r.numbers(3), r.whole(), r.color()
            n = r.whole()
            texts.append(b[r.at:r.at + n].decode())
            r.at += n
        elif kind == 7:
            r.number(), r.color(), r.path()
        elif kind == 8:
            r.numbers(9), r.color(), r.color()
        elif kind == 10:
            r.numbers(4)
            images.append(r.raw("Q"))
        elif kind == 11:
            origin.append((ox, oy))
            r.number(), r.whole()
            for _ in range(r.whole()):
                r.filter()
        elif kind in (12, 13):
            origin.append((ox, oy))
            r.path()
        elif kind in (14, 15):
            r.path(), r.paint()
        elif kind == 16:
            r.path(), r.line(), r.paint()
        elif kind == 17:
            origin.append((ox, oy))
            r.numbers(r.whole())
        elif kind == 18:
            r.numbers(4), r.raw("Q"), r.color(), r.whole()
            for _ in range(r.whole()):
                r.whole()
            for _ in range(r.whole()):
                r.whole(), r.whole(), r.whole()
        else:
            raise Failure("operation of kind %d" % kind)
    check(r.at == len(b), "a picture ends where its last operation does")
    return Picture(node, version, texts, boxes, images)


# ---- clients ----

def request(port, target, headers=(), method="GET", host=None):
    """One HTTP request on a connection of its own: status, headers, body."""
    with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
        lines = [f"{method} {target} HTTP/1.1", f"Host: {host or f'localhost:{port}'}", "Connection: close", *headers]
        s.sendall(("\r\n".join(lines) + "\r\n\r\n").encode())
        data = b""
        while chunk := s.recv(65536):
            data += chunk
    head, _, body = data.partition(b"\r\n\r\n")
    first, *rest = head.decode().split("\r\n")
    return int(first.split()[1]), {k.lower(): v for k, v in (l.split(": ", 1) for l in rest)}, body


class Canvas:
    """The browser's end of the WebSocket. Keeps the newest of everything it hears."""

    def __init__(self, port, origin=None, host=None, watch=(0,)):
        self.sock = socket.create_connection(("127.0.0.1", port), timeout=5)
        self.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        host = host or f"localhost:{port}"
        origin = f"http://{host}" if origin is None else origin
        key = base64.b64encode(os.urandom(16)).decode()
        lines = ["GET /ws HTTP/1.1", f"Host: {host}", "Upgrade: websocket", "Connection: keep-alive, Upgrade",
                 "Sec-WebSocket-Version: 13", f"Sec-WebSocket-Key: {key}"]
        if origin:
            lines.append(f"Origin: {origin}")
        self.sock.sendall(("\r\n".join(lines) + "\r\n\r\n").encode())
        data = b""
        while b"\r\n\r\n" not in data:
            chunk = self.sock.recv(4096)
            check(chunk, "the server answers the handshake")
            data += chunk
        head, _, self.raw = data.partition(b"\r\n\r\n")
        self.raw = bytearray(self.raw)
        self.status_line = head.decode().split("\r\n")[0]
        if " 101 " not in self.status_line:
            return
        accept = base64.b64encode(hashlib.sha1((key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest())
        check(accept in head, "the handshake is answered with the right key")
        self.nodes, self.pictures, self.logs, self.outlines, self.images = {}, {}, collections.defaultdict(str), {}, {}
        self.gone, self.pongs, self.closed, self.status = set(), [], None, None
        self.seen = collections.Counter()
        self.first_picture = {}
        while self.take():
            pass
        for n in watch:
            self.watch(n)

    def frame(self, opcode, payload, final=True):
        mask = os.urandom(4)
        n = len(payload)
        size = bytes([0x80 | n]) if n < 126 else b"\xfe" + struct.pack(">H", n) if n < 65536 else b"\xff" + struct.pack(">Q", n)
        body = bytes(c ^ mask[i % 4] for i, c in enumerate(payload))
        self.sock.sendall(bytes([opcode | (0x80 if final else 0)]) + size + mask + body)

    def send(self, payload):
        self.frame(2, payload)

    def event(self, node, kind, x=0, y=0, code=0):
        self.send(struct.pack("<BIBBffffI", 1, node, kind, 0, x, y, 0, 0, code))

    def tap(self, node, x=200, y=200):
        self.event(node, 1, x, y)
        self.event(node, 3, x, y)

    def press(self, node, button):
        self.tap(node, 200, 440 + button * 60 + 20)

    def fork(self, node, count=1):
        self.send(struct.pack("<BII", 2, node, count))

    def close_node(self, node):
        self.send(struct.pack("<BI", 3, node))

    def watch(self, node, on=True):
        self.until(lambda: node in self.nodes, f"node {node}")
        self.send(struct.pack("<BIB", 4, node, on))

    def outline(self, node):
        self.outlines.pop(node, None)
        self.send(struct.pack("<BI", 5, node))
        self.until(lambda: node in self.outlines, f"the outline of node {node}")
        return self.outlines[node]

    def restart(self, node):
        self.send(struct.pack("<BI", 6, node))

    def read(self, wait, most=1 << 20):
        """Handles whatever arrives within `wait` seconds of now, or at once if there is some."""
        if select.select([self.sock], [], [], max(wait, 0))[0]:
            data = self.sock.recv(most)
            if not data:
                self.closed = self.closed or "hung up"
            self.raw += data
        while self.take():
            pass

    def take(self):
        if len(self.raw) < 2:
            return False
        n, at = self.raw[1], 2
        if n == 126:
            n, at = struct.unpack_from(">H", self.raw, 2)[0] if len(self.raw) >= 4 else 1 << 60, 4
        elif n == 127:
            n, at = struct.unpack_from(">Q", self.raw, 2)[0] if len(self.raw) >= 10 else 1 << 60, 10
        if len(self.raw) < at + n:
            return False
        opcode, body = self.raw[0] & 15, bytes(self.raw[at:at + n])
        del self.raw[:at + n]
        if opcode == 8:
            self.closed = struct.unpack(">H", body[:2])[0]
        elif opcode == 9:
            self.frame(10, body)
        elif opcode == 10:
            self.pongs.append(body)
        else:
            check(opcode == 2, "the server speaks in whole binary messages")
            self.hear(body)
        return True

    def hear(self, b):
        kind = b[0]
        self.seen[kind] += 1
        if kind == 1:
            node, parent, state, fork_us, private_kb = struct.unpack_from("<IIBII", b, 1)
            self.nodes[node] = dict(parent=parent, state=state, fork_us=fork_us, private_kb=private_kb, name=b[18:].decode())
        elif kind == 2:
            p = read_picture(b)
            check(p.node not in self.pictures or p.version >= self.pictures[p.node].version, "picture numbers never go back")
            check(all(i in self.images for i in p.images), "an image comes before the picture that needs it")
            self.pictures[p.node] = p
            self.first_picture.setdefault(p.node, time.monotonic())
            self.seen["picture", p.node] += 1
        elif kind == 3:
            node = struct.unpack_from("<I", b, 1)[0]
            self.gone.add(node)
            self.nodes.pop(node, None)
        elif kind == 4:
            self.outlines[struct.unpack_from("<I", b, 1)[0]] = json.loads(b[5:])
        elif kind == 5:
            self.logs[struct.unpack_from("<I", b, 1)[0]] += b[5:].decode()
        elif kind == 6:
            hash = struct.unpack_from("<Q", b, 1)[0]
            check(hash not in self.images, "an image comes once per connection")
            self.images[hash] = b[9:]
        elif kind == 7:
            self.status = json.loads(b[1:])
        else:
            raise Failure(f"unknown message kind {kind}")

    def until(self, done, what, limit=10):
        end = time.monotonic() + limit
        while not done():
            left = end - time.monotonic()
            if left <= 0 or (self.closed and not select.select([self.sock], [], [], 0)[0]):
                raise Failure(f"waited in vain for {what}; closed: {self.closed}, status: {self.status}, "
                              f"texts: { {n: p.texts[:1] for n, p in list(self.pictures.items())[:5]} }")
            self.read(left)

    def quiet(self, seconds):
        """Listens for a while."""
        end = time.monotonic() + seconds
        while (left := end - time.monotonic()) > 0:
            self.read(left)

    def text(self, node):
        return self.pictures[node].texts[0] if node in self.pictures else None

    def shows(self, node, text, limit=10):
        self.until(lambda: self.text(node) == text, f"node {node} to show {text!r}, not {self.text(node)!r}", limit)

    def square(self, node):
        """Where the moving square is."""
        return next(x for x, y, w, h, color in self.pictures[node].boxes if color == 0x0A84FFFF)

    def close(self):
        self.sock.close()


class Server:
    """A running `bloody serve`. Unless told where the app is, it gets a copy of `binary` that a
    test may replace."""

    running = []

    def __init__(self, folder, *options, binary=TAP, app=None):
        self.folder = folder
        self.app = app or os.path.join(folder, "tap")
        if not app:
            shutil.copy(binary, self.app)
        self.web = os.path.join(folder, "web")
        os.makedirs(self.web, exist_ok=True)
        self.process = subprocess.Popen([BLOODY, "serve", self.app, "--port", "0", "--web", self.web, *options],
                                        stderr=subprocess.PIPE, env={**os.environ, "TMPDIR": folder})
        Server.running.append(self)
        line = b""
        while b"http://" not in line:
            line = self.process.stderr.readline()
            check(line, "the server starts")
        self.port = int(re.search(rb":(\d+)/", line)[1])
        os.set_blocking(self.process.stderr.fileno(), False)

    def children(self):
        return children_of(self)

    def cpu(self):
        """CPU time of the server and all its processes, in seconds."""
        return sum(cpu_ns(p) for p in [self.process.pid, *self.children()]) / 1e9

    def abandon(self):
        """For when a test failed: says what the server said, and ends it."""
        self.process.kill()
        self.process.wait()
        said = (self.process.stderr.read() or b"").decode()
        if said:
            print("    the server said: " + said.strip().replace("\n", "\n        ")[:2000])
        Server.running.remove(self)

    def stop(self):
        """Ends the server, and checks that it cleans up."""
        children = self.children() if self.process.poll() is None else []
        self.process.send_signal(signal.SIGTERM)
        check(self.process.wait(10) == 0, "the server ends when asked")
        end = time.monotonic() + 5
        while left := [p for p in children if is_there(p)]:
            check(time.monotonic() < end, f"no process stays behind: {len(left)}")
            time.sleep(0.01)
        check(not [f for f in os.listdir(self.folder) if f.startswith("bloody-")], "the server removes its copies of the app")
        Server.running.remove(self)


def copy_sources(folder, guest="tap"):
    """A small project of its own around tap.m or another guest, to edit and build."""
    guests = os.path.join(folder, "fixtures/guests")
    os.makedirs(guests)
    os.makedirs(os.path.join(folder, "build"))
    for f in ["build.sh", guest + ".m"]:
        shutil.copy(os.path.join(REPO, "fixtures/guests", f), guests)
    os.symlink(os.path.join(REPO, "fixtures/guests/sdk"), os.path.join(guests, "sdk"))
    os.symlink(BLOODY, os.path.join(folder, "build/bloody"))
    return guests


def build_variant(folder, *changes, guest="tap"):
    """Builds tap.m, or another guest, with some text replaced. Returns the path of the binary."""
    folder = tempfile.mkdtemp(dir=folder)
    guests = copy_sources(folder, guest)
    edit(os.path.join(guests, guest + ".m"), *changes)
    subprocess.run(["sh", os.path.join(guests, "build.sh"), guest], check=True, timeout=60)
    return os.path.join(folder, "build/guests", guest)


def edit(path, *changes):
    text = open(path).read()
    for old, new in changes:
        check(old in text, f"{old!r} is in {path}")
        text = text.replace(old, new)
    with open(path, "w") as f:
        f.write(text)


WORD = ('word = "Taps"', 'word = "Count"')

# ---- tests: each takes a fresh folder ----

def test_static_files(folder):
    s = Server(folder)
    os.makedirs(os.path.join(s.web, "deep"))
    files = {"index.html": ("text/html; charset=utf-8", b"<!doctype html>hello"), "viewer.wasm": ("application/wasm", os.urandom(300_000)),
             "deep/shim.js": ("text/javascript; charset=utf-8", b"1"), "a b.css": ("text/css; charset=utf-8", b"")}
    for name, (_, body) in files.items():
        open(os.path.join(s.web, name), "wb").write(body)
    for name, (kind, body) in files.items():
        got = request(s.port, "/" + name.replace(" ", "%20") + "?x=1")
        check((got[0], got[1]["content-type"], got[2]) == (200, kind, body), f"{name} is served: {got[0]}, {got[1]}")
    check(request(s.port, "/")[2] == files["index.html"][1], "/ is index.html")
    status, headers, body = request(s.port, "/index.html", method="HEAD")
    check((status, headers["content-length"], body) == (200, "20", b""), "HEAD has no body")
    status, headers, body = request(s.port, "/none", method="HEAD")
    check((status, body) == (404, b"") and int(headers["content-length"]) > 0, "nor has one for what is not there")

    open(os.path.join(folder, "secret"), "w").write("secret")
    os.symlink(os.path.join(folder, "secret"), os.path.join(s.web, "link"))
    for target in ["/../secret", "/%2e%2e/secret", "/deep/../../secret", "/..%2fsecret", "/link", "//etc/passwd", "/deep", "/none", "/%00", "/\\..\\secret"]:
        status, _, body = request(s.port, target)
        check(status in (400, 404) and b"secret" not in body, f"{target} leads nowhere: {status}")
    check(request(s.port, "/", method="POST")[0] == 405, "only GET")

    # Fonts for other scripts come from wherever this machine keeps them: the server of the page has none.
    status, headers, body = request(s.port, "/fonts/script-0")
    check(status == 404 or (status, headers["content-type"]) == (200, "font/ttf") and body[:4] in (b"\0\1\0\0", b"OTTO", b"ttcf"),
          f"a font for Greek and Cyrillic, or none: {status}")
    head = request(s.port, "/fonts/script-0", method="HEAD")
    check((head[0], head[2]) == (status, b"") and (status == 404 or head[1]["content-length"] == str(len(body))), "HEAD of a font")
    for target in ["/fonts/script-", "/fonts/script-x", "/fonts/script-99999999999999999999", "/fonts/script-0/../../secret"]:
        status, _, body = request(s.port, target)
        check(status in (200, 400, 404) and b"secret" not in body, f"{target} leads nowhere: {status}")

    # Several requests on one connection, in pieces.
    with socket.create_connection(("127.0.0.1", s.port), timeout=5) as c:
        one = f"GET /deep/shim.js HTTP/1.1\r\nHost: localhost:{s.port}\r\n\r\n".encode()
        for part in [one[:7], one[7:] + one + one[:30], one[30:]]:
            c.sendall(part)
            time.sleep(0.02)
        data = b""
        while data.count(b"200 OK") < 3 or not data.endswith(b"\r\n\r\n1"):
            data += c.recv(4096)
    s.stop()


def test_strangers_are_refused(folder):
    s = Server(folder)
    for origin in ["http://evil.example", "https://localhost.evil.example", "null", f"http://localhost:{s.port + 1}"]:
        check(" 403 " in Canvas(s.port, origin=origin).status_line, f"a page from {origin} is refused")
    # A name that another site points at this machine (DNS rebinding).
    check(" 403 " in Canvas(s.port, host="evil.example", origin="http://evil.example").status_line, "an unknown host is refused")
    check(request(s.port, "/", host="evil.example")[0] == 403, "an unknown host gets no file")
    for host in [f"127.0.0.1:{s.port}", f"localhost:{s.port}", f"[::1]:{s.port}"]:
        check(" 101 " in Canvas(s.port, host=host).status_line, f"{host} is accepted")
    listening = listens_at(s)
    check(listening == f"127.0.0.1:{s.port}", f"it listens on this machine only: {listening}")
    s.stop()


def test_websocket_rules(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    c.frame(9, b"are you there")
    c.until(lambda: c.pongs == [b"are you there"], "a pong")
    # One message in three fragments, with a ping in between.
    message = struct.pack("<BIBBffffI", 1, 0, 1, 0, 200, 200, 0, 0, 0)
    c.frame(2, message[:3], final=False)
    c.frame(0, message[3:20], final=False)
    c.frame(9, b"")
    c.frame(0, message[20:])
    c.shows(0, "Taps: 1")
    # Nonsense inside a proper message is ignored.
    for junk in [b"", b"\x01", b"\x63abc", struct.pack("<BII", 2, 77, 1), struct.pack("<BI", 3, 99), struct.pack("<BIB", 4, 99, 1), os.urandom(500)[:1] + b"\xff" * 499]:
        c.send(junk)
    c.tap(0)
    c.shows(0, "Taps: 2")
    c.frame(8, struct.pack(">H", 1000))
    c.until(lambda: c.closed == 1000, "a goodbye")
    # An unmasked frame is an error.
    c = Canvas(s.port)
    c.sock.sendall(b"\x82\x01\x00")
    c.until(lambda: c.closed == 1002, "a protocol error")
    c = Canvas(s.port)
    c.frame(1, b"text")
    c.until(lambda: c.closed == 1003, "a complaint about text")
    c = Canvas(s.port)
    c.shows(0, "Taps: 2")
    s.stop()


def test_picture_tap_outline_log(folder):
    began = time.monotonic()
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    print(f"    from starting the server to the first picture: {(time.monotonic() - began) * 1000:.0f} ms")
    check(c.nodes[0]["state"] == RUNNING and c.nodes[0]["parent"] == NOBODY and c.nodes[0]["name"] == "tap", f"node 0: {c.nodes[0]}")
    check(list(c.images.values())[0].startswith(b"\x89PNG"), "the image arrives as its file")
    began = time.monotonic()
    c.tap(0)
    c.shows(0, "Taps: 1")
    print(f"    from a tap to the picture of it: {(time.monotonic() - began) * 1000:.1f} ms")
    c.until(lambda: "ready\n" in c.logs[0] and "tapped 1\n" in c.logs[0], "the log")
    tree = c.outline(0)
    check([n["label"] for n in tree["children"]][:1] == ["Taps: 1"] and tree["frame"] == [0, 0, 402, 874], f"outline: {tree}")
    c.until(lambda: c.nodes[0]["private_kb"] > 0 and c.status["private_kb"] > 0, "the memory")
    check(c.status["app"] == "tap" and c.status["version"] == 1 and c.status["nodes"] == 1 and c.status["error"] == "", f"status: {c.status}")
    # A second browser sees the same.
    d = Canvas(s.port)
    d.shows(0, "Taps: 1")
    d.tap(0)
    c.shows(0, "Taps: 2")
    # One that does not watch gets no pictures, but one the moment it does.
    e = Canvas(s.port, watch=())
    e.until(lambda: 0 in e.nodes, "the node")
    c.tap(0)
    c.shows(0, "Taps: 3")
    e.quiet(0.1)
    check(not e.pictures, "nothing for who does not watch")
    e.watch(0)
    e.shows(0, "Taps: 3")
    # Nobody watches while things happen.
    for x in [c, d, e]:
        x.watch(0, False)
    c.quiet(0.05)
    for _ in range(5):
        c.tap(0)
    c.until(lambda: "tapped 8\n" in c.logs[0], "the taps nobody saw")
    c.watch(0)
    c.shows(0, "Taps: 8")
    s.stop()


def test_fork(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.tap(0)
    c.shows(0, "Taps: 2")
    c.fork(0)
    c.watch(1)
    c.shows(1, "Taps: 2")
    c.until(lambda: c.nodes[1]["state"] == RUNNING, "the fork")
    check(c.nodes[1]["parent"] == 0 and c.nodes[1]["fork_us"] > 0, f"node 1: {c.nodes[1]}")
    print(f"    a fork took {c.nodes[1]['fork_us']} us")
    c.tap(1)
    c.shows(1, "Taps: 3")
    c.quiet(0.05)
    check(c.text(0) == "Taps: 2", "the parent did not notice")
    c.tap(0)
    c.tap(0)
    c.shows(0, "Taps: 4")
    check(c.text(1) == "Taps: 3", "the child did not notice")
    c.fork(1)
    c.watch(2)
    c.shows(2, "Taps: 3")
    # Order holds: these taps are for the time before and after the fork.
    c.tap(2)
    c.fork(2)
    c.tap(2)
    c.watch(3)
    c.shows(2, "Taps: 5")
    c.shows(3, "Taps: 4")
    # And events for a node that is only just being made are not lost.
    c.fork(3)
    c.tap(4)
    c.tap(4)
    c.watch(4)
    c.shows(4, "Taps: 6")
    s.stop()


def test_100_forks(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    began = time.monotonic()
    c.fork(0, 100)
    for n in range(1, 101):
        c.watch(n)
    c.until(lambda: all(c.text(n) == "Taps: 1" for n in range(1, 101)), "100 forks")
    print(f"    100 forks, all on the screen: {(time.monotonic() - began) * 1000:.0f} ms")
    for n in range(1, 101):
        for _ in range(n % 4):
            c.tap(n)
    c.until(lambda: all(c.text(n) == f"Taps: {1 + n % 4}" for n in range(1, 101)), "each fork to count its own taps")
    c.quiet(0.05)
    check(c.text(0) == "Taps: 1", "the parent did not notice")
    c.tap(0)
    c.shows(0, "Taps: 2")
    c.quiet(1.5)
    print(f"    memory of its own per fork: {sum(c.nodes[n]['private_kb'] for n in range(1, 101)) / 100:.0f} KB")
    s.stop()


def test_1000_forks_and_limits(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    began = time.monotonic()
    c.fork(0, 1000)
    c.until(lambda: sum(n["state"] == RUNNING for n in c.nodes.values()) == 1001, "1,000 forks", 30)
    print(f"    1,000 forks running: {(time.monotonic() - began) * 1000:.0f} ms")
    c.quiet(2)
    before = s.cpu()
    c.quiet(1)
    print(f"    CPU of all 1,001 together, idle for a second: {(s.cpu() - before) * 1000:.2f} ms")
    check(s.cpu() - before < 0.005, "1,001 idle copies use no CPU")
    c.watch(1000)
    c.tap(1000)
    c.shows(1000, "Taps: 2")
    # More than a canvas may hold: it says so and goes on.
    c.fork(0, 1_000_000_000)
    c.until(lambda: "copies" in c.status["error"], "a word about the limit", 30)
    print(f"    asked for a billion: {c.status['error']!r}")
    c.until(lambda: not any(n["state"] == STARTING for n in c.nodes.values()), "all that were started", 60)
    print(f"    now {len(c.nodes)} nodes")
    c.tap(0)
    c.shows(0, "Taps: 2", 30)
    s.stop()


def test_close(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.fork(0)
    c.fork(1)
    c.watch(2)
    c.shows(2, "Taps: 0")
    before = len(s.children())
    c.close_node(1)
    c.until(lambda: 1 in c.gone, "node 1 to go")
    c.tap(2)
    c.shows(2, "Taps: 1")
    c.quiet(0.05)
    check(len(s.children()) == before - 1, "its process is gone")
    c.close_node(0)
    c.close_node(2)
    c.until(lambda: c.gone == {0, 1, 2}, "all to go")
    c.until(lambda: c.status["nodes"] == 0, "the count")
    # A new copy, from launch.
    c.fork(NOBODY)
    c.watch(3)
    c.shows(3, "Taps: 0")
    check(c.nodes[3]["parent"] == NOBODY, "it has no parent")
    d = Canvas(s.port, watch=())
    d.until(lambda: d.nodes, "the nodes")
    check(set(d.nodes) == {3}, "a new browser hears nothing of closed nodes")
    s.stop()


def test_restart(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    c.fork(0)
    c.watch(1)
    c.shows(1, "Taps: 1")
    c.restart(0)
    c.shows(0, "Taps: 0")
    c.tap(0)
    c.shows(0, "Taps: 1")
    c.press(1, CRASH)
    c.until(lambda: c.nodes[1]["state"] == CRASHED, "the crash")
    c.restart(1)
    c.shows(1, "Taps: 0")
    check(c.nodes[1]["state"] == RUNNING, "it runs again")
    s.stop()


def test_crashes_stay_alone(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    c.fork(0, 7)
    for n in range(1, 8):
        c.watch(n)
    c.until(lambda: all(c.text(n) == "Taps: 1" for n in range(1, 8)), "the forks")
    c.press(1, CRASH)
    c.press(2, ABORT)
    c.press(3, EXIT)
    c.press(4, MISUSE)
    c.press(5, HANG)
    c.press(7, OVERDO)
    c.until(lambda: [c.nodes[n]["state"] for n in (1, 2, 3, 4, 7)] == [CRASHED, CRASHED, EXITED, CRASHED, CRASHED], "their ends")
    c.until(lambda: c.logs[1] and c.logs[2] and "status 3" in c.logs[3] and c.logs[4] and c.logs[7], "why")
    for n in (1, 2, 3, 4, 7):
        print(f"    node {n}: " + c.logs[n].strip().replace("\n", "\n            "))
    check("write_to" in c.logs[1], "the log says where it crashed")
    check(c.nodes[5]["state"] == RUNNING, "an app that hangs is not dead")
    c.tap(0)
    c.tap(6)
    c.shows(0, "Taps: 2")
    c.shows(6, "Taps: 2")
    check(c.text(1) == "Taps: 1", "the last picture stays")
    c.close_node(5)
    c.until(lambda: 5 in c.gone, "the app that hangs to be closed")
    # A node killed from outside, as the kernel does when memory runs out; and one whose own
    # simulator breaks while the app is not running.
    for node, how, why in [(8, signal.SIGKILL, "killed"), (9, signal.SIGSEGV, "memory")]:
        before = set(s.children())
        c.fork(6)
        c.watch(node)
        c.until(lambda: c.nodes[node]["state"] == RUNNING, "a copy")
        os.kill((set(s.children()) - before).pop(), how)
        c.until(lambda: c.nodes[node]["state"] == CRASHED and why in c.logs[node], "the news of a dead node")
        print(f"    node {node}: " + c.logs[node].strip().replace("\n", "\n            "))
    # Nothing breaks when these are asked for more.
    c.fork(8)
    c.until(lambda: "node 8 has no process" in c.status["error"], "why it cannot be forked")
    c.tap(8)
    c.fork(1)
    c.watch(10)
    c.shows(10, "Taps: 1")
    c.until(lambda: c.nodes[10]["state"] == CRASHED, "a copy of a crashed app to be crashed")
    # The next build brings back what still has a past.
    shutil.copy(build_variant(folder, WORD, ("*p = 1;", ""), ("abort}", "leave}")), s.app)
    c.until(lambda: c.text(1) == c.text(10) == "Count: 1" and c.text(9) == c.text(0) == "Count: 2" and c.text(8) == "Count: 0", "the new build")
    c.until(lambda: [c.nodes[n]["state"] for n in (0, 1, 2, 4, 9)] == [RUNNING, RUNNING, EXITED, CRASHED, RUNNING], f"their states")
    c.tap(0)
    c.shows(0, "Count: 3")
    s.stop()


def test_hanging_app(folder):
    """One that never comes back must not keep the others from their new build."""
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.fork(0, 4)
    c.press(1, HANG)
    for _ in range(20):
        c.tap(1)
    c.watch(1)
    c.watch(2)
    c.shows(2, "Taps: 1")
    c.fork(1)
    c.quiet(0.2)
    new = build_variant(folder, WORD)
    began = time.monotonic()
    shutil.copy(new, s.app)
    c.shows(2, "Count: 1")
    print(f"    reload next to an app that hangs: {(time.monotonic() - began) * 1000:.0f} ms")
    c.tap(2)
    c.shows(2, "Count: 2")
    # Without the bug it gets to everything it was asked for.
    shutil.copy(build_variant(folder, ("for (;;)", "")), s.app)
    c.shows(1, "Taps: 21")
    s.stop()


def test_no_more_processes(folder):
    """The system refuses to make as many copies as asked for."""
    if DARWIN:
        raise Skip("macOS cannot limit the processes of another process (prlimit)")
    mine = sum(os.stat(f"/proc/{p}").st_uid == os.getuid() for p in os.listdir("/proc") if p.isdigit() and os.path.exists(f"/proc/{p}"))
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    # The limit counts threads of all this user's processes, so set it for the nodes only.
    for p in s.children():
        resource.prlimit(p, resource.RLIMIT_NPROC, (mine, mine))
    c.fork(0, 50)
    c.until(lambda: "no more processes" in c.status["error"], "a word about it")
    print(f"    {c.status['error']}")
    c.until(lambda: not any(n["state"] == STARTING for n in c.nodes.values()), "no node to be waited for")
    c.tap(0)
    c.shows(0, "Taps: 1")
    c.fork(NOBODY)
    c.quiet(0.2)
    s.stop()


def test_chaos(folder):
    """Many browsers doing anything at any time, builds coming in, nodes being killed."""
    new = build_variant(folder, WORD)
    last = build_variant(folder, (WORD[0], 'word = "Last"'))
    s = Server(folder)
    rng = random.Random(int(os.environ.get("SEED", "1")))
    browsers = [Canvas(s.port, watch=()) for _ in range(4)]
    did = collections.Counter()
    browsers[0].until(lambda: 0 in browsers[0].nodes and browsers[0].nodes[0]["state"] == RUNNING, "the app")
    end = time.monotonic() + 8
    while time.monotonic() < end:
        i = rng.randrange(len(browsers))
        c = browsers[i]
        c.read(0)
        node = rng.choice([*c.nodes, NOBODY, 9999])
        what = rng.choices(["tap", "slide", "crash", "fork", "close", "restart", "watch", "unwatch", "outline", "reload", "kill", "leave", "cut", "wait"],
                           [40, 5, 1, 6, 4, 3, 20, 5, 5, .5, 1, 1, 1, 8])[0]
        did[what] += 1
        if what == "tap":
            c.tap(node, rng.randrange(402), rng.randrange(400))
        elif what == "slide":
            c.press(node, SLIDE)
        elif what == "crash":
            c.press(node, rng.choice([EXIT, ABORT, CRASH, HANG, MISUSE, OVERDO]))
        elif what == "fork" and len(c.nodes) < 150:
            c.fork(node, rng.randrange(8))
        elif what == "close":
            c.close_node(node)
        elif what == "restart":
            c.restart(node)
        elif what in ("watch", "unwatch"):
            c.send(struct.pack("<BIB", 4, node, what == "watch"))
        elif what == "outline":
            c.send(struct.pack("<BI", 5, node))
        elif what == "reload":
            shutil.copy(rng.choice([new, TAP]), s.app)
        elif what == "kill" and s.children():
            try:
                os.kill(rng.choice(s.children()), rng.choice([signal.SIGKILL, signal.SIGSEGV]))
            except ProcessLookupError:
                pass
        elif what in ("leave", "cut"):
            if what == "cut":
                c.sock.sendall(b"\x82\xfe\x01")
            c.close()
            browsers[i] = Canvas(s.port, watch=())
        elif what == "wait":
            time.sleep(0.005)
    print("    " + ", ".join(f"{n} {w}" for w, n in did.most_common()))
    # One more build, which must get through whatever has happened to the nodes.
    c = Canvas(s.port, watch=())
    c.until(lambda: c.status, "how the server is doing")
    reloads = c.status["reloads"]
    shutil.copy(last, s.app)
    c.until(lambda: c.status["reloads"] > reloads, "the last build", 40)
    known = set(c.nodes)
    c.fork(NOBODY)
    c.until(lambda: set(c.nodes) - known, "a new node", 40)
    fresh = max(set(c.nodes) - known)
    c.watch(fresh)
    c.shows(fresh, "Last: 0", 40)
    check(not any(n["state"] == STARTING for n in c.nodes.values()), "no node waits for a process")
    end = time.monotonic() + 5
    while (left := len(s.children())) > len(c.nodes) + 1:
        check(time.monotonic() < end, f"no process without a node: {left} for {len(c.nodes)}")
        c.quiet(0.05)
    s.stop()


def test_idle_costs_nothing(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.fork(0, 20)
    for n in range(1, 21):
        c.watch(n)
    c.until(lambda: len(c.pictures) == 21, "21 pictures")
    c.quiet(1.5)
    before, heard = s.cpu(), sum(c.seen.values())
    c.quiet(1)
    used = s.cpu() - before
    print(f"    CPU of the server and 21 watched nodes over a second: {used * 1e6:.0f} us")
    check(used == 0, "idle means no CPU at all")
    check(sum(c.seen.values()) == heard, "and no messages")
    c.press(3, SLIDE)
    c.quiet(1)
    before = s.cpu()
    c.quiet(1)
    print(f"    the same with one animation running: {(s.cpu() - before) * 1000:.1f} ms")
    s.stop()


def test_animation_keeps_time(folder):
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    began = time.monotonic()
    c.press(0, SLIDE)
    c.quiet(2)
    before = c.seen["picture", 0]
    c.quiet(1)
    print(f"    pictures per second: {c.seen['picture', 0] - before}")
    check(45 <= c.seen["picture", 0] - before <= 63, "about 60 pictures a second")
    # Copies in the middle of the animation go on from where it is, and all of them at full speed.
    at = c.square(0)
    check(20 < at < 320, f"the square is on its way: {at}")
    c.fork(0, 8)
    for n in range(1, 9):
        c.watch(n)
    c.until(lambda: len(c.pictures) == 9, "the forks")
    check(all(at <= c.square(n) < at + 60 for n in range(1, 9)), "they continue where it was")
    c.press(4, SLIDE)
    c.quiet(1)
    before = dict(c.seen)
    c.quiet(1)
    rates = [c.seen["picture", n] - before["picture", n] for n in range(9)]
    print(f"    nine at once: {rates}")
    check(min(rates) > 35, "nine animations at once")
    check(c.square(4) < c.square(5) - 5, "the one that turned back goes the other way")
    others = [c.square(n) for n in range(9) if n != 4]
    check(max(others) - min(others) < 8, f"the others stay together: {others}")
    c.until(lambda: c.square(0) == 320, "the end of the animation", 20)
    took = time.monotonic() - began
    print(f"    the 20 s animation took {took:.2f} s")
    # On a machine with too much to do, an app falls behind rather than hurry.
    check(19.9 < took < (20.3 if os.getloadavg()[0] < os.cpu_count() else 30), "app time is real time")
    s.stop()


def test_slow_browser(folder):
    s = Server(folder)
    slow, quick = Canvas(s.port), Canvas(s.port)
    slow.shows(0, "Taps: 0")
    quick.shows(0, "Taps: 0")
    quick.fork(0, 40)
    for n in range(1, 41):
        quick.watch(n)
        slow.watch(n)
    quick.until(lambda: len(quick.pictures) == 41, "41 pictures")
    for n in range(41):
        quick.press(n, SLIDE)
    quick.quiet(1)
    # From here on, `slow` reads nothing.
    before, memory = quick.seen["picture", 0], server_memory(s)
    quick.quiet(4)
    rate = (quick.seen["picture", 0] - before) / 4
    grown = server_memory(s) - memory
    print(f"    next to a browser that reads nothing: {rate:.0f} pictures per second per node, server memory {grown:+d} KB")
    check(rate > 40, "the quick one does not notice")
    check(grown < 4096, "what the slow one misses is dropped, not kept")
    began = time.monotonic()
    quick.tap(0)
    quick.shows(0, "Taps: 1")
    # Once it reads again it is soon up to date.
    slow.shows(0, "Taps: 1", 5)
    print(f"    the slow one caught up in {(time.monotonic() - began) * 1000:.0f} ms, after {slow.seen['picture', 0]} pictures of node 0; the quick one saw {quick.seen['picture', 0]}")
    check(slow.seen["picture", 0] < quick.seen["picture", 0] / 2, "it skipped what was old")

    # One that reads, but not fast enough for 41 animations: 5 KB at a time, 40 times a second.
    lags, asked = [], None
    end = time.monotonic() + 4
    taps = 1
    while time.monotonic() < end:
        if asked is None:
            quick.tap(0)
            taps += 1
            asked = time.monotonic()
        slow.read(0, 5000)
        quick.quiet(0.025)
        if slow.text(0) == f"Taps: {taps}":
            lags.append(time.monotonic() - asked)
            asked = None
    print(f"    at 200 KB a second a tap is on the screen after {', '.join(f'{l * 1000:.0f}' for l in lags)} ms")
    check(len(lags) >= 3 and max(lags) < 1.5, "a slow browser is not far behind")
    s.stop()


def server_memory(s):
    if DARWIN:
        return darwin_usage(s.process.pid)[1] // 1024
    return int(re.search(r"RssAnon:\s+(\d+)", open(f"/proc/{s.process.pid}/status").read())[1])


def reloaded(c, count, limit=20):
    c.until(lambda: c.status["reloads"] == count and c.status["reload_ms"] > 0, f"reload {count}", limit)


def test_reload(folder):
    new = build_variant(folder, WORD)
    s = Server(folder)
    c = Canvas(s.port)
    for _ in range(3):
        c.tap(0)
    c.shows(0, "Taps: 3")
    c.fork(0)
    c.watch(1)
    c.tap(1)
    c.tap(1)
    c.shows(1, "Taps: 5")
    versions = {n: c.pictures[n].version for n in (0, 1)}
    began = time.monotonic()
    shutil.copy(new, s.app)
    c.shows(0, "Count: 3")
    c.shows(1, "Count: 5")
    seen = (time.monotonic() - began) * 1000
    reloaded(c, 1)
    print(f"    new code on the screen after {seen:.0f} ms; the server says {c.status['reload_ms']} ms")
    check(c.nodes[1]["parent"] == 0 and c.status["version"] == 2 and c.status["error"] == "", f"the tree stays: {c.nodes}, {c.status}")
    check(all(c.pictures[n].version > versions[n] for n in (0, 1)), "picture numbers go up")
    c.quiet(0.1)
    check(c.logs[0].count("tapped 1\n") == 1, "the log does not repeat itself")
    c.tap(0)
    c.tap(1)
    c.shows(0, "Count: 4")
    c.shows(1, "Count: 6")
    # Back again, this time by replacing the file as linkers do. Closed nodes stay closed.
    c.fork(1)
    c.close_node(1)
    c.watch(2)
    c.shows(2, "Count: 6")
    shutil.copy(TAP, s.app + ".new")
    os.rename(s.app + ".new", s.app)
    c.shows(0, "Taps: 4")
    c.shows(2, "Taps: 6")
    reloaded(c, 2)
    print(f"    and back in {c.status['reload_ms']} ms")
    check(set(c.nodes) == {0, 2}, f"nodes: {set(c.nodes)}")
    c.quiet(0.2)
    check(len(s.children()) == 3, f"only the new processes are left: {len(s.children())}")
    s.stop()


def test_reload_100_nodes(folder):
    new = build_variant(folder, WORD)
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    # A tree: ten branches with pasts of their own, and nine more from each of them.
    c.fork(0, 9)
    for n in range(10):
        for _ in range(n):
            c.tap(n)
        c.fork(n, 9)
    for n in range(10, 100):
        for _ in range(n % 3):
            c.tap(n)
    expected = {n: n if n < 10 else (n - 10) // 9 + n % 3 for n in range(100)}
    for n in range(1, 100):
        c.watch(n)
    c.until(lambda: all(c.text(n) == f"Taps: {t}" for n, t in expected.items()), "100 nodes")
    began = time.monotonic()
    shutil.copy(new, s.app)
    c.until(lambda: any((c.text(n) or "").startswith("Count") for n in expected), "the first new picture")
    first = time.monotonic() - began
    c.until(lambda: all(c.text(n) == f"Count: {t}" for n, t in expected.items()), "100 nodes with new code")
    every = time.monotonic() - began
    reloaded(c, 1)
    print(f"    100 nodes: first picture {first * 1000:.0f} ms, all {every * 1000:.0f} ms after the copy; the server says {c.status['reload_ms']} ms")
    check(every < 1, "100 nodes within a second")
    s.stop()


def test_reload_keeps_time(folder):
    """A replay ends up exactly where the app was, in the middle of an animation."""
    new = build_variant(folder, WORD)
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    c.press(0, SLIDE)
    c.quiet(1)
    c.fork(0)
    c.watch(1)
    c.quiet(1)
    c.press(1, SLIDE)
    c.quiet(2)
    before = c.square(0), c.square(1)
    began = time.monotonic()
    shutil.copy(new, s.app)
    c.shows(0, "Count: 0")
    c.shows(1, "Count: 0")
    gap = time.monotonic() - began
    after = c.square(0), c.square(1)
    print(f"    squares before {before[0]:.2f} {before[1]:.2f}, {gap * 1000:.0f} ms later {after[0]:.2f} {after[1]:.2f}")
    # It moves by at most 30 points a second.
    check(before[0] <= after[0] <= before[0] + 30 * (gap + 0.05), "the first goes on")
    check(before[1] >= after[1] >= before[1] - 30 * (gap + 0.05), "the second goes back")
    s.stop()


def test_reload_of_a_bundle(folder):
    new = build_variant(folder, WORD)
    app = os.path.join(folder, "Tap.app")

    def fill(binary):
        os.makedirs(app)
        shutil.copy(binary, os.path.join(app, "Tap"))
        with open(os.path.join(app, "Info.plist"), "w") as f:
            f.write('<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleExecutable</key><string>Tap</string></dict></plist>')

    fill(TAP)
    s = Server(folder, app=app)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    check(c.status["app"] == "Tap", f"the name: {c.status}")
    # In place.
    shutil.copy(new, os.path.join(app, "Tap"))
    c.shows(0, "Count: 1")
    reloaded(c, 1)
    # The whole app removed and written again, slowly, as a build does.
    shutil.rmtree(app)
    time.sleep(0.3)
    fill(TAP)
    c.shows(0, "Taps: 1")
    reloaded(c, 2)
    check(c.status["error"] == "", f"no complaint: {c.status}")
    s.stop()


def place(outline, label):
    """The middle of the first layer of an outline with this label."""
    if outline["hidden"]:
        return None
    if outline["label"] == label:
        x, y, w, h = outline["frame"]
        return x + w / 2, y + h / 2
    for child in outline["children"]:
        found = place(child, label)
        if found:
            return found


def reload_swiftui(folder, old, new, taps, word, start=0):
    """Runs the app `old`, taps on what has these labels, forks it, taps once more in one fork, and
    puts the app `new` in its place: every copy must be where it was, screen for screen. `word` is
    on the screen from the start, and the app needs `start` seconds to get ready."""
    app = os.path.join(folder, os.path.basename(old))
    shutil.copytree(old, app)
    s = Server(folder, app=app)
    c = Canvas(s.port)
    everywhere = lambda n: " ".join(c.pictures[n].texts) if n in c.pictures else ""
    c.until(lambda: word in everywhere(0), f"{word} on the screen, not {everywhere(0)!r}")
    c.quiet(start)

    def tap(node, label):
        at = place(c.outline(node), label)
        check(at, f"{label!r} is on the screen of node {node}")
        c.tap(node, *at)
        c.quiet(1.2)

    for label in taps[:-1]:
        tap(0, label)
    c.fork(0, 5)
    for n in range(1, 6):
        c.watch(n)
    c.until(lambda: len(c.pictures) == 6, "six pictures")
    tap(3, taps[-1])
    c.quiet(0.3)
    before = {n: sorted(c.pictures[n].texts) for n in range(6)}
    check(before[3] != before[0] and before[1] == before[0], f"one fork is somewhere else: {before}")
    shutil.copytree(new, app, dirs_exist_ok=True)
    reloaded(c, 1)
    took = c.status["reload_ms"]
    c.quiet(1)
    for n in range(6):
        now = sorted(c.pictures[n].texts)
        check(now == before[n], f"node {n} is where it was: {now} instead of {before[n]}")
    print(f"    six copies on the new build after {took} ms")
    s.stop()


def test_reload_of_swiftui(folder):
    """From a build for the store to one for finding mistakes: other code, the same app."""
    build = lambda how: os.path.join(REPO, "fixtures/swiftui/Tasks", how, "Tasks.app")
    reload_swiftui(folder, build("release"), build("debug"), ["Finish Buy milk", "Write the report"], "Buy milk")


def test_reload_finds_what_was_touched(folder):
    """The new build has everything further down. A phone that was on the screen of a row is on the screen of the
    same row, not on that of the one that is there now."""
    old = build_variant(folder, guest="uikit_demo")
    new = build_variant(folder, ("for (int i = 60; i > 0; i--)", "for (int i = 60; i >= -1; i--)"), guest="uikit_demo")
    s = Server(folder, binary=old)
    c = Canvas(s.port)

    def labels(n):
        out = []

        def add(layer):
            if not layer["hidden"]:
                out.append(layer["label"])
                for child in layer["children"]:
                    add(child)
        add(c.outline(n))
        return out

    c.until(lambda: 0 in c.pictures and "Item 5" in c.pictures[0].texts, "the list")
    c.fork(0, 2)
    c.watch(1)
    c.watch(2)
    c.until(lambda: len(c.pictures) == 3, "three phones")
    c.tap(1, *place(c.outline(1), "Item 5"))
    # Beside the words, where there is nothing but the row.
    x, y = place(c.outline(2), "Item 7")
    c.tap(2, 300, y)
    c.quiet(1.2)
    c.tap(2, *place(c.outline(2), "Increment"))
    c.quiet(0.5)
    check("Item 5" in labels(1) and "Amount: 1" in labels(1), f"a phone shows an item: {labels(1)}")
    check("Item 7" in labels(2) and "Amount: 2" in labels(2), f"another has two of one: {labels(2)}")
    shutil.copy(new, s.app)
    reloaded(c, 1)
    c.quiet(0.5)
    check("Item -1" in labels(0) and "Item 0" in labels(0), f"the new build has more rows: {labels(0)}")
    check("Item 5" in labels(1) and "Amount: 1" in labels(1), f"the phone shows the same item: {labels(1)}")
    check("Item 7" in labels(2) and "Amount: 2" in labels(2), f"so does the other: {labels(2)}")
    s.stop()


def test_an_app_that_waits_where_it_is_hit(folder):
    """Its view takes a lock to say whether a finger is on it, which another thread has most of the time. To ask what
    a finger touches must not end it."""
    binary = build_variant(folder,
                           ("@interface Slow : UIButton", "int pthread_mutex_lock(void *);\nint pthread_mutex_unlock(void *);\nstatic long lock[8] = {0x32AAABA7};\n@interface Slow : UIButton"),
                           ("for (unsigned long i = 0; i < 60000000; i++) n += i;", "pthread_mutex_lock(lock); n++; pthread_mutex_unlock(lock);"),
                           ("for (;;) usleep(1000);", "for (;;) { pthread_mutex_lock(lock); usleep(20000); pthread_mutex_unlock(lock); usleep(100); }"),
                           guest="uikit_slowhit")
    s = Server(folder, binary=binary)
    c = Canvas(s.port)
    c.until(lambda: 0 in c.pictures and "Think" in c.pictures[0].texts, "the button")
    for i in range(5):
        c.tap(0, 200, 230)
        c.until(lambda: f"pressed {i + 1}" in c.pictures[0].texts, f"tap {i + 1}, not {c.logs[0]!r}")
    check(c.nodes[0]["state"] == RUNNING and c.logs[0] == "", f"it goes on and hears of nothing: {c.logs[0]!r}")
    s.stop()


def test_reload_waits_for_slow_writes(folder):
    new = build_variant(folder, WORD)
    s = Server(folder)
    c = Canvas(s.port)
    c.tap(0)
    c.shows(0, "Taps: 1")
    data = open(new, "rb").read()
    step = len(data) // 10 + 1
    with open(s.app, "wb", buffering=0) as f:
        for i in range(0, len(data), step):
            f.write(data[i:i + step])
            c.quiet(0.06)
            # macOS does not say that a file is still open for writing, so there it may be loaded as soon as all
            # of it is there.
            whole = DARWIN and i + step >= len(data)
            check((whole or c.text(0) == "Taps: 1") and c.status["error"] == "", "half a file is not loaded")
    c.shows(0, "Count: 1")
    # And one that is closed in between, as a copy over a network may be.
    data = open(TAP, "rb").read()
    open(s.app, "wb").write(data[:len(data) // 2])
    c.quiet(0.4)
    check(c.text(0) == "Count: 1" and c.status["error"] == "", f"half a file is not loaded: {c.status}")
    open(s.app, "ab").write(data[len(data) // 2:])
    c.shows(0, "Taps: 1")
    s.stop()


def test_bad_builds_change_nothing(folder):
    s = Server(folder)
    c = Canvas(s.port)
    for _ in range(3):
        c.tap(0)
    c.shows(0, "Taps: 3")
    c.fork(0)
    c.watch(1)
    c.shows(1, "Taps: 3")

    def bad(path, word, limit=20):
        c.status["error"] = ""
        shutil.copy(path, s.app)
        c.until(lambda: c.status["error"], "a complaint", limit)
        print(f"    {word}: " + c.status["error"].replace("\n", "\n        "))
        c.quiet(0.1)
        check(c.nodes[0]["state"] == RUNNING and c.status["reloads"] == 0, "the old one still runs")
        c.quiet(0.1)
        check(len(s.children()) == 3, f"nothing is left of the bad one: {len(s.children())}")

    garbage = os.path.join(folder, "garbage")
    open(garbage, "w").write("this is not a program\n" * 50)
    bad(garbage, "not a program")
    bad(build_variant(folder, ("int main(void) {", "int main(void) { crash();")), "crashes at launch")
    bad(build_variant(folder, ("    taps++;", "    taps++; if (taps == 2) crash();")), "crashes in the replay")
    c.tap(0)
    c.shows(0, "Taps: 4")
    # The next good one clears the complaint.
    shutil.copy(build_variant(folder, WORD), s.app)
    c.shows(0, "Count: 4")
    c.shows(1, "Count: 3")
    c.until(lambda: c.status["error"] == "", "the complaint to go")
    s.stop()


def test_reload_repairs_a_crash(folder):
    """The bug is fixed, and the app is where it was when it crashed, without the crash."""
    broken = build_variant(folder, ("    taps++;", "    taps++; if (taps == 3) crash();"))
    s = Server(folder, binary=broken)
    c = Canvas(s.port)
    c.tap(0)
    c.fork(0)
    c.watch(1)
    c.tap(0)
    c.shows(0, "Taps: 2")
    c.shows(1, "Taps: 1")
    c.tap(0)
    c.until(lambda: c.nodes[0]["state"] == CRASHED, "the crash")
    shutil.copy(build_variant(folder, WORD), s.app)
    c.shows(0, "Count: 3")
    c.shows(1, "Count: 1")
    check(c.nodes[0]["state"] == RUNNING, f"it runs again: {c.nodes[0]}")
    s.stop()


def test_crash_during_reload(folder):
    """The app crashes from input that arrives together with the question for its past. The old
    build would crash as well, so that is no reason to refuse the new one."""
    builds = [build_variant(folder, WORD), TAP]
    s = Server(folder)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0")
    rng = random.Random(1)
    for i in range(30):
        c.until(lambda: c.nodes[0]["state"] == RUNNING, "a running app")
        reloads = c.status["reloads"]
        # The launcher and the node are the only children. The node is the younger one.
        node = max(s.children())
        os.kill(node, signal.SIGSTOP)
        c.press(0, CRASH)
        shutil.copy(builds[i % 2], s.app)
        c.quiet(0.1)
        # As on a busy machine, it does not get to do everything at once.
        os.kill(node, signal.SIGCONT)
        end = time.perf_counter() + rng.random() * 0.0006
        while time.perf_counter() < end:
            pass
        try:
            os.kill(node, signal.SIGSTOP)
            c.quiet(0.03)
            os.kill(node, signal.SIGCONT)
        except ProcessLookupError:
            pass  # It is through with the crash already.
        c.until(lambda: c.status["reloads"] > reloads, f"reload {i}", 5)
        check(c.nodes[0]["state"] == CRASHED, "the crash is part of the past")
        c.restart(0)
    s.stop()


def test_input_during_reload(folder):
    """Taps while a reload is under way are neither lost nor counted twice."""
    new = build_variant(folder, WORD)
    s = Server(folder)
    c = Canvas(s.port)
    c.fork(0, 20)
    c.watch(1)
    c.shows(0, "Taps: 0")
    c.shows(1, "Taps: 0")
    taps = 0
    for round in range(6):
        shutil.copy(TAP if round % 2 else new, s.app)
        end = time.monotonic() + 0.25
        while time.monotonic() < end:
            c.tap(0)
            taps += 1
            c.quiet(0.004)
    c.until(lambda: (c.text(0) or "").endswith(f": {taps}"), f"{taps} taps")
    c.quiet(0.5)
    check(c.text(0).endswith(f": {taps}") and c.text(1).endswith(": 0"), f"{taps} taps: {c.text(0)}, {c.text(1)}")
    print(f"    {taps} taps during {c.status['reloads']} reloads")
    s.stop()


def test_build_and_watch(folder):
    guests = copy_sources(folder)
    app = os.path.join(folder, "build/guests/tap")
    source = os.path.join(guests, "tap.m")
    # Nothing has been built yet: the server does that first.
    s = Server(folder, "--build", f"sh {guests}/build.sh tap", "--watch", guests, app=app)
    c = Canvas(s.port)
    c.shows(0, "Taps: 0", 30)
    c.tap(0)
    c.fork(0)
    c.tap(1)
    c.watch(1)
    c.shows(1, "Taps: 2")
    began = time.monotonic()
    edit(source, WORD)
    c.until(lambda: c.status["building"], "the build")
    c.shows(0, "Count: 1", 30)
    c.shows(1, "Count: 2")
    print(f"    from saving the source to the screen, compiler included: {(time.monotonic() - began) * 1000:.0f} ms")
    reloaded(c, 1)
    # A mistake.
    edit(source, ("taps++;", "taps++"))
    c.until(lambda: "error" in c.status["error"], "the compiler's complaint", 30)
    print("    " + c.status["error"].replace("\n", "\n    ")[:400])
    check("tap.m" in c.status["error"] and not c.status["building"], "it names the file")
    c.tap(0)
    c.shows(0, "Count: 2")
    c.fork(0)
    c.quiet(0.2)
    check("tap.m" in c.status["error"], "the complaint stays while the user goes on")
    edit(source, ("taps++\n", "taps += 1;\n"), ('word = "Count"', 'word = "Fixed"'))
    c.shows(0, "Fixed: 2", 30)
    c.until(lambda: c.status["error"] == "", "the complaint to go")
    # Saving without a change builds nothing.
    c.quiet(0.5)
    os.utime(source)
    edit(source)
    c.quiet(0.3)
    check(not c.status["building"] and c.status["reloads"] == 2, f"nothing to do: {c.status}")
    s.stop()


def test_first_launch_fails(folder):
    nothing = os.path.join(folder, "nothing")
    open(nothing, "w").write("nothing yet" * 100)
    s = Server(folder, binary=nothing)
    c = Canvas(s.port)
    c.until(lambda: c.nodes.get(0, {}).get("state") == CRASHED and c.status["error"], "bad news")
    print(f"    {c.status['error']}")
    shutil.copy(TAP, s.app)
    c.shows(0, "Taps: 0")
    c.until(lambda: c.nodes[0]["state"] == RUNNING and c.status["error"] == "", "good news")
    s.stop()


def test_explore_writes_tests(folder):
    out = os.path.join(folder, "screens")
    said = subprocess.run([BLOODY, "explore", TAP, "--screens", "20", "--out", out], timeout=60, capture_output=True, text=True,
                          env={**os.environ, "TMPDIR": folder})
    check(said.returncode == 0, f"the explorer comes to an end: {said.stderr}")
    files = sorted(os.listdir(out))
    tests = [f for f in files if f.endswith(".blood")]
    graph = json.load(open(os.path.join(out, "graph.json")))
    check(tests and tests[0] == "000.blood" and all(re.fullmatch(r"\d{3}\.blood", f) for f in tests), f"tests are called NNN.blood: {files}")
    check([n["file"] + ".blood" for n in graph["nodes"]] == tests, "each screen of the graph has a test")
    check(set(files) - set(tests) <= {"graph.json", "screens.json"} | {f[:3] + ".png" for f in tests}, f"nothing else is written: {files}")
    ids = {n["node"] for n in graph["nodes"]}
    check(graph["root"] in ids and all(e["from"] in ids and e["to"] in ids for e in graph["edges"]), "edges lie between screens of the graph")
    # Each screen but the first has one edge by which it was found. What is more leads back to one seen before.
    check(len(graph["edges"]) >= len(ids), f"edges to screens seen before are kept: {graph['edges']}")
    for f in tests:
        text = open(os.path.join(out, f)).read()
        check(f"pub fn way_{f[:3]}() needs {{ nav.Phone }}" in text and "nav_sim.Daemon(" in text, f"{f} is a test with nav: {text}")
    print(f"    {len(tests)} tests, {len(graph['edges'])} edges")


def main():
    tests = [(n, t) for n, t in globals().items() if n.startswith("test_")]
    if sys.argv[1:]:
        tests = [(n, t) for n, t in tests if any(w in n for w in sys.argv[1:])]
    failed, skipped = [], []
    for name, test in tests:
        print(name[5:].replace("_", " "), flush=True)
        folder = tempfile.mkdtemp(prefix="serve-test-")
        began = time.monotonic()
        try:
            test(folder)
            print(f"    ok, {time.monotonic() - began:.1f} s", flush=True)
        except Skip as e:
            skipped.append(name)
            print(f"    skipped: {e}", flush=True)
        except Exception as e:
            failed.append(name)
            print(f"    FAILED: {type(e).__name__}: {e}", flush=True)
            if not isinstance(e, Failure):
                import traceback
                traceback.print_exc()
        finally:
            for s in list(Server.running):
                s.abandon()
            shutil.rmtree(folder, ignore_errors=True)
    print(f"{len(tests) - len(failed) - len(skipped)} passed, {len(failed)} failed" + (": " + ", ".join(failed) if failed else "") + (f", {len(skipped)} skipped" if skipped else ""))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()

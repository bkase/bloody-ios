"""A pretend simulator, to try the canvas without the real one: serves build/web and speaks
docs/PROTOCOL.md for a small made-up app that can be tapped, typed into, scrolled and forked.

    python3 -I web/test/fake.py [port]

Tests read what the browser sent at /test/received and make things happen at /test/do.
Modified to write the current display list format."""
import copy, json, os, random, struct, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import websocket

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../build/web")
TYPES = {".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".svg": "image/svg+xml", ".ttf": "font/ttf"}
NOBODY = 0xFFFFFFFF
W, H = 402.0, 874.0
EVENTS = {1: "down", 2: "move", 3: "up", 4: "cancel", 5: "key", 6: "scroll"}


class List:
    """The subset of draw/src/list.blood used by the counter."""

    def __init__(self):
        self.body, self.count = bytearray(), 0

    def op(self, kind):
        self.body.append(kind)
        self.count += 1

    def whole(self, n):
        while n >= 128:
            self.body.append((n & 127) | 128)
            n >>= 7
        self.body.append(n)

    def points(self, *values):
        # A zero before a coordinate permits the full float. No rounding needed.
        self.body += struct.pack("<" + "xf" * len(values), *values)

    def rect(self, x, y, w, h, radius, color):
        self.op(3)
        self.points(x, y, w, h, radius)
        self.body += struct.pack("<I", color)

    def border(self, x, y, w, h, radius, width, color):
        self.op(4)
        self.points(x, y, w, h, radius, width)
        self.body += struct.pack("<I", color)

    def shadow(self, x, y, w, h, radius, blur, color):
        self.op(5)
        self.points(x, y, w, h, radius, blur)
        self.body += struct.pack("<I", color)

    def gradient(self, x, y, w, h, radius, top, bottom):
        self.op(8)
        self.points(x, y, w, h, radius, 0, 0, 0, 1)
        self.body += struct.pack("<II", top, bottom)

    def text(self, x, y, size, weight, color, text):
        data = text.encode()
        self.op(6)
        self.points(x, y, size)
        self.whole(weight)
        self.body += struct.pack("<I", color)
        self.whole(len(data))
        self.body += data

    def push(self, id, x, y, w, h, clip=False, radius=0.0):
        self.op(1)
        self.body.append((1 if id else 0) | (8 if clip else 0) | (16 if radius else 0))
        if id:
            self.whole(id)
        self.points(x, y, w, h)
        if radius:
            self.points(radius)

    def pop(self):
        self.op(2)

    def bytes(self):
        return struct.pack("<4s2fI", b"BDL2", W, H, self.count) + bytes(self.body)


class App:
    """The made-up app: a counter with a name and a list of what happened."""

    ROWS = 24

    def __init__(self):
        self.count, self.name, self.focus, self.scroll, self.pressed = 0, "", False, 0.0, None
        self.ball = 0.0

    def boxes(self):
        return [("add", 20, 330, 175, 50), ("take", 207, 330, 175, 50), ("field", 20, 396, 362, 44)]

    def hit(self, x, y):
        for name, bx, by, bw, bh in self.boxes():
            if bx <= x < bx + bw and by <= y < by + bh:
                return name
        return None

    def touch(self, kind, x, y):
        if kind == 1:
            self.pressed = self.hit(x, y)
        if kind == 3:
            if self.pressed and self.pressed == self.hit(x, y):
                if self.pressed != "field":
                    self.count += 1 if self.pressed == "add" else -1
                self.focus = self.pressed == "field"
            self.pressed = None
        if kind == 4:
            self.pressed = None

    def key(self, code):
        if self.focus:
            self.name = self.name[:-1] if code == 8 else self.name + chr(code)

    def picture(self):
        l = List()
        l.push(1, 0, 0, W, H)
        l.rect(0, 0, W, H, 0, 0xF2F2F7FF)
        l.text(20, 104, 34, 700, 0x000000FF, "Counter")
        l.shadow(20, 132, 362, 180, 20, 18, 0x00000022)
        l.gradient(20, 128, 362, 180, 20, 0x5E5CE6FF, 0xBF5AF2FF)
        value = str(self.count)
        l.text(201 - 20 * len(value), 240, 72, 700, 0xFFFFFFFF, value)
        l.text(40, 160, 13, 500, 0xFFFFFFB0, "Tapped so far")
        if self.ball:
            l.rect(30 + self.ball * 320, 280, 18, 18, 9, 0xFFFFFFFF)
        for (name, x, y, w, h), label in zip(self.boxes(), ["Add one", "Take one", self.name or "Your name"]):
            if name == "field":
                l.rect(x, y, w, h, 10, 0xFFFFFFFF)
                l.border(x, y, w, h, 10, 1.5 if self.focus else 0.5, 0x007AFFFF if self.focus else 0xC6C6C8FF)
                l.text(x + 14, y + 28, 17, 400, 0x000000FF if self.name else 0x3C3C434D, label)
            else:
                l.rect(x, y, w, h, 14, 0x0062CCFF if self.pressed == name else 0x007AFFFF)
                l.text(x + 48, y + 31, 17, 600, 0xFFFFFFFF, label)
        l.push(20, 20, 460, 362, 380, True, 14)
        l.rect(0, 0, 362, 380, 0, 0xFFFFFFFF)
        for i in range(self.ROWS):
            y = i * 52 - self.scroll
            if -52 < y < 380:
                l.rect(14, y + 11, 30, 30, 7, [0xFF9500FF, 0x34C759FF, 0xFF2D55FF, 0x5AC8FAFF][i % 4])
                l.text(58, y + 32, 17, 400, 0x000000FF, f"Item number {i + 1}")
                l.rect(58, y + 51, 304, 1, 0, 0xC6C6C8FF)
        l.pop()
        l.rect(134, 861, 134, 5, 2.5, 0x000000FF)
        l.pop()
        return l.bytes()

    def outline(self):
        ids = iter(range(1, 1000))

        def layer(name, label, frame, *children):
            return {"id": next(ids), "name": name, "label": label, "hidden": False, "frame": frame, "children": list(children)}
        rows = [layer("UITableViewCell", "", [20, 460 + i * 52 - self.scroll, 362, 52],
                      layer("UIImageView", "", [34, 471 + i * 52 - self.scroll, 30, 30]),
                      layer("UILabel", f"Item number {i + 1}", [78, 476 + i * 52 - self.scroll, 200, 21])) for i in range(self.ROWS)]
        controls = [layer("UITextField" if n == "field" else "UIButton", label, [x, y, w, h],
                          layer("UILabel", label, [x + 48, y + 12, w - 96, 22]))
                    for (n, x, y, w, h), label in zip(self.boxes(), ["Add one", "Take one", self.name or "Your name"])]
        return layer("UIWindow", "", [0, 0, W, H],
                     layer("UINavigationBar", "Counter", [0, 62, W, 60], layer("UILabel", "Counter", [20, 70, 132, 41])),
                     layer("CounterCard", "", [20, 128, 362, 180],
                           layer("UILabel", "Tapped so far", [40, 147, 90, 16]),
                           layer("UILabel", str(self.count), [180, 180, 42, 86])),
                     *controls,
                     layer("UITableView", "", [20, 460, 362, 380], *rows),
                     layer("UITransitionView", "", [0, 0, W, H]))


class Node:
    def __init__(self, id, parent, app, fork_us=0, private_kb=0):
        self.id, self.parent, self.app, self.fork_us, self.private_kb = id, parent, app, fork_us, private_kb
        self.state, self.version, self.log = 1, 0, ""

    def message(self):
        name = "Counter" if self.parent == NOBODY else f"Fork {self.id}"
        return struct.pack("<BIIBII", 1, self.id, self.parent, self.state, self.fork_us, self.private_kb) + name.encode()


class Simulator:
    def __init__(self):
        self.lock = threading.RLock()
        self.nodes, self.next, self.received, self.clients = {}, 1, [], []
        self.reloads, self.reload_ms, self.error = 0, 0, ""
        self.add(NOBODY, App())

    def add(self, parent, app, **cost):
        node = Node(self.next, parent, app, **cost)
        self.nodes[node.id] = node
        self.next += 1
        return node

    def status(self):
        kb = sum(n.private_kb for n in self.nodes.values())
        return b"\x07" + json.dumps({"app": "Counter", "version": self.reloads + 1, "reloads": self.reloads, "reload_ms": self.reload_ms,
                                     "nodes": len(self.nodes), "private_kb": kb, "building": False, "error": self.error}).encode()

    def tell(self, message):
        for c in list(self.clients):
            self.send(c, message)

    def send(self, client, message):
        try:
            client.send(message)
        except OSError:
            self.leave(client)

    def show(self, node):
        node.version += 1
        message = struct.pack("<BII", 2, node.id, node.version) + node.app.picture()
        for c in list(self.clients):
            if node.id in c.watching:
                self.send(c, message)

    def print(self, node, text):
        node.log += text
        self.tell(struct.pack("<BI", 5, node.id) + text.encode())

    def join(self, client):
        with self.lock:
            self.clients.append(client)
            client.send(self.status())
            for n in self.nodes.values():
                client.send(n.message())
                if n.log:
                    client.send(struct.pack("<BI", 5, n.id) + n.log.encode())

    def leave(self, client):
        with self.lock:
            if client in self.clients:
                self.clients.remove(client)

    def handle(self, client, m):
        with self.lock:
            kind, node = m[0], struct.unpack_from("<I", m, 1)[0]
            note = {"kind": {1: "event", 2: "fork", 3: "close", 4: "watch", 5: "outline", 6: "restart"}.get(kind, kind), "node": node}
            n = self.nodes.get(node)
            if kind == 1:
                what, finger, x, y, dx, dy, code = struct.unpack_from("<BB4fI", m, 5)
                note.update(event=EVENTS.get(what, what), finger=finger, x=round(x, 2), y=round(y, 2), dx=round(dx, 2), dy=round(dy, 2), code=code)
            elif kind == 2:
                note["count"] = struct.unpack_from("<I", m, 5)[0]
            elif kind == 4:
                note["on"] = bool(m[5])
            self.received.append(note)
            if n is None:
                return
            if kind == 1:
                before = n.app.count
                if what <= 4 and finger == 0:
                    n.app.touch(what, x, y)
                elif what == 5:
                    n.app.key(code)
                elif what == 6:
                    n.app.scroll = min(max(n.app.scroll + dy, 0), App.ROWS * 52 - 380)
                if what != 2:
                    self.show(n)
                if n.app.count != before:
                    self.print(n, f"count is now {n.app.count}\n")
            elif kind == 2:
                for _ in range(note["count"]):
                    f = self.add(node, copy.deepcopy(n.app), fork_us=random.randint(61, 118), private_kb=random.randint(90, 240))
                    self.tell(f.message())
                self.tell(self.status())
            elif kind == 3:
                del self.nodes[node]
                self.tell(struct.pack("<BI", 3, node))
                self.tell(self.status())
            elif kind == 4:
                (client.watching.add if note["on"] else client.watching.discard)(node)
                if note["on"]:
                    client.send(struct.pack("<BII", 2, n.id, n.version) + n.app.picture())
            elif kind == 5:
                client.send(struct.pack("<BI", 4, node) + json.dumps(n.app.outline()).encode())
            elif kind == 6:
                n.app, n.state = App(), 1
                self.tell(n.message())
                self.show(n)
                self.print(n, "started\n")

    def do(self, what, args):
        """Things a test asks for."""
        with self.lock:
            node = self.nodes.get(int(args.get("node", 0)))
            if what == "forget":
                self.received.clear()
            elif what == "state":
                node.state = int(args["state"])
                self.tell(node.message())
            elif what == "log":
                self.print(node, args["text"])
            elif what == "differ":
                # Give every node its own picture.
                for n in self.nodes.values():
                    n.app.count = n.id
                    self.show(n)
            elif what == "reload":
                self.reloads, self.reload_ms = self.reloads + 1, int(args.get("ms", 212))
                self.tell(self.status())
            elif what == "error":
                self.error = args.get("text", "")
                self.tell(self.status())
            elif what == "drop":
                for c in list(self.clients):
                    c.close()
        if what == "animate":
            for i in range(int(args.get("frames", 60))):
                with self.lock:
                    node.app.ball = (i % 60 + 1) / 60
                    self.show(node)
                time.sleep(1 / 60)


SIMULATOR = Simulator()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    def answer(self, data, kind="application/json", code=200):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        url = urlparse(self.path)
        if url.path == "/ws":
            return self.socket()
        if url.path == "/test/received":
            with SIMULATOR.lock:
                return self.answer(json.dumps(SIMULATOR.received).encode())
        if url.path.startswith("/test/do/"):
            SIMULATOR.do(url.path[9:], {k: v[0] for k, v in parse_qs(url.query).items()})
            return self.answer(b"{}")
        name = "index.html" if url.path == "/" else url.path.lstrip("/")
        path = os.path.realpath(os.path.join(ROOT, name))
        if not path.startswith(os.path.realpath(ROOT) + os.sep) or not os.path.isfile(path):
            return self.answer(b"not found", "text/plain", 404)
        with open(path, "rb") as f:
            self.answer(f.read(), TYPES.get(os.path.splitext(path)[1], "application/octet-stream"))

    def socket(self):
        self.send_response(101)
        self.send_header("Upgrade", "websocket")
        self.send_header("Connection", "Upgrade")
        self.send_header("Sec-WebSocket-Accept", websocket.accept_key(self.headers["Sec-WebSocket-Key"]))
        self.end_headers()
        self.close_connection = True
        client = websocket.Connection(self.connection, self.rfile, False)
        client.watching = set()
        SIMULATOR.join(client)
        try:
            while (m := client.receive()) is not None:
                SIMULATOR.handle(client, m)
        except OSError:
            pass
        finally:
            SIMULATOR.leave(client)


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8123
    print(f"http://127.0.0.1:{port}/", flush=True)
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()

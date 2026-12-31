#!/usr/bin/env python3
"""Tests what an app gets from servers of this machine with BLOODY_HOST_LOOPBACK=1, and that it gets nothing without:
a real server for HTTP and web sockets, and an app that asks it. Only the Python standard library.

    sh fixtures/guests/build.sh loopback web_loopback
    python3 -I fixtures/loopback_test.py            all tests
    python3 -I fixtures/loopback_test.py fork       those with these words in their names
"""
import base64, hashlib, os, re, socket, struct, subprocess, sys, tempfile, threading, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import phones

APP = os.path.join(os.path.dirname(phones.BLOODY), "guests/loopback")
WEB = APP.replace("loopback", "web_loopback")
# Pages of the server's: what a web view shows, with what they bring along.
PAGES = {
    "/pages/article": ("text/html; charset=utf-8", "<!doctype html><title>An article</title><link rel=stylesheet href=/pages/look.css>"
                       "<h1>Tea in Zürich</h1><p id=said>Nobody has said anything.<p>Read the <a href=/pages/notes>reader notes</a> next."
                       "<script>fetch('/pages/words').then(r => r.text()).then(t => { document.getElementById('said').textContent = t })</script>"),
    "/pages/notes": ("text/html; charset=utf-8", "<!doctype html><title>Notes</title><h1>What readers note</h1><p>Back to the <a href=http://localhost:PORT/pages/article>article</a>."),
    "/pages/look.css": ("text/css", "h1 { background: #f00; margin: 0 }"),
    "/pages/words": ("text/plain", "The kettle is on."),
}


def check(ok, what):
    if not ok:
        raise AssertionError(what)


class Server:
    """Answers at 127.0.0.1, and remembers of every web socket what it said and how it ended."""

    def __init__(self, room=128, slow=0):
        self.slow = slow
        self.door = socket.create_server(("127.0.0.1", 0), backlog=room)
        self.port = self.door.getsockname()[1]
        self.asked, self.talks, self.streams = [], [], []
        threading.Thread(target=self.serve, daemon=True).start()

    def __enter__(self): return self
    def __exit__(self, *_): self.door.close()

    def serve(self):
        while True:
            time.sleep(self.slow)
            try:
                c = self.door.accept()[0]
            except OSError:
                return
            threading.Thread(target=self.answer, args=(c,), daemon=True).start()

    def answer(self, c):
        talk = {"heard": [], "end": None}
        try:
            with c, c.makefile("rb") as f:
                path = f.readline().split()[1].decode()
                heads = {}
                while (line := f.readline().strip()):
                    name, _, value = line.decode().partition(": ")
                    heads[name.lower()] = value
                self.asked.append((path, heads))
                if "upgrade" in heads and path != "/deny":
                    talk["heads"], talk["at"] = heads, time.time()
                    self.talks.append(talk)
                    talk["end"] = self.talk(c, f, path, heads, talk, len(self.talks))
                    return
                body = f.read(int(heads.get("content-length", 0)))
                if path in PAGES:
                    kind, text = PAGES[path]
                    text = text.replace("PORT", str(self.port)).encode()
                    c.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: %s\r\nContent-Length: %d\r\n\r\n" % (kind.encode(), len(text)) + text)
                    return
                if path == "/events":
                    c.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\n")
                    self.streams.append(True)
                    mine = len(self.streams) - 1
                    f.read()
                    self.streams[mine] = False
                    return
                if path == "/late":
                    time.sleep(0.2)
                if path == "/slow":
                    time.sleep(1)
                text = {"/hello": b"hello", "/big": b"x" * 5_000_000, "/slow": b"at last"}.get(path, path.encode() + b" " + body)
                first = {"/away": b"302 Found\r\nLocation: http://example.com:%d/hello" % self.port, "/deny": b"401 Unauthorized"}.get(path, b"200 OK")
                c.sendall(b"HTTP/1.1 " + first + b"\r\nContent-Length: %d\r\n\r\n" % len(text) + text)
        except (OSError, EOFError, struct.error) as e:
            talk["end"] = f"lost: {type(e).__name__}"

    def talk(self, c, f, path, heads, talk, number):
        heard = talk["heard"]
        key = base64.b64encode(hashlib.sha1((heads["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest())
        c.sendall(b"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Protocol: t3\r\nSec-WebSocket-Accept: " + key + b"\r\n\r\n")

        def say(first, b):
            n = len(b)
            c.sendall(bytes([first]) + (bytes([n]) if n < 126 else struct.pack(">BH", 126, n) if n < 65536 else struct.pack(">BQ", 127, n)) + b)
        talk["say"] = say
        if path == "/drop":
            return "dropped"
        if path == "/bye":
            say(0x88, struct.pack(">H", 4001) + b"later")
        elif path != "/late":
            say(0x81, b"you are %d" % number)
        while True:
            two = f.read(2)
            if len(two) < 2:
                return "lost"
            a, n = two
            check(n & 128, "a frame that is not masked")
            n &= 127
            if n > 125:
                n, = struct.unpack(*((">H", f.read(2)) if n == 126 else (">Q", f.read(8))))
            mask, b = f.read(4), f.read(n)
            whole = (mask * (n // 4 + 1))[:n]
            b = (int.from_bytes(b, "big") ^ int.from_bytes(whole, "big")).to_bytes(n, "big")
            if a & 15 == 8:
                if path != "/bye":
                    say(0x88, b)
                return f"closed {struct.unpack('>H', b[:2])[0]}"
            heard.append(b if n < 100 else n)
            if path == "/late":
                time.sleep(0.05)
            say(a, b)


def run(server, what, allowed=True):
    env = {**os.environ, "BLOODY_HOST_LOOPBACK": "1"} if allowed else {k: v for k, v in os.environ.items() if k != "BLOODY_HOST_LOOPBACK"}
    done = subprocess.run([phones.BLOODY, "run", APP, str(server.port), what], env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
    check(done.returncode == 0, f"ended with {done.returncode}: {done.stdout[-500:]}{done.stderr[-2000:]}")
    return done.stdout.splitlines()


def same(got, want):
    for i in range(max(len(got), len(want))):
        g, w = (got[i] if i < len(got) else None), (want[i] if i < len(want) else None)
        check(g == w, f"line {i + 1} is {g!r}, not {w!r}")


OFFLINE, NOBODY = "-1, 0 bytes, '(null)', NSURLErrorDomain -1009", "-1, 0 bytes, '(null)', NSURLErrorDomain -1004"
REFUSED = [("http://127.0.0.1:PORT/away", OFFLINE), ("http://127.0.0.2:PORT/hello", NOBODY), ("http://[::1]:PORT/hello", NOBODY), ("http://0.0.0.0:PORT/hello", OFFLINE), ("http://10.0.0.1:PORT/hello", OFFLINE),
           ("http://example.com:PORT/hello", OFFLINE), ("http://127.0.0.1@example.com:PORT/hello", OFFLINE), ("https://127.0.0.1:PORT/hello", NOBODY), ("http://127.0.0.1:1/hello", NOBODY)]


def http_reaches_this_machine_and_no_other():
    with Server() as s:
        same(run(s, "http"), ["http://127.0.0.1:PORT/hello: 200, 5 bytes, 'hello', no error", "http://localhost:PORT/echo?a=1: 200, 16 bytes, '/echo?a=1 a body', no error",
                              "http://localhost:PORT/big: 200, 5000000 bytes, '…', no error", "http://127.0.0.1:PORT/slow: 200, 7 bytes, 'at last', no error"]
             + [f"{url}: {how}" for url, how in REFUSED] + ["a socket of the app: -1"])
        check([p for p, _ in s.asked] == ["/hello", "/echo?a=1", "/big", "/slow", "/away"], f"the server was asked for {s.asked}")
        check(s.asked[0][1]["authorization"] == "Bearer x", "headers do not arrive")


def web_sockets_open_talk_and_end():
    with Server() as s:
        got = run(s, "ws")
        same(got, ["open, t3", "heard 'you are 1'", "heard 'hello'", "heard 5000000", "closed 1000", "complete, no error", "open, t3", "nothing, NSPOSIXErrorDomain 57", "closed 4001", "complete, no error",
                   "open, t3", "nothing, NSPOSIXErrorDomain 57", "complete, NSPOSIXErrorDomain 57", "nothing, NSURLErrorDomain -1011", "complete, NSURLErrorDomain -1011"])
        check(s.talks[0]["heard"] == [b"hello", 5_000_000] and s.talks[0]["heads"]["authorization"] == "Bearer x", f"the server heard {s.talks[0]}")
        time.sleep(0.1)
        check([t["end"] for t in s.talks] == ["closed 1000", "closed 4001", "dropped"], f"they ended as {[t['end'] for t in s.talks]}")


def without_leave_nobody_is_asked():
    with Server() as s:
        got = run(s, "http", allowed=False)
        check(len(got) == 14 and all(NOBODY in g or OFFLINE in g for g in got[:-1]) and got[-1].endswith("-1"), f"it got {got}")
        got = run(s, "ws", allowed=False)
        check(got.count("complete, NSURLErrorDomain -1004") == 4 and not any("open" in g or "heard" in g for g in got), f"it got {got}")
        check(not s.asked and not s.talks, "the server was asked for something")


class Talker:
    """A phone whose app stays connected, and what it has printed since the last look."""

    def __init__(self, phone, mark=0): self.phone, self.mark = phone, mark

    def goes_on(self, ms):
        self.phone.act(phones.advance(ms))
        seen = self.phone.metrics(self.mark)
        self.mark = seen["new_log_mark"]
        return seen["log_text"]

    def rests(self, times):
        """Does something that says nothing about time so often, each of which gives the app half a second of its own
        to come to rest; also returns how long that really took."""
        t0 = time.monotonic()
        for _ in range(times):
            self.phone.act({"TextSize": {"size": "large"}})
        took = time.monotonic() - t0
        seen = self.phone.metrics(self.mark)
        self.mark = seen["new_log_mark"]
        return seen["log_text"], took

    def fork(self): return Talker(self.phone.fork(), self.mark)


def daemon(server, what="stay", **more): return phones.Daemon(APP, {"BLOODY_HOST_LOOPBACK": "1", "BLOODY_ARGS": f"{server.port} {what}", **more})


def a_fork_loses_the_connection_and_the_original_keeps_it():
    with Server() as s, daemon(s) as d:
        one = Talker(d.launch())
        # It is a copy itself, of the app as it was after its launch.
        text = one.goes_on(1500)
        mine, = [int(n) for n in re.findall(r"you are (\d+)", text)][-1:]
        talk = s.talks[mine - 1]
        two = one.fork()
        three = one.fork()
        before = len(talk["heard"])
        lost = two.goes_on(1000)
        check("nothing, NSPOSIXErrorDomain 57\ncomplete, NSPOSIXErrorDomain 57" in lost, f"the copy did not notice: {lost}")
        other = re.findall(r"you are (\d+)", lost)
        check(len(other) == 1 and int(other[0]) != mine, f"the copy has {other}, the original {mine}")
        check(re.search(r"heard '\d+\.1'", lost), f"the copy's own connection says nothing: {lost}")
        check(len(talk["heard"]) == before and talk["end"] is None, "the copy has touched the original's connection")
        text = one.goes_on(1000)
        check("nothing" not in text and "you are" not in text and len(re.findall("heard", text)) >= 3, f"the original was disturbed: {text}")
        check(len(talk["heard"]) >= before + 3 and talk["end"] is None, f"the server lost the original: {talk}")
        two.phone.close()
        three.phone.close()
        check("nothing" not in one.goes_on(600) and talk["end"] is None, "the end of a copy ended the original's connection")


def newest(server, n):
    """The number used once and the date, against ours, with which the last `n` connections were asked for."""
    return [t["heads"]["sec-websocket-key"] for t in server.talks[-n:]], [float(t["heads"]["x-date"]) - t["at"] for t in server.talks[-n:]]


def forks_have_their_own_luck_and_the_date_of_today():
    with Server() as s, daemon(s) as d:
        one = Talker(d.launch())
        one.goes_on(500)
        # Meanwhile the clock of a phone stands still.
        time.sleep(3)
        copies = [one.fork() for _ in range(3)]
        before = len(s.talks)
        for c in copies: c.goes_on(500)
        check(len(s.talks) == before + 3, f"{len(s.talks) - before} connections for 3 copies")
        keys, off = newest(s, 3)
        check(len(set(keys)) == 3, f"copies say the same numbers: {keys}")
        check(all(-1 < o < 1 for o in off), f"their dates are {off} seconds from ours")
        # The original has only waited, and is right again with the next thing it does.
        time.sleep(3)
        one.phone.act({"Network": {"on": False}})
        one.goes_on(300)
        one.phone.act({"Network": {"on": True}})
        one.goes_on(500)
        check(len(s.talks) > before + 3 and -1 < newest(s, 1)[1][0] < 1, f"the original's date is {newest(s, 1)[1]} seconds from ours")


def with_a_seed_and_a_date_forks_are_the_same_in_every_run():
    seen = []
    for _ in range(2):
        with Server() as s, daemon(s, BLOODY_SEED="7", BLOODY_NOW="1798191660") as d:
            one = Talker(d.launch())
            one.goes_on(500)
            before = len(s.talks)
            for c in [one.fork(), one.fork()]: c.goes_on(500)
            check(len(s.talks) == before + 2, f"{len(s.talks) - before} connections for 2 copies")
            keys, off = newest(s, 2)
            check(all(0 <= t["at"] + o - 1798191660 < 60 for t, o in zip(s.talks[-2:], off)), "the date is not the one that was chosen")
            check(keys[0] != keys[1], "copies say the same numbers")
            seen.append(keys)
    check(seen[0] == seen[1], f"another run has other numbers: {seen}")


def without_a_network_it_is_lost_and_comes_back():
    with Server() as s, daemon(s) as d:
        one = Talker(d.launch())
        one.goes_on(1000)
        one.phone.act({"Network": {"on": False}})
        text = one.goes_on(1000)
        check("nothing, NSPOSIXErrorDomain 57" in text and "nothing, NSURLErrorDomain -1009" in text and "you are" not in text, f"without a network: {text}")
        one.phone.act({"Network": {"on": True}})
        text = one.goes_on(1000)
        check("you are" in text and re.search(r"heard '\d+\.1'", text), f"with a network again: {text}")


def what_only_stays_open_holds_up_no_timer():
    for what in ["quiet", "events"]:
        with Server() as s, daemon(s, what) as d:
            one = Talker(d.launch())
            # A copy has to connect again.
            one.goes_on(500)
            links = lambda: s.streams[:] if what == "events" else [t["end"] is None for t in s.talks]
            before = links()
            check(before == [True, True], f"the app and its copy should be connected: {before}")
            took = []
            for _ in range(5):
                text, seconds = one.rests(4)
                took.append(seconds)
                check(text.count("tick") in (1, 2, 3) and "over" not in text and "nothing" not in text, f"in 2 seconds of the app's: {text}")
            check(links() == before, f"connections came or went: {links()}")
            # Another process may have been in the way of one or the other.
            check(sorted(took)[2] < 0.1, f"{what}: 2 seconds of the app's took {took}")


def who_asks_gets_the_answer_in_time():
    with Server() as s, daemon(s, "asks") as d:
        one = Talker(d.launch())
        # A copy finds out first that it has lost its connection.
        one.goes_on(1500)
        text = "".join(one.rests(4)[0] for _ in range(4))
        check(min(text.count("request answered"), text.count("socket answered")) >= 5 and "too late" not in text and "lost" not in text, f"it got {text}")


def who_asks_for_time_hears_what_comes_meanwhile():
    with Server() as s, daemon(s, "quiet") as d:
        one = Talker(d.launch())
        one.goes_on(500)
        talk = s.talks[-1]
        threading.Timer(0.5, lambda: talk["say"](0x81, b"news")).start()
        t0 = time.monotonic()
        text = one.goes_on(1000)
        check("heard 'news'" in text, f"it heard {text!r}")
        check(time.monotonic() - t0 > 0.9, "a second was over too soon")
        # What has come already is heard in any case.
        talk["say"](0x81, b"more")
        time.sleep(0.1)
        check("heard 'more'" in one.rests(1)[0], "it did not hear what was there")


def without_a_network_the_clock_does_not_run_away():
    with Server() as s, daemon(s, "quiet") as d:
        one = Talker(d.launch())
        one.goes_on(500)
        one.phone.act({"Network": {"on": False}})
        took = one.rests(3)[1]
        check(took > 1.4, f"1.5 seconds without a network took {took}")
        one.phone.act({"Network": {"on": True}})
        took = min(one.rests(3)[1] for _ in range(3))
        check(took < 0.1, f"1.5 seconds with one again, but nobody to talk to, took {took}")


def labels(phone, role): return [n["label"] for n in phone.tree()["nodes"] if n["role"] == role]


def a_web_view_shows_its_pages_and_follows_their_links():
    with Server() as s, phones.Daemon(WEB, {"BLOODY_HOST_LOOPBACK": "1", "BLOODY_ARGS": str(s.port)}) as d:
        phone = d.launch()
        phone.act(phones.advance(500))
        log = phone.metrics()["log_text"]
        check("may it open /pages/article\nstarted\narrived\nfinished /pages/article, 'An article', back 0\n" in log and "links 1\n" in log, f"the app heard {log!r}")
        check("covered 40 and 30, at -40\n" in log and "another app has it: 0\n" in log, f"the app heard {log!r}")
        check([p for p, _ in s.asked][:1] == ["/pages/article"] and {"/pages/look.css", "/pages/words"} <= {p for p, _ in s.asked}, f"the server was asked for {s.asked}")
        nodes = phone.tree()["nodes"]
        said = " ".join(n["label"] for n in nodes)
        check("Tea in Zürich" in said and "The kettle is on." in said and "Nobody" not in said, f"the page says {said!r}")
        check(labels(phone, "Link") == ["reader notes"], f"its links are {[(n['role'], n['label']) for n in nodes]}")
        phone.act(phones.tap(phones.by_role("Link", "reader notes")))
        phone.act(phones.advance(500))
        check("finished /pages/notes, 'Notes', back 1" in phone.metrics()["log_text"], f"the app heard {phone.metrics()['log_text']!r}")
        check(labels(phone, "Link") == ["article"], f"its links are {labels(phone, 'Link')}")
        # The other name of this machine, and a copy that asks for itself.
        two = phone.fork()
        before = len(s.asked)
        two.act(phones.tap(phones.by_role("Link", "article")))
        two.act(phones.advance(500))
        check(labels(two, "Link") == ["reader notes"] and labels(phone, "Link") == ["article"], "the copy did not go back alone")
        check("/pages/article" in [p for p, _ in s.asked[before:]], "the copy did not ask")


def without_leave_a_web_view_shows_nothing():
    with Server() as s, phones.Daemon(WEB, {"BLOODY_HOST_LOOPBACK": "", "BLOODY_ARGS": str(s.port)}) as d:
        phone = d.launch()
        phone.act(phones.advance(500))
        log = phone.metrics()["log_text"]
        check("failed, NSURLErrorDomain -100" in log and "arrived" not in log and not s.asked, f"the app heard {log!r}, the server was asked for {s.asked}")


def a_crowd_gets_in_through_a_narrow_door():
    with Server(room=5, slow=0.005) as s:
        t0 = time.monotonic()
        same(run(s, "crowd"), ["24 answers"])
        check(time.monotonic() - t0 < 2, f"it took {time.monotonic() - t0} seconds")


def on_the_canvas_the_clock_is_the_real_one():
    with Server() as s, tempfile.TemporaryFile() as said:
        env = {**os.environ, "BLOODY_HOST_LOOPBACK": "1", "BLOODY_ARGS": f"{s.port} stay"}
        p = subprocess.Popen([phones.BLOODY, "serve", APP, "--port", "0"], env=env, stdin=subprocess.DEVNULL, stdout=said, stderr=said)
        try:
            until = time.monotonic() + 20
            while not any(len(t["heard"]) > 2 for t in s.talks) and time.monotonic() < until:
                time.sleep(0.05)
            talk = next((t for t in s.talks if len(t["heard"]) > 2), None)
            check(talk, "nobody came")
            before = len(talk["heard"])
            time.sleep(3)
            went = len(talk["heard"]) - before
            check(12 <= went <= 17, f"in 3 seconds it said something {went} times instead of 15")
        finally:
            p.terminate()
            p.wait(10)


if __name__ == "__main__":
    words, failed = sys.argv[1:], 0
    tests = [f for name, f in list(globals().items()) if callable(f) and getattr(f, "__module__", "") == "__main__" and "_" in name and all(w in name for w in words)]
    for f in tests:
        t0 = time.monotonic()
        try:
            f()
            print(f"ok   {f.__name__.replace('_', ' ')} ({time.monotonic() - t0:.1f} s)")
        except (AssertionError, OSError, phones.Refused, subprocess.TimeoutExpired) as e:
            failed += 1
            print(f"FAIL {f.__name__.replace('_', ' ')}: {e}")
    sys.exit(1 if failed or not tests else 0)

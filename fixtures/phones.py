"""Phones of `bloody daemon` for the Python tools in here. Tests of apps are written in Blood, with `nav`:
see docs/NAVIGATION_DSL.md. The frames are described at the top of sim/src/daemon.blood.

    with phones.Daemon("Tasks.app") as daemon:
        phone = daemon.launch()
        phone.act(phones.tap(phones.button("Add")))
        phone.shot("/tmp/new.png")
        phone.save("new-task")                      # kept in the daemon, for any number of clients at once:
        other = phones.Client(daemon.path).launch_snapshot("new-task")

    python3 -I fixtures/phones.py look APP MS OUT.png   the screen MS ms after the launch, or with 0 as soon as
                                                        the app has come to rest; prints what the app has
                                                        printed. Exits with 3 if that moment is over when the
                                                        daemon hands out the phone, up to 2 seconds old
"""
import json, os, shutil, socket, struct, subprocess, sys, tempfile, time

BLOODY = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "build/bloody")
LAUNCH, FORK, CLOSE, ACT, TREE, METRICS, SHOT, RELAUNCH, PROBE_SEED, EXPLORE_ACTS, QUIT, SAVE_SNAPSHOT, LAUNCH_SNAPSHOT = range(1, 14)
OK, ERR = 128, 129
NOT_FOUND, AMBIGUOUS, NOT_SETTLED, CRASHED, EXITED, PROTOCOL, HOOK_FAILED = range(1, 8)
# The app's clock at its launch (`world.BOOT`), in ns.
BOOT = 1_000_000_000_000


class Refused(Exception):
    """An ERR: its code, and nav.NavError as JSON."""

    def __init__(self, code, why):
        super().__init__(f"error {code}: {why}")
        self.code = code


# ---- nav.Locator and nav.Act as JSON ----

def by_role(role, label=""): return {"ByRoleLabel": {"role": role, "label": label}}
def button(label): return by_role("Button", label)
def label(label): return {"ByLabel": {"label": label}}
def point(x, y): return {"ByPoint": {"x": x, "y": y}}
def tap(on): return {"Tap": {"on": on}}
def drag(x0, y0, x1, y1, ms): return {"Drag": {"from": point(x0, y0), "to": point(x1, y1), "ms": ms}}
def type_text(text): return {"TypeText": {"text": text}}
def paste_text(text): return {"PasteText": {"text": text}}
def advance(ms): return {"Advance": {"ms": ms}}
def early(ms, act): return {"Early": {"ms": ms, "act": act}}
BACK = "Back"


class Client:
    """A connection to a daemon that somebody else has started. Its phones stay until they are closed."""

    def __init__(self, path):
        self.path = path
        self.socket = socket.socket(socket.AF_UNIX)
        self.socket.settimeout(90)
        self.socket.connect(path)

    def __enter__(self): return self
    def __exit__(self, *_): self.socket.close()
    def complaints(self): return ""

    def read(self, n):
        out = b""
        while len(out) < n:
            part = self.socket.recv(n - len(out))
            if not part:
                raise ConnectionError(f"the daemon hung up: {self.complaints()}")
            out += part
        return out

    def ask(self, kind, body=b""):
        self.socket.sendall(struct.pack("<IB", len(body) + 1, kind) + body)
        length, = struct.unpack("<I", self.read(4))
        answer = self.read(length)
        if answer[0] == ERR:
            raise Refused(answer[1], answer[2:].decode("utf-8", "replace"))
        return answer[1:]

    def launch(self, args=None):
        """`args` are launch arguments, `["-KEY", "value"]`, instead of those of BLOODY_ARGS."""
        return Phone(self, struct.unpack("<I", self.ask(LAUNCH, b"\0" if args is None else json.dumps(args).encode()))[0])

    def launch_snapshot(self, name):
        """A copy of what `Phone.save` has kept under this name, whichever client did."""
        return Phone(self, struct.unpack("<I", self.ask(LAUNCH_SNAPSHOT, name.encode()))[0])


class Daemon(Client):
    """`bloody daemon` for one app, for as long as the `with` lasts."""

    def __init__(self, app, env=None):
        self.folder = tempfile.mkdtemp(prefix="bloody-")
        self.said = open(os.path.join(self.folder, "said"), "w+")
        path = self.path = os.path.join(self.folder, "socket")
        self.process = subprocess.Popen([BLOODY, "daemon", app, "--socket", path], env={**os.environ, **(env or {})},
                                        stdin=subprocess.DEVNULL, stdout=self.said, stderr=self.said)
        self.socket = socket.socket(socket.AF_UNIX)
        self.socket.settimeout(90)
        until = time.monotonic() + 30
        while True:
            try:
                self.socket.connect(path)
                return
            except OSError:
                if self.process.poll() is not None or time.monotonic() > until:
                    why = self.complaints()
                    self.end()
                    raise ConnectionError(f"no daemon for {app}: {why}") from None
                time.sleep(0.01)

    def __enter__(self): return self
    def __exit__(self, *_): self.end()

    def complaints(self):
        """What the daemon itself has printed."""
        self.said.seek(0)
        return self.said.read().strip()

    def end(self):
        try:
            self.ask(QUIT)
            self.process.wait(10)
        except (OSError, Refused, subprocess.TimeoutExpired):
            pass
        if self.process.poll() is None:
            self.process.kill()
            self.process.wait()
        self.socket.close()
        self.said.close()
        shutil.rmtree(self.folder, ignore_errors=True)


class Phone:
    def __init__(self, daemon, node): self.daemon, self.node = daemon, node
    def ask(self, kind, body=b""): return self.daemon.ask(kind, struct.pack("<I", self.node) + body)
    def fork(self): return Phone(self.daemon, struct.unpack("<I", self.ask(FORK))[0])
    def close(self): self.ask(CLOSE)
    def save(self, name): self.ask(SAVE_SNAPSHOT, name.encode())

    def relaunch(self, args=None):
        """The app begins again with what it has kept, and with other launch arguments if there are any."""
        self.node, = struct.unpack("<I", self.ask(RELAUNCH, b"" if args is None else json.dumps(args).encode()))

    def act(self, act):
        """Returns the app's time in ns, and whether it has come to rest."""
        now, settled = struct.unpack("<QB", self.ask(ACT, json.dumps(act).encode()))
        return now, bool(settled)

    def tree(self): return json.loads(self.ask(TREE, b"\1"))
    def metrics(self, mark=0): return json.loads(self.ask(METRICS, struct.pack("<Q", mark)))
    def candidates(self): return json.loads(self.ask(EXPLORE_ACTS))

    def shot(self, path):
        """A PNG; or, for a name without `.png`, NAME.png and NAME.frames in the folder BLOODY_SHOTS."""
        self.ask(SHOT, path.encode())


def look(app, ms, path):
    with Daemon(app) as daemon:
        phone = daemon.launch()
        seen = phone.metrics()
        log = seen["log_text"]
        left = ms - (seen["now_ns"] - BOOT) // 1_000_000
        if ms and left < 0:
            print(f"phones: the phone is {ms - left} ms old already", file=sys.stderr)
            return 3
        # In parts: the daemon gives an app 20 seconds of computing for each act, and forgets the beginning
        # of a long log.
        while left > 0:
            phone.act(advance(min(left, 250)))
            left -= 250
            seen = phone.metrics(seen["new_log_mark"])
            log += seen["log_text"]
        phone.shot(os.path.abspath(path))
        sys.stdout.write(log)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 5 or sys.argv[1] != "look":
        sys.exit(__doc__)
    try:
        sys.exit(look(sys.argv[2], int(sys.argv[3]), sys.argv[4]))
    except (OSError, Refused) as e:
        sys.exit(f"phones: {e}")

"""Uses the canvas like a person would, in a real browser against the fake simulator, and checks
what the simulator was told. Leaves screenshots to look at.

    sh web/build.sh && python3 -I web/test/run.py [folder for screenshots]"""
import json, os, subprocess, sys, time, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from browser import Browser

PORT = 8141
SITE = f"http://127.0.0.1:{PORT}"
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "../../build/shots")
W, H = 1600, 1000
failures = 0


def get(path):
    with urllib.request.urlopen(SITE + path) as f:
        return json.load(f)


def do(what, **args):
    get(f"/test/do/{what}?{urllib.parse.urlencode(args)}")


def received(kind=None, forget=True):
    """What the browser sent since the last time."""
    time.sleep(0.12)
    all = get("/test/received")
    if forget:
        do("forget")
    return [m for m in all if kind in (None, m["kind"])]


def check(name, good, seen=None):
    global failures
    failures += not good
    print(("ok    " if good else "WRONG ") + name + ("" if good else f": {seen}"), flush=True)


class View:
    """Where the camera should be after fitting a world rectangle, worked out independently."""

    def __init__(self, x, y, w, h, side=0):
        room = (40, 40, W - side - 80, H - 28 - 40 - 14 - 80)
        self.zoom = min(room[2] / w, room[3] / h, 1)
        self.x = x + w / 2 - (room[0] + room[2] / 2) / self.zoom
        self.y = y + h / 2 - (room[1] + room[3] / 2) / self.zoom

    def page(self, x, y):
        return (x - self.x) * self.zoom, (y - self.y) * self.zoom


def close(a, b, by=1.0):
    return abs(a - b) <= by


def main(b):
    shot = lambda name: b.shot(os.path.join(OUT, name + ".png"))
    time.sleep(1.5)
    check("the page starts without errors", b.problems == [], b.problems)
    check("the first phone is watched", received() == [{"kind": "watch", "node": 1, "on": True}])
    shot("1-start")

    # Everything is shown at first: the phone and 44 points of room for its name.
    v = View(0, -44, 402, 874 + 44)
    b.click(*v.page(107, 355))
    e = received("event")
    check("a tap arrives in app points", [m["event"] for m in e] == ["down", "up"] and all(close(m["x"], 107) and close(m["y"], 355) for m in e), e)
    x0, y0 = v.page(200, 700)
    x1, y1 = v.page(200, 500)
    b.drag(x0, y0, x1, y1, steps=6)
    e = received("event")
    check("a drag arrives whole", [m["event"] for m in e] == ["down"] + ["move"] * 6 + ["up"] and close(e[0]["y"], 700) and close(e[-1]["y"], 500), e)
    b.drag(*v.page(100, 300), *v.page(60, 200), steps=3, mods=1)
    e = received("event")
    twin = [m for m in e if m["finger"] == 1]
    check("alt makes a second finger that mirrors the first", len(twin) == len(e) / 2 and close(twin[0]["x"], 302) and close(twin[-1]["y"], 674), e)

    b.wheel(*v.page(200, 600), 0, 90)
    e = received("event")
    check("the wheel scrolls the selected app", len(e) == 1 and e[0]["event"] == "scroll" and close(e[0]["dy"], 90 / v.zoom) and close(e[0]["y"], 600), e)

    b.click(*v.page(200, 418))
    time.sleep(0.2)
    received()
    for c in "Fié":
        b.key(c)
    b.key("Backspace")
    e = received()
    check("tapping a text field gives the app the keyboard", [m.get("code") for m in e] == [70, 105, 233, 8], e)
    shot("2-typing")
    b.key("Escape")
    b.key("x")
    check("Escape takes it back", received() == [])

    b.key("f")
    time.sleep(0.8)
    e = received()
    check("F forks, and the fork is watched", {"kind": "fork", "node": 1, "count": 1} in e and {"kind": "watch", "node": 2, "on": True} in e, e)
    shot("3-fork")
    b.click(503, 938)
    time.sleep(1)
    check("×10 forks ten times", {"kind": "fork", "node": 1, "count": 10} in received())
    b.key("0")
    time.sleep(1)
    shot("4-eleven")

    # The first fork stands at the right of its parent.
    v = View(0, -44 - 28, 402 + 168 + 4 * 402 + 3 * 64 + 28, 1)
    return v


def rest(b):
    shot = lambda name: b.shot(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    server = subprocess.Popen([sys.executable, "-I", os.path.join(HERE, "fake.py"), str(PORT)], stdout=subprocess.PIPE, text=True)
    server.stdout.readline()
    browser = None
    try:
        browser = Browser(SITE, W, H)
        main(browser)
        check("nothing went wrong on the page", browser.problems == [], browser.problems)
    finally:
        if browser:
            browser.close()
        server.kill()
    print("all good" if not failures else f"{failures} wrong")
    sys.exit(failures != 0)

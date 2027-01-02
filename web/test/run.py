"""Uses the canvas like a person would, in a real browser against the fake simulator, and checks
what the simulator was told. Leaves screenshots to look at.

    sh web/build.sh && python3 -I web/test/run.py [folder for screenshots]

Modified to check the contents of a rendered phone."""
import json, math, os, subprocess, sys, time, urllib.parse, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from browser import Browser

PORT = 8141
SITE = f"http://127.0.0.1:{PORT}"
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "../../build/shots")
W, H = 1600, 1000
ALT, CONTROL = 1, 2
failures = 0

# Times every callback the page runs before a refresh of the screen, and keeps what pictures the
# last one put where, in pixels of the screen, and where each word was written last.
WATCH_FRAMES = """
window.frames_seen = [];
window.shown = [];
const ask = window.requestAnimationFrame.bind(window);
window.requestAnimationFrame = (act) => ask((now) => {
  window.shown = [];
  const start = performance.now();
  act(now);
  window.frames_seen.push([now, performance.now() - start]);
});
window.puzzled = 0;
window.words = {};
const write = CanvasRenderingContext2D.prototype.fillText;
CanvasRenderingContext2D.prototype.fillText = function (text, ...at) {
  window.puzzled += text.includes("do not understand each other");
  window.words[text] = at;
  write.call(this, text, ...at);
};
const draw = CanvasRenderingContext2D.prototype.drawImage;
CanvasRenderingContext2D.prototype.drawImage = function (image, x, y, w, h) {
  window.shown.push([image, ...[x, y, w, h].map((v) => v * devicePixelRatio)]);
  draw.call(this, image, x, y, w, h);
};"""
SHOWN = """({ phones: shown.length, pictures: new Set(shown.map((s) => s[0])).size,
  exact: shown.every(([i, x, y, w, h]) => [x, y].every((v) => Math.abs(v - Math.round(v)) < 1e-6) && Math.abs(w - i.width) < 1e-6 && Math.abs(h - i.height) < 1e-6) })"""


def get(path):
    with urllib.request.urlopen(SITE + path) as f:
        return json.load(f)


def do(what, **args):
    get(f"/test/do/{what}?{urllib.parse.urlencode(args)}")


def received(kind=None):
    """What the browser sent since the last time."""
    time.sleep(0.15)
    all = get("/test/received")
    do("forget")
    return [m for m in all if kind in (None, m["kind"])]


def check(name, good, seen=None):
    global failures
    failures += not good
    print(("ok    " if good else "WRONG ") + name + ("" if good else f": {seen}"), flush=True)


def close(a, b, by=1.0):
    return abs(a - b) <= by


def near(a, b, by=1.0):
    return a is not None and all(close(p, q, by) for p, q in zip(a, b))


def press(b, label):
    """Clicks the button of the toolbar with this word."""
    x, y = b.run(f"window.words[{json.dumps(label)}]")[:2]
    b.click(x + 4, y - 4)


class View:
    """Where things are on the page after fitting a rectangle of the world, worked out here once
    more and not taken from the page."""

    def __init__(self, x, y, w, h, side=0):
        room = (40, 40, W - side - 80, H - 28 - 40 - 14 - 80)
        self.zoom = min(room[2] / w, room[3] / h, 1)
        self.x = x + w / 2 - (room[0] + room[2] / 2) / self.zoom
        self.y = y + h / 2 - (room[1] + room[3] / 2) / self.zoom

    def page(self, x, y):
        return (x - self.x) * self.zoom, (y - self.y) * self.zoom


# The first phone and the room above it for its name, and one with a grid of forks at its right.
ONE = (0, -44, 402, 874 + 44)
FORKS_X, PITCH_X, PITCH_Y = 402 + 168, 402 + 64, 874 + 44 + 90


def grid(columns, rows):
    return (0, -44, FORKS_X + columns * PITCH_X - 64, rows * PITCH_Y - 90)


def main(b):
    def shot(name):
        b.shot(os.path.join(OUT, name + ".png"))

    def rest():
        time.sleep(0.7)

    def tapped(x, y):
        """The point of the app that a click at a point of the page touches."""
        received()
        b.click(x, y)
        e = [m for m in received("event") if m["event"] == "down"]
        return (e[0]["x"], e[0]["y"]) if e else None

    def home():
        b.key("0")
        rest()

    rest()
    rest()
    check("the page starts without errors", b.problems == [], b.problems)
    check("the first phone is watched", received() == [{"kind": "watch", "node": 1, "on": True}])
    shot("01-start")

    v = View(*ONE)
    # An unreadable list still has a size and accepts touches. Look inside the blue button.
    x, y = v.page(40, 355)
    color = b.run(f"Array.from(document.querySelector('canvas').getContext('2d').getImageData({x}, {y}, 1, 1).data)")
    check("the counter is drawn", color == [0, 122, 255, 255], color)

    # Touching the app.
    b.click(*v.page(107, 355))
    e = received("event")
    check("a tap arrives in app points", [m["event"] for m in e] == ["down", "up"] and all(near((m["x"], m["y"]), (107, 355)) for m in e), e)
    b.drag(*v.page(200, 700), *v.page(200, 500), steps=6)
    e = received("event")
    check("a drag arrives whole", [m["event"] for m in e] == ["down"] + ["move"] * 6 + ["up"] and close(e[0]["y"], 700) and close(e[-1]["y"], 500), e)
    b.drag(*v.page(100, 300), *v.page(60, 200), steps=3, mods=ALT)
    e = received("event")
    twin = [m for m in e if m["finger"] == 1]
    check("alt makes a second finger that mirrors the first", len(twin) == len(e) / 2 and close(twin[0]["x"], 302) and close(twin[-1]["y"], 674), e)
    b.touch("touchStart", v.page(150, 600), v.page(250, 600))
    b.touch("touchMove", v.page(100, 600), v.page(300, 600))
    b.touch("touchEnd")
    e = received("event")
    path = {f: [(m["event"], m["x"]) for m in e if m["finger"] == f] for f in (0, 1)}
    good = all([w for w, _ in path[f]] == ["down", "move", "up"] and near([x for _, x in path[f]], [start, end, end]) for f, start, end in ((0, 150, 100), (1, 250, 300)))
    check("two fingers arrive as two fingers", good, e)
    b.wheel(*v.page(200, 600), 0, 90)
    e = received("event")
    check("the wheel scrolls the selected app", len(e) == 1 and e[0]["event"] == "scroll" and close(e[0]["dy"], 90 / v.zoom) and close(e[0]["y"], 600), e)

    # Typing.
    b.click(*v.page(200, 418))
    received()
    for c in "Fié":
        b.key(c)
    b.key("Backspace")
    e = received()
    check("tapping a text field gives the app the keyboard", [m.get("code") for m in e] == [70, 105, 233, 8], e)
    shot("02-typing")
    b.key("Escape")
    b.key("x")
    check("Escape takes it back", received() == [])

    # Moving the canvas. Where a click lands in the app says where the canvas is.
    app = (200, 600)
    x, y = v.page(*app)
    for _ in range(5):
        b.wheel(x, y, 0, -10, mods=CONTROL)
    rest()
    check("a pinch zooms around the pointer", near(tapped(x, y), app), app)
    zoom = v.zoom * math.exp(0.5)
    at = tapped(x + 100, y)
    check("by as much as it should", near(at, (app[0] + 100 / zoom, app[1])), at)
    e = b.run(SHOWN)
    check("at rest every pixel of the picture is a pixel of the screen", e == {"phones": 1, "pictures": 1, "exact": True}, e)
    shot("03-zoomed")
    home()
    check("0 goes back", near(tapped(x, y), app))
    b.wheel(300, 500, 0, 120)
    rest()
    s = v.zoom / 1.2
    at = tapped(300 + (x - 300) / 1.2, 500 + (y - 500) / 1.2)
    check("a notch of a wheel on the canvas zooms out", near(at, app), at)
    b.wheel(300, 500, 40, -30)
    rest()
    at = tapped(300 + (x - 300) / 1.2 - 40, 500 + (y - 500) / 1.2 + 30)
    check("two fingers on a trackpad pan", near(at, app), at)
    home()
    b.drag(200, 200, 350, 260)
    rest()
    check("dragging the canvas moves it along", near(tapped(x + 150, y + 60), app))
    received()
    b.key(" ", hold=True)
    b.drag(x, y, x + 50, y - 30)
    b.key_up(" ")
    check("space and a drag over an app pan", received() == [] and near(tapped(x + 200, y + 30), app))
    b.drag(x, y, x - 200, y - 30, button="middle")
    check("so does the middle button", received() == [] and near(tapped(x, y), app))
    b.touch("touchStart", (200, 300), (400, 300))
    for i in range(1, 11):
        b.touch("touchMove", (200 - 5 * i, 300), (400 + 5 * i, 300))
    b.touch("touchEnd")
    rest()
    at = tapped(300 + (x - 300) * 1.5, 300 + (y - 300) * 1.5)
    check("two fingers on the canvas zoom it", near(at, app, 2), at)
    b.key("0")
    rest()

    # Forking.
    received()
    b.key("f")
    rest()
    e = received()
    check("F forks, and the fork is watched", {"kind": "fork", "node": 1, "count": 1} in e and {"kind": "watch", "node": 2, "on": True} in e, e)
    shot("04-fork")
    press(b, "×10")
    rest()
    check("×10 forks ten times", {"kind": "fork", "node": 1, "count": 10} in received())
    home()
    v = View(*grid(4, 3))
    b.move(5, 5)
    e = b.run(SHOWN)
    check("phones that look the same share their pixels", e == {"phones": 12, "pictures": 1, "exact": True}, e)
    shot("05-eleven")

    # From phone to phone.
    fork = lambda k, x, y: v.page(FORKS_X + k // 3 * PITCH_X + x, k % 3 * PITCH_Y + y)
    b.click(*fork(4, 200, 600))
    check("the first click on another phone only selects it", received() == [])
    time.sleep(0.4)
    at = tapped(*fork(4, 200, 600))
    check("the next one touches it", near(at, (200, 600), 3), at)
    b.key("ArrowUp")
    rest()
    b.click(*fork(3, 107, 355))
    e = received("event")
    check("the arrow keys go to its neighbor", [m["node"] for m in e] == [5, 5], e)
    b.key("ArrowLeft")
    b.key("ArrowRight")
    rest()
    b.click(*fork(0, 107, 355))
    e = received("event")
    check("and to the parent and its first fork", [m["node"] for m in e] == [2, 2], e)
    b.click(*fork(9, 200, 600), clicks=2)
    rest()
    whole = View(FORKS_X + 3 * PITCH_X - 9, -44 - 9, 402 + 18, 874 + 44 + 18)
    received()
    b.click(*whole.page(FORKS_X + 3 * PITCH_X + 107, 355))
    e = received("event")
    check("a double click shows a phone as big as it goes", len(e) == 2 and e[0]["node"] == 11 and near((e[0]["x"], e[0]["y"]), (107, 355)), e)
    e = received()
    shot("06-focus")
    home()

    # A closed node leaves its place to its forks.
    b.click(*fork(9, 200, 600))
    b.key("f")
    rest()
    b.key("Backspace")
    rest()
    e = [m for m in received() if m["kind"] in ("fork", "close")]
    check("closing", e == [{"kind": "fork", "node": 11, "count": 1}, {"kind": "close", "node": 11}], e)
    home()
    shot("07-closed")
    b.key("ArrowRight")
    b.click(*v.page(200, -300))

    # The inspector.
    do("state", node=4, state=2)
    do("state", node=5, state=4)
    do("state", node=6, state=3)
    b.key("Escape")
    b.click(*View(*grid(5, 3)).page(200, 600))
    rest()
    b.key("Enter")
    rest()
    received()
    b.key("i")
    time.sleep(0.3)
    e = received("outline")
    check("I asks for the outline", e == [{"kind": "outline", "node": 1}], e)
    b.key("Enter")
    rest()
    v = View(-9, -44 - 9, 402 + 18, 874 + 44 + 18, side=320)
    b.move(*v.page(60, 270))
    shot("08-hover-layer")
    b.click(*v.page(60, 270))
    e = received("event")
    check("clicks pick layers and do not reach the app", e == [], e)
    shot("09-picked")
    b.key("ArrowDown")
    b.key("ArrowDown")
    shot("10-next-layer")
    b.wheel(1450, 400, 0, 200)
    b.move(1450, 400)
    time.sleep(0.2)
    shot("11-outline-scrolled")

    # What it printed.
    do("log", node=1, text="".join(f"line {i} of what the app prints\n" for i in range(200)) + "a long line " * 20 + "\n")
    b.key("l")
    time.sleep(0.2)
    shot("12-log")
    b.key("l")

    # The rest of the buttons, and what the simulator has to say.
    received()
    b.key("r")
    check("R restarts", received() == [{"kind": "restart", "node": 1}])
    do("reload", ms=212)
    b.key("?")
    b.move(5, 5)
    time.sleep(0.2)
    shot("13-help")
    b.key("?")
    do("error", text="blood: /apps/counter/main.blood:12:9 E0204 expected `;`")
    home()
    shot("14-error-and-states")
    do("error")

    # A lost connection comes back by itself.
    received()
    do("drop")
    time.sleep(0.3)
    shot("15-lost")
    time.sleep(1.6)
    e = received("watch")
    check("a lost connection comes back, and so do the pictures", len(e) == 12 and all(m["on"] for m in e), e)

    many(b, shot, rest, home)
    small(b, shot, rest)


def spans(b, act):
    """Times of the frames while `act` runs: how long the page took for each, and from one to the
    next, in milliseconds; and how long the main thread worked per frame, drawing included. A
    machine busy with something else skips frames, so checks go by the middle of those times."""
    busy = lambda: {m["name"]: m["value"] for m in b.do("Performance.getMetrics")["metrics"]}["TaskDuration"]
    b.run("frames_seen.length = 0")
    before = busy()
    act()
    worked = busy() - before
    seen = b.run("frames_seen")
    took = sorted(t for _, t in seen)
    apart = sorted(q[0] - p[0] for p, q in zip(seen, seen[1:]))
    if not apart:
        return {"frames": len(seen), "busy": round(worked * 1000, 2)}
    return {"frames": len(seen), "median": round(took[len(took) // 2], 2), "p95": round(took[int(len(took) * 0.95)], 2), "worst": round(took[-1], 2),
            "apart": round(apart[len(apart) // 2], 2), "apart p95": round(apart[int(len(apart) * 0.95)], 2), "busy per frame": round(worked * 1000 / len(seen), 2)}


def many(b, shot, rest, home):
    """A hundred phones, then more than a thousand."""
    b.do("Performance.enable")

    def pan():
        b.move(160, 300)
        b.down("middle")
        end = time.time() + 2
        i = 0
        while time.time() < end:
            i += 1
            b.move(160 + 140 * math.sin(i / 20), 300 + 60 * math.sin(i / 31))
        b.up("middle")

    b.key("ArrowLeft")
    received()
    press(b, "×100")
    rest()
    rest()
    home()
    e = received("watch")
    check("×100 forks a hundred times, and all are watched", len([m for m in e if m["on"]]) == 100, len(e))
    b.move(5, 5)
    shot("16-hundred")
    s = spans(b, pan)
    print("      panning over 112 phones with the same picture:", s)
    check("panning is smooth", s["apart"] < 20 and s["p95"] < 8, s)
    do("differ")
    time.sleep(3)
    home()
    shot("17-hundred-different")
    s = spans(b, pan)
    print("      panning over 112 phones, all different:", s)
    check("panning is smooth with a picture for each", s["apart"] < 20 and s["p95"] < 8, s)
    rest()
    s = spans(b, lambda: time.sleep(2))
    print("      doing nothing for two seconds:", s)
    check("no frame is drawn when nothing changes", s["frames"] == 0, s)
    home()
    s = spans(b, lambda: do("animate", node=1, frames=120))
    print("      one app animating among them:", s)
    check("an animation keeps up", s["apart"] < 20, s)

    received()
    press(b, "×1000")
    time.sleep(3)
    home()
    time.sleep(1)
    b.move(5, 5)
    shot("18-thousand")
    s = spans(b, pan)
    print("      panning over more than a thousand phones:", s)
    check("panning a thousand leaves most of a frame unused", s["p95"] < 8, s)
    received()
    for _ in range(12):
        b.wheel(800, 400, 0, -25, mods=CONTROL)
    rest()
    e = received("watch")
    check("phones out of sight are let go", len([m for m in e if not m["on"]]) > 900, len(e))
    shot("19-close-up")


def small(b, shot, rest):
    """A narrow window on a screen with twice the pixels."""
    b.do("Emulation.setDeviceMetricsOverride", width=640, height=900, deviceScaleFactor=2, mobile=False)
    b.key("Enter")
    rest()
    rest()
    e = b.run(SHOWN)
    check("sharp on a dense screen too", e["exact"], e)
    shot("20-narrow")
    b.key("i")
    b.key("Enter")
    rest()
    shot("21-narrow-inspector")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    server = subprocess.Popen([sys.executable, "-I", os.path.join(HERE, "fake.py"), str(PORT)], stdout=subprocess.PIPE, text=True)
    server.stdout.readline()
    browser = None
    try:
        browser = Browser(SITE, W, H, early=WATCH_FRAMES)
        main(browser)
        check("nothing went wrong on the page", browser.problems == [], browser.problems)
        check("the page understood everything it was told", browser.run("window.puzzled") == 0)
    finally:
        if browser:
            browser.close()
        server.kill()
    print("all good" if not failures else f"{failures} wrong")
    sys.exit(failures != 0)

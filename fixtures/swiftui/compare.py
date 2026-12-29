#!/usr/bin/env python3
"""Uses an app here, on a phone of `bloody daemon`, and compares its screen with Apple's simulator's at the
moments that WAYS names.

    compare.py Tasks            the release build
    compare.py Tasks debug
    compare.py Tasks --shots F  look at the pictures already in folder F, such as those that a test in Blood
                                has made there: BLOODY_SHOTS=F, and `nav.shot("list")`

Apple's side is build/apple/NAME/SHOT.{json,png}: what accessibility says is where, and a picture.
For each labelled thing there, the nearest one here with the same label must be in the same place.
Where Apple's simulator was asked several times (build/apple/NAME/runs/N/SHOT.json), its own answers
may differ: a flick coasts to another place each time. There a thing of ours is in place if it is
between the outermost of Apple's; how far those are apart is printed.
Pictures are compared by blocks of 6 points; the number is how many blocks differ visibly.
"""
import glob, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, f"{ROOT}/fixtures")
import phones
from phones import BACK, advance, button, by_role, drag, early, label, tap, type_text

# Containers whose label repeats what is inside them, and what only the simulator has.
SKIP = {"application", "window", "other", "statusBar", "scrollBar", "keyboard", "key"}




class Shot(str):
    """A moment to compare."""


class Sees(str):
    """This must be on the screen: a whole label or value."""


class Lacks(str):
    """And this must not."""


def press(name): return tap(label(name))
def flip(name): return {"Activate": {"on": by_role("Toggle", name)}}


WAYS = {
    "Tasks": [
        Sees("Tasks"), Sees("Buy milk"), Sees("90 min"), Sees("1 finished, 115 minutes left"), Shot("list"),
        press("Finish Buy milk"), Sees("2 finished, 100 minutes left"), Sees("Reopen Buy milk"), Shot("finished"),
        press("Sort"), advance(1000), Shot("sorted"),
        press("Write the report"), advance(1000), Sees("Delete Task"), Shot("detail"),
        press("90 minutes, Increment"), Sees("95 minutes"), press("Low"), flip("Finished"), advance(500), Shot("changed"),
        press("Delete Task"), advance(500), Sees("This cannot be undone."), Shot("alert"),
        press("Cancel"), advance(500), BACK, advance(1000), Sees("3 finished, 10 minutes left"),
        press("Add"), advance(1000), Sees("New Task"), type_text("Feed the cat"), Shot("adding"),
        press("Save"), advance(1000), Sees("Feed the cat"), Sees("3 finished, 25 minutes left"), Shot("added"),
    ],
    "Settings": [
        Sees("Settings"), Sees("Volume 40%"), Sees("Country, Norway"), Shot("light"),
        flip("Dark Mode"), advance(1000), Shot("dark"), flip("Dark Mode"), advance(1000),
        press("Password"), advance(500), type_text("hunter2"), advance(200), Sees("Characters, 7"), Shot("typed"),
        type_text("\n"), advance(500), press("Country"), advance(1000), Sees("New Zealand"), Shot("countries"),
        press("Peru"), advance(1000), Sees("Country, Peru"),
        press("More"), advance(1000), Sees("Website"), Shot("more"), drag(200, 600, 200, 300, 150), advance(1500),
        tap(button("Actions")), advance(1000), Sees("Quieter"), Shot("menu"), press("Louder"), advance(1000),
        tap(button("Reset…")), advance(1000), Sees("Reset everything?"), Shot("dialog"), press("Reset"), advance(1000), Shot("reset"),
    ],
    "Shapes": [
        Sees("Gradient text"), Sees("70%"), Shot("shapes"),
        press("Grid"), advance(500), Sees("0 picked"), press("Tile 5"), press("Tile 8"), Sees("2 picked"),
        tap(by_role("Other", "Tile 5")), Sees("1 picked"), Shot("grid"), drag(200, 650, 200, 300, 150), advance(2000), Shot("scrolled"),
        press("Motion"), advance(500), Shot("still"), press("Animate"), advance(2000), Shot("moved"),
        press("Show"), advance(1000), Sees("Hello there"), Shot("shown"), press("Hide"), advance(1000), Lacks("Hello there"),
        press("Layout"), advance(500), Sees("It has a width"), Sees("This fits"), Sees("370 wide"), Shot("layout"),
    ],
    "Tiles": [
        Sees("Tiles"), Sees("0 moves"), Shot("start"),
        press("Left"), press("Up"), press("Left"), press("Up"), press("Right"), press("Down"), Shot("played"),
        drag(200, 450, 320, 450, 100), drag(200, 450, 200, 300, 100), Shot("swiped"),
        press("Undo"), Shot("undone"), press("New Game"), advance(100), Sees("0 moves"), Shot("again"),
    ],
    "Weather": [
        advance(1000), Sees("Monday"), Sees("-4°"), Sees("80%"), Shot("oslo"),
        flip("Fahrenheit"), Sees("24°"), Shot("fahrenheit"),
        press("Lagos"), early(100, advance(0)), Sees("Loading Lagos…"), advance(1000), Sees("90°"),
        press("Atlantis"), advance(1000), Sees("There is no city called Atlantis."), Shot("failed"),
        press("Try Again"), advance(1000), Sees("There is no city called Atlantis."),
        press("Compare"), advance(1500), Sees("Warmest: Lagos"), press("Oslo"), advance(1000),
        press("Start"), early(1700, press("Stop")), Sees("3 ticks"), advance(1000), Sees("3 ticks"), Shot("end"),
    ],
}


def play(name, app, shots):
    """Goes the whole way, and says what was not as it should be. Leaves NAME.png and NAME.frames of each moment."""
    ok = True
    with phones.Daemon(app, {"BLOODY_SHOTS": shots}) as daemon:
        phone = daemon.launch()
        for step in WAYS[name]:
            try:
                if isinstance(step, Shot):
                    phone.shot(step)
                elif isinstance(step, (Sees, Lacks)):
                    there = any(step in (n["label"], n["value"]) for n in phone.tree()["nodes"])
                    if there != isinstance(step, Sees):
                        print(f"\"{step}\" is {'there' if there else 'not there'}")
                        ok = False
                else:
                    phone.act(step)
            except phones.Refused as e:
                print(f"{step}: {e}")
                ok = False
                if e.code in (phones.CRASHED, phones.EXITED):
                    break
    return ok


def apple(path):
    out = []
    for e in json.load(open(path)):
        label = e["label"] or ""
        x, y, w, h = e["frame"]
        if label and e["type"] not in SKIP and w > 0 and h > 0 and -h < y < 874 and -w < x < 402:
            out.append((label.replace("\n", " "), x, y, w, h, e["type"]))
    return out


def ours(path):
    out = []
    for line in open(path):
        x, y, w, h, label = line.rstrip("\n").split(" ", 4)
        out.append((label, float(x), float(y), float(w), float(h)))
    return out


def places(name, a, b):
    """Everything Apple shows, and how far off ours is: (label, distance or None)."""
    found = []
    for label, x, y, w, h, kind in a:
        near = [abs(X - x) + abs(Y - y) + abs(W - w) + abs(H - h) for L, X, Y, W, H in b if L == label]
        # A control's own frame may differ from its label's; its middle may not.
        mid = [abs(X + W / 2 - x - w / 2) + abs(Y + H / 2 - y - h / 2) for L, X, Y, W, H in b if L == label]
        found.append((label, kind, (x, y, w, h), min(near) if near else None, min(mid) if mid else None))
    return found


def middles(rows):
    """The middle of each labelled thing, for labels that are there once."""
    out = {}
    for label, x, y, w, h, _ in rows:
        out.setdefault(label, []).append((x + w / 2, y + h / 2))
    return {k: v[0] for k, v in out.items() if len(v) == 1}


def between(label, runs, b):
    """Is ours between the outermost of Apple's own runs? And how far apart are those?"""
    seen = [r[label] for r in runs if label in r]
    mine = [(X + W / 2, Y + H / 2) for L, X, Y, W, H in b if L == label]
    if len(seen) < 2 or len(mine) != 1:
        return False, 0
    spread = 0
    for i in (0, 1):
        low, high = min(p[i] for p in seen), max(p[i] for p in seen)
        if not low - 1.5 <= mine[0][i] <= high + 1.5:
            return False, 0
        spread = max(spread, high - low)
    return True, spread


def picture(a, b):
    try:
        from PIL import Image, ImageChops
    except ImportError:
        return None
    p = Image.open(a).convert("RGB")
    q = Image.open(b).convert("RGB")
    if p.size != q.size:
        return f"sizes {p.size} and {q.size}"
    d = ImageChops.difference(p, q).convert("L").resize((67, 146), Image.BOX)
    values = list(d.getdata())
    return f"{sum(v > 12 for v in values)} of {len(values)} blocks differ, mean {sum(values) / len(values):.1f}"


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if not args or args[0] not in WAYS:
        sys.exit(f"{__doc__}\nThere are {', '.join(WAYS)}.")
    name = args[0]
    build = args[1] if len(args) > 1 and "--shots" not in sys.argv else "release"
    here = f"{ROOT}/fixtures/swiftui/{name}"
    if "--shots" in sys.argv:
        shots, ok = args[-1], True
    else:
        shots = f"{ROOT}/build/shots/{name}-{build}"
        os.makedirs(shots, exist_ok=True)
        ok = play(name, f"{here}/{build}/{name}.app", shots)
        print(f"way: {'ok' if ok else 'FAILED'}")
    total = close = 0
    for s in [step for step in WAYS[name] if isinstance(step, Shot)]:
        ref = f"{ROOT}/build/apple/{name}/{s}"
        if not os.path.exists(ref + ".json"):
            continue
        if not os.path.exists(f"{shots}/{s}.frames"):
            print(f"{s}: no picture of ours")
            ok = False
            continue
        a, b = apple(ref + ".json"), ours(f"{shots}/{s}.frames")
        rows = places(s, a, b)
        bad = [r for r in rows if r[4] is None or r[4] > 1.5]
        again = [apple(p) for p in sorted(glob.glob(f"{ROOT}/build/apple/{name}/runs/*/{s}.json"))]
        if again and bad:
            runs = [middles(r) for r in [a] + again]
            kept = [(r, between(r[0], runs, b)) for r in bad]
            spread = max((n for _, (yes, n) in kept if yes), default=0)
            bad = [r for r, (yes, _) in kept if not yes]
            if spread:
                print(f"{s}: {len(kept) - len(bad)} are where Apple's own {len(runs)} runs have them, which are up to {spread:.1f} apart")
        total += len(rows)
        close += len(rows) - len(bad)
        print(f"{s}: {len(rows) - len(bad)} of {len(rows)} in place; {picture(ref + '.png', f'{shots}/{s}.png')}")
        for label, kind, (x, y, w, h), near, mid in bad[:12]:
            what = "missing" if mid is None else f"off by {mid:.1f}"
            print(f"    {what}: {kind} \"{label[:50]}\" at {x:.0f},{y:.0f} {w:.0f}x{h:.0f}")
    print(f"{name}: {close} of {total} in place")
    sys.exit(0 if ok and close == total else 1)


if __name__ == "__main__":
    main()

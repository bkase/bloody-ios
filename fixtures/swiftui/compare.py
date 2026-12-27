#!/usr/bin/env python3
"""Plays an app's script here and compares every `shot` with Apple's simulator.

    compare.py Tasks            the release build
    compare.py Tasks debug
    compare.py Tasks --shots F  look at the pictures already in folder F

Apple's side is build/apple/NAME/SHOT.{json,png}: what accessibility says is where, and a picture.
For each labelled thing there, the nearest one here with the same label must be in the same place.
Where Apple's simulator was asked several times (build/apple/NAME/runs/N/SHOT.json), its own answers
may differ: a flick coasts to another place each time. There a thing of ours is in place if it is
between the outermost of Apple's; how far those are apart is printed.
Pictures are compared by blocks of 6 points; the number is how many blocks differ visibly.
"""
import glob, json, os, re, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# Containers whose label repeats what is inside them, and what only the simulator has.
SKIP = {"application", "window", "other", "statusBar", "scrollBar", "keyboard", "key"}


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
    name = args[0]
    build = args[1] if len(args) > 1 and "--shots" not in sys.argv else "release"
    here = f"{ROOT}/fixtures/swiftui/{name}"
    if "--shots" in sys.argv:
        shots, ok = args[-1], True
    else:
        shots = f"{ROOT}/build/shots/{name}-{build}"
        os.makedirs(shots, exist_ok=True)
        run = subprocess.run(
            [f"{ROOT}/build/bloody", "script", f"{here}/{build}/{name}.app", f"{here}/{name}.script"],
            env={**os.environ, "BLOODY_SHOTS": shots}, timeout=100, capture_output=True, text=True)
        ok = run.returncode == 0
        print("\n".join((run.stderr or "").splitlines()[-12:]))
        print(f"script: {'ok' if ok else 'FAILED'}")
    total = close = 0
    for line in open(f"{here}/{name}.script"):
        if not line.startswith("shot "):
            continue
        s = line.split()[1]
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

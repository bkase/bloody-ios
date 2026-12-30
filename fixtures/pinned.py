#!/usr/bin/env python3
"""Runs commands, all at the same time, whose phones begin where an app has been brought once: one `bloody daemon`,
with snapshots in it. Only the Python standard library.

    python3 -I fixtures/pinned.py APP [--pin NAME[:FROM]=ACTS.json]... [--setup CMD] [--run NAME=CMD]...

    python3 -I fixtures/pinned.py fixtures/swiftui/Tasks/release/Tasks.app \\
        --pin adding=adding.json --pin typed:adding=typed.json \\
        --run adding='blood test my_tests -k "a new task"' --run typed='blood test my_tests -k "a draft"'

`--pin` does the acts of a file, a JSON list of `nav.Act`s, to a new phone or to a copy of the snapshot FROM, and keeps
the phone as NAME. For what a list of acts cannot do, such as pairing with a server, `--setup` runs a command first,
with BLOODY_DAEMON set: a test with `nav_sim.Pins.Daemon` that calls `nav_sim.save_snapshot`. Then each `--run` gets
BLOODY_DAEMON and BLOODY_SNAPSHOT=NAME, so that `nav_sim.Daemon(APP)` begins at that snapshot. Exits with 1 if one of
them fails.

The daemon has the environment of this program, such as BLOODY_HOST_LOOPBACK, and ends with it.
"""
import argparse, json, os, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import phones


def pair(s):
    name, sep, rest = s.partition("=")
    if not (name and sep and rest):
        raise argparse.ArgumentTypeError(f"{s!r} is not NAME=…")
    return name, rest


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("app")
    p.add_argument("--pin", type=pair, action="append", default=[])
    p.add_argument("--setup")
    p.add_argument("--run", type=pair, action="append", default=[])
    a = p.parse_args()
    with phones.Daemon(a.app) as daemon:
        # What `blood test` remembers of a verdict does not know what is in the daemon.
        env = {**os.environ, "BLOODY_DAEMON": daemon.path, "BLOOD_NO_VERDICT_CACHE": "1"}
        env.pop("BLOODY_SNAPSHOT", None)
        for name, path in a.pin:
            name, _, before = name.partition(":")
            phone = daemon.launch_snapshot(before) if before else daemon.launch()
            with open(path) as f:
                for act in json.load(f):
                    phone.act(act)
            phone.save(name)
            phone.close()
        if a.setup and subprocess.run(a.setup, shell=True, env=env).returncode != 0:
            print("pinned: the setup failed", file=sys.stderr)
            return 1
        t0 = time.monotonic()
        running = [(name, cmd, subprocess.Popen(cmd, shell=True, env={**env, "BLOODY_SNAPSHOT": name})) for name, cmd in a.run]
        bad = 0
        for name, cmd, process in running:
            code = process.wait()
            bad += code != 0
            print(f"pinned: {name}: {'ok' if code == 0 else f'ended with {code}'}: {cmd}")
        print(f"pinned: {len(running) - bad} of {len(running)} passed in {time.monotonic() - t0:.2f} s")
    return 1 if bad else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, phones.Refused) as e:
        sys.exit(f"pinned: {e}")

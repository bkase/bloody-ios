#!/bin/sh
# Builds test apps, runs them, and compares everything they print, and how they end, with what an
# iPhone prints (NAME.expected).
#
#   sh fixtures/guests/check.sh                 every app that has an .expected file
#   sh fixtures/guests/check.sh foundation      one
#   sh fixtures/guests/check.sh --accept NAME   takes what it prints now as right; read the diff!
#
# What a C++ app (NAME.cpp) should print is not up to us: --accept builds the same source for this
# machine with LLVM's C++ library and takes what that prints.
#
# If there is a folder NAME.app, the app runs from a bundle made of it.
# A line `// args: …` at the top of an app asks for a run with those arguments; several lines, several
# runs. A line `// peer: SERVER.py`: that script runs the app, next to a server outside of it. A line
# `// tests: …`: it is a bundle for `bloody xctest`.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
accept=no
if [ "${1:-}" = --accept ]; then accept=yes; shift; fi
if [ $# = 0 ]; then set -- $(cd "$here" && find . -maxdepth 1 -name '*.expected' | sed 's|^\./||; s|\.expected$||' | sort); fi

# Runs an app once: its output, then how it ended. Where an object lies is nobody's business.
once() { # app, arguments
    app="build/guests/$1"
    [ -d "$root/$app.app" ] && app="$app.app"
    peer=$(sed -n "s|^// peer: |$here/|p" "$here/$1.m" 2>/dev/null)
    how=${RUN-build/bloody run}
    grep -q '^// tests: ' "$here/$1.m" 2>/dev/null && how="build/bloody xctest build/guests"
    { cd "$root" && timeout 30 ${peer:+python3 -I "$peer"} $how "$app${ENDING-}" $2 </dev/null 2>&1; echo "exit $?"; } | sed 's/0x30[0-9a-f]\{8\}/0x…/g'
}

run() {
    source=$(ls "$here/$1".[mc]* | grep -v expected | head -1)
    # `// explore: 4`: the explorer walks through it until it has seen so many screens.
    most=$(sed -n 's|^// explore: ||p' "$source")
    if [ -n "$most" ]; then
        how=${RUN-build/bloody run}
    grep -q '^// tests: ' "$here/$1.m" 2>/dev/null && how="build/bloody xctest build/guests"
    { cd "$root" && timeout 30 build/bloody explore "build/guests/$1" --screens "$most" </dev/null 2>&1; echo "exit $?"; } | grep -v ' is at http\|^each try' | sed 's/ in [0-9]* ms.*//'
    elif grep -q '^// args: ' "$source"; then
        grep '^// args: ' "$source" | sed 's|^// args: ||' | while read -r args; do
            echo "-- $args"
            once "$1" "$args"
        done
    else once "$1" ""; fi
}

failed=0
for g in "$@"; do
    if [ $accept = yes ] && [ -f "$here/$g.cpp" ]; then
        sh "$here/build.sh" --linux "$g" || { echo "FAIL $g: does not build"; failed=1; continue; }
        RUN="" ENDING=.linux run "$g" >"$here/$g.expected"
        echo "accepted $g, as it is on Linux"
        continue
    fi
    sh "$here/build.sh" "$g" >/dev/null || { echo "FAIL $g: does not build"; failed=1; continue; }
    out="$root/build/guests/$g.out"
    if [ -d "$here/$g.app" ]; then
        /bin/rm -rf "$root/build/guests/$g.app"
        cp -R "$here/$g.app" "$root/build/guests/$g.app"
        cp "$root/build/guests/$g" "$root/build/guests/$g.app/$g"
    fi
    run "$g" >"$out"
    if [ $accept = yes ]; then cp "$out" "$here/$g.expected"; echo "accepted $g"; continue; fi
    if diff -a -u "$here/$g.expected" "$out"; then echo "ok   $g ($(wc -l <"$out") lines)"; else echo "FAIL $g"; failed=1; fi
done
exit $failed

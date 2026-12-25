#!/bin/sh
# Builds test apps, runs them, and compares everything they print, and how they end, with what an
# iPhone prints (NAME.expected).
#
#   sh fixtures/guests/check.sh                 every app that has an .expected file
#   sh fixtures/guests/check.sh foundation      one
#   sh fixtures/guests/check.sh --accept NAME   takes what it prints now as right; read the diff!
#
# If there is a folder NAME.app, the app runs from a bundle made of it.
# A line `// args: …` at the top of an app asks for a run with those arguments; several lines, several
# runs.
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
    { cd "$root" && timeout 30 build/bloody run "$app" $2 </dev/null 2>&1; echo "exit $?"; } | sed 's/0x30[0-9a-f]\{8\}/0x…/g'
}

run() {
    # `// explore: 4`: the explorer walks through it until it has seen so many screens.
    most=$(sed -n 's|^// explore: ||p' "$here/$1.m")
    if [ -n "$most" ]; then
        { cd "$root" && timeout 30 build/bloody explore "build/guests/$1" --screens "$most" </dev/null 2>&1; echo "exit $?"; } | grep -v ' is at http\|^each try' | sed 's/ in [0-9]* ms.*//'
    elif grep -q '^// args: ' "$here/$1.m"; then
        grep '^// args: ' "$here/$1.m" | sed 's|^// args: ||' | while read -r args; do
            echo "-- $args"
            once "$1" "$args"
        done
    else once "$1" ""; fi
}

failed=0
for g in "$@"; do
    sh "$here/build.sh" "$g" >/dev/null || { echo "FAIL $g: does not build"; failed=1; continue; }
    out="$root/build/guests/$g.out"
    if [ -d "$here/$g.app" ]; then
        /bin/rm -rf "$root/build/guests/$g.app"
        cp -R "$here/$g.app" "$root/build/guests/$g.app"
        cp "$root/build/guests/$g" "$root/build/guests/$g.app/$g"
    fi
    run "$g" >"$out"
    if [ $accept = yes ]; then cp "$out" "$here/$g.expected"; echo "accepted $g"; continue; fi
    if diff -u "$here/$g.expected" "$out"; then echo "ok   $g ($(wc -l <"$out") lines)"; else echo "FAIL $g"; failed=1; fi
done
exit $failed

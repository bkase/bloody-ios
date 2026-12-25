#!/bin/sh
# Lists what an app imports that we do not have: missing.sh APP.app...
# A debug build's code is in the dylib beside its executable, so that is read too.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
nm=${NM:-$HOME/.local/llvm-20/bin/llvm-nm}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
"$root/build/bloody" stubs "$tmp/have.tbd" > /dev/null
grep -oE '[_A-Za-z$][A-Za-z0-9_$.]+' "$tmp/have.tbd" | sort -u > "$tmp/have"
for app in "$@"; do
    name=$(basename "$app" .app)
    for file in "$app/$name" "$app"/*.dylib; do
        if [ -f "$file" ]; then
            "$nm" -u "$file" | awk '{print $NF}'
            "$nm" -gU "$file" | awk '{print $NF}' >> "$tmp/own"
        fi
    done
done | sort -u > "$tmp/need"
sort -u "$tmp/own" > "$tmp/own.sorted"
# Property descriptors (…MV) come from the linker itself.
comm -23 "$tmp/need" "$tmp/have" | comm -23 - "$tmp/own.sorted" | grep -v '^_$s.*MV$' || true

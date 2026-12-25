#!/bin/sh
# Puts everything the browser needs into build/web. Serve that folder over HTTP, with the
# simulator's WebSocket at /ws beside it.
set -e
cd "$(dirname "$0")/.."
PATH="${BLOOD_BIN:-$HOME/.blood/bin}:$PATH"
out=build/web
mkdir -p "$out/fonts"
blood build page --emit cdylib --target wasm32-unknown-unknown -o "$out/viewer.wasm" </dev/null
cp -f web/index.html web/shim.js assets/icon.svg "$out/"
cp -f fonts/*.ttf "$out/fonts/"
echo "ok: $out"

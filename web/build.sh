#!/bin/sh
# Puts everything the browser needs into build/web. Serve that folder over HTTP, with the
# simulator's WebSocket at /ws beside it.
set -e
cd "$(dirname "$0")/.."
PATH="${BLOOD_BIN:-$HOME/.blood/bin}:$PATH"
if [ "$(uname)" = Darwin ] && [ -z "${BLOOD_WASM_LD:-}" ] && ! command -v wasm-ld >/dev/null; then
    # Where Macs have a linker for WebAssembly: Homebrew's, or the one that comes with Rust. That is one
    # program for every kind of file (rust-lld), which only does this under the name wasm-ld.
    for ld in "$(brew --prefix lld 2>/dev/null)/bin/wasm-ld" "$(brew --prefix llvm 2>/dev/null)/bin/wasm-ld" \
        "$HOME"/.rustup/toolchains/*/lib/rustlib/*/bin/gcc-ld/wasm-ld "$HOME"/.rustup/toolchains/*/lib/rustlib/*/bin/rust-lld; do
        [ -x "$ld" ] || continue
        if [ "${ld##*/}" = rust-lld ]; then
            mkdir -p build/tools
            ln -sf "$ld" build/tools/wasm-ld
            ld="$PWD/build/tools/wasm-ld"
        fi
        export BLOOD_WASM_LD="$ld"
        break
    done
fi
out=build/web
mkdir -p "$out/fonts"
blood build page --emit cdylib --target wasm32-unknown-unknown -o "$out/viewer.wasm" </dev/null
cp -f web/index.html web/shim.js assets/icon.svg "$out/"
cp -f fonts/*.ttf "$out/fonts/"
echo "ok: $out"

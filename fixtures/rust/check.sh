#!/bin/sh
# Builds the Rust test apps for the iOS simulator on Linux, runs them, and compares what they print
# and how they end with NAME.expected. No Apple SDK: they link against the list of functions the
# simulator writes, so an app that needs one we do not have fails to link. The exception is
# unwinding: Rust's library always refers to it, but only a caught panic calls it, and we do not
# have it yet.
#
#   sh fixtures/rust/check.sh            needs rustc, and LLVM's ld64.lld
#
# The first run downloads Rust's own standard library for this target into build/rust.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../.."
PATH="$HOME/.local/llvm-20/bin:$PATH"
target=aarch64-apple-ios-sim
name=rust-std-$(rustc --version | cut -d' ' -f2)-$target
root=build/rust/$name/rust-std-$target
sdk=$PWD/build/rust/sdk
mkdir -p "$sdk/usr/lib"
if [ ! -d "$root" ]; then
    (cd build/rust
    [ -f "$name.tar.xz" ] || curl -sSfO "https://static.rust-lang.org/dist/$name.tar.xz"
    curl -sSf "https://static.rust-lang.org/dist/$name.tar.xz.sha256" | sha256sum -c - >&2
    tar xf "$name.tar.xz")
fi
build/bloody stubs "$sdk/usr/lib/libSystem.tbd"
for l in objc iconv c m; do cp "$sdk/usr/lib/libSystem.tbd" "$sdk/usr/lib/lib$l.tbd"; done

late=""
for f in Backtrace DeleteException GetDataRelBase GetIP GetIPInfo GetLanguageSpecificData GetRegionStart GetTextRelBase RaiseException Resume SetGR SetIP; do
    late="$late -C link-arg=-U -C link-arg=__Unwind_$f"
done

failed=0
for source in "$here"/*.rs; do
    app=$(basename "$source" .rs)
    SDKROOT=$sdk IPHONEOS_DEPLOYMENT_TARGET=17.0 rustc --edition 2021 --target $target --sysroot "$root" -O -C panic=abort \
        -C linker=ld64.lld -C linker-flavor=ld64.lld $late -o "build/rust/$app" "$source"
    code=0
    printf 'one\ntwo\n' | timeout 20 build/bloody run "build/rust/$app" >"build/rust/$app.out" 2>&1 || code=$?
    echo "exit $code" >>"build/rust/$app.out"
    if diff -u "$here/$app.expected" "build/rust/$app.out"; then echo "ok   $app"; else echo "FAIL $app"; failed=1; fi
done
exit $failed

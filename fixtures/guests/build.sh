#!/bin/sh
# Builds the test guests as real iOS-simulator binaries, on Linux, with LLVM's compiler and linker.
# The "SDK" is only a list of names Apple's libraries export; there is no Apple code in it.
set -eu
cd "$(dirname "$0")"
PATH="$HOME/.local/llvm-20/bin:$PATH"
out=../../build/guests
mkdir -p "$out"
flags="-target arm64-apple-ios17.0-simulator -O2 -fno-objc-arc -fblocks -Wno-everything"
link="ld64.lld -arch arm64 -platform_version ios-simulator 17.0 17.0 -syslibroot sdk -fixup_chains -lSystem -lobjc"
for g in ${*:-workers}; do
    clang $flags -c "$g.m" -o "$out/$g.o"
    $link "$out/$g.o" -o "$out/$g"
done

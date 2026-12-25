#!/bin/sh
# Builds test apps as real iOS-simulator binaries, on Linux, with LLVM's compiler and linker.
# There is no Apple SDK here: headers in sdk/ declare just what the tests use, and the library to
# link against is written by the simulator itself, from the list of what it implements.
#
#   sh fixtures/guests/build.sh            all of them
#   sh fixtures/guests/build.sh workers    one
set -eu
cd "$(dirname "$0")"
PATH="$HOME/.local/llvm-20/bin:$PATH"
out=../../build/guests
mkdir -p "$out/sdk/usr/lib"
../../build/bloody stubs "$out/sdk/usr/lib/libSystem.tbd"
flags="-target arm64-apple-ios17.0-simulator -O2 -fno-objc-arc -fblocks -fobjc-runtime=ios-17.0 -Isdk -Wno-everything"
if [ $# = 0 ]; then set -- $(find . -maxdepth 1 -name '*.m' | sed 's|^\./||; s|\.m$||'); fi
for g in "$@"; do
    extra=""
    # A first line `// flags: …` adds compiler flags, such as -fobjc-arc.
    head -1 "$g.m" | grep -q '^// flags: ' && extra=$(head -1 "$g.m" | sed 's|^// flags: ||')
    clang $flags $extra -c "$g.m" -o "$out/$g.o"
    # `// links: NAME` as the first line: it uses the library /usr/lib/libNAME.dylib too, whose names are among ours.
    also=""
    for l in $(head -1 "$g.m" | sed -n 's|^// links: ||p'); do
        sed "s|/usr/lib/libSystem.B.dylib|/usr/lib/lib$l.dylib|" "$out/sdk/usr/lib/libSystem.tbd" >"$out/sdk/usr/lib/lib$l.tbd"
        also="$also -l$l"
    done
    ld64.lld -arch arm64 -platform_version ios-simulator 17.0 17.0 -syslibroot "$out/sdk" -fixup_chains $also -lSystem "$out/$g.o" -o "$out/$g"
done

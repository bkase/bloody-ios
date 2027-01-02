#!/bin/sh
# Builds test apps as simulator binaries, on Linux or macOS, with LLVM's compiler and linker.
# There is no Apple SDK here: headers in sdk/ declare just what the tests use, and the library to
# link against is written by the simulator itself, from the list of what it implements.
#
#   sh fixtures/guests/build.sh                  all of them
#   sh fixtures/guests/build.sh workers          one
#   sh fixtures/guests/build.sh --linux cxx_text a C++ one for this machine, as NAME.linux
set -eu
cd "$(dirname "$0")"
llvm="$HOME/.local/llvm-20"
if [ "$(uname)" = Darwin ] && [ ! -d "$llvm" ]; then
    # Homebrew's, which has the linker in a package of its own. For C and Objective-C, Apple's compiler will do, and
    # the linker that comes with Rust.
    llvm=$(brew --prefix llvm 2>/dev/null || true)
    for d in "$HOME"/.rustup/toolchains/*/lib/rustlib/*/bin/gcc-ld; do if [ -x "$d/ld64.lld" ]; then PATH="$PATH:$d"; fi; done
    PATH="$(brew --prefix lld 2>/dev/null || true)/bin:$PATH"
fi
PATH="$llvm/bin:$PATH"
out=../../build/guests
mkdir -p "$out/sdk/usr/lib"

# C++ apps are compiled with the headers of LLVM's C++ library, which are what Apple's are made from.
#   -nostdinc++                leave out this machine's own C++ headers
#   sdk/c/c++config            comes first: its __config_site says what Apple's build of the library
#                              says, that the names are in std::__1 above all. That the length of short
#                              strings comes last (_LIBCPP_ABI_ALTERNATE_STRING_LAYOUT) the headers know
#                              by themselves from the target;
#   sdk/c                      the C library's headers, written here;
#   -D_LIBCPP_DISABLE_AVAILABILITY  allows APIs introduced after the deployment target.
cxx="-std=c++20 -nostdinc++ -isystem sdk/c/c++config -isystem $llvm/include/c++/v1 -isystem sdk/c -D_LIBCPP_DISABLE_AVAILABILITY"

if [ "${1:-}" = --linux ]; then
    shift
    for g in "$@"; do
        clang++ -std=c++20 -O2 -stdlib=libc++ -Wno-everything -pthread "$g.cpp" -o "$out/$g.linux" \
            -L"$llvm/lib/aarch64-unknown-linux-gnu" -Wl,-rpath,"$llvm/lib/aarch64-unknown-linux-gnu" -lc++ -lc++abi
    done
    exit
fi

../../build/vamp stubs "$out/sdk/usr/lib/libSystem.tbd"
# Keep the host SDK out of every guest. Otherwise Apple Clang finds macOS frameworks in
# __has_include and mixes their declarations with sdk/. Clang's own headers still work.
target="-target arm64-apple-ios17.0-simulator -nostdlibinc -O2 -Wno-everything"
objc="-fno-objc-arc -fblocks -fobjc-runtime=ios-17.0 -Isdk"
if [ $# = 0 ]; then set -- $(find . -maxdepth 1 -name '*.m' -o -maxdepth 1 -name '*.cpp' -o -maxdepth 1 -name '*.mm' | sed 's|^\./||; s|\.[a-z]*$||'); fi
for g in "$@"; do
    libraries=-lSystem
    if [ -f "$g.m" ]; then source="$g.m" flags="$objc"
    else
        source="$g.cpp" flags="$cxx"
        [ -f "$g.mm" ] && source="$g.mm" flags="$cxx $objc"
        [ -f "$out/sdk/usr/lib/libc++.tbd" ] && [ "$out/sdk/usr/lib/libc++.tbd" -nt ../../build/vamp ] || ../../build/vamp stubs "$out/sdk/usr/lib/libc++.tbd" libc++.1.dylib
        libraries="-lc++ -lSystem"
    fi
    extra=""
    # A first line `// flags: …` adds compiler flags, such as -fobjc-arc.
    head -1 "$source" | grep -q '^// flags: ' && extra=$(head -1 "$source" | sed 's|^// flags: ||')
    clang $target $flags $extra -c "$source" -o "$out/$g.o"
    # A line `// links: sqlite3 CoreData` names what an app uses besides: libraries of the system, which begin with a
    # small letter and whose names are among ours; and frameworks that ours only come to when an app links them. What
    # those have is in the one library above, so they are empty.
    # In some locales the range a-z also matches capital letters, including the V of Vision.
    also=""
    for l in $(sed -n 's|^// links: ||p' "$source"); do case $l in
        [[:lower:]]*)
            sed "s|/usr/lib/libSystem.B.dylib|/usr/lib/lib$l.dylib|" "$out/sdk/usr/lib/libSystem.tbd" >"$out/sdk/usr/lib/lib$l.tbd"
            also="$also -l$l" ;;
        # Kits whose names are not among ours all the time have a list of their own.
        XCTest)
            ../../build/vamp stubs "$out/sdk/$l.tbd" "$l"
            sed -i.old "s|/usr/lib/$l'|/System/Library/Frameworks/$l.framework/$l'|" "$out/sdk/$l.tbd"
            also="$also -needed_library $out/sdk/$l.tbd" ;;
        *)
            printf -- "--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios-simulator ]\ninstall-name: '/System/Library/Frameworks/%s.framework/%s'\n...\n" "$l" "$l" >"$out/sdk/$l.tbd"
            also="$also -needed_library $out/sdk/$l.tbd" ;;
    esac; done
    # A line `// tests: …` says that it has no `main`: a bundle for `vamp xctest`.
    kind=""
    grep -q '^// tests: ' "$source" && kind=-bundle
    ld64.lld $kind -arch arm64 -platform_version ios-simulator 17.0 17.0 -syslibroot "$out/sdk" -fixup_chains $also $libraries "$out/$g.o" -o "$out/$g"
done

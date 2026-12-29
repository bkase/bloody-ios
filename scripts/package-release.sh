#!/bin/sh
# Packs a release that runs without Blood: build/dist/bloody-ios-VERSION-OS-arm64.tar.gz and its .sha256.
#
#   scripts/package-release.sh [VERSION]                 builds, packs and tries the package
#   SKIP_BUILD=1 scripts/package-release.sh [VERSION]    takes build/bloody and build/web as they are
#
# VERSION may begin with a v; without one it is what `git describe` says. DIST is another folder for the result.
#
# `bloody` looks for `web` and `fonts` next to its own file, after following links to it. So the three stay
# together, and a link to `bloody` from anywhere (as Homebrew makes one) is enough to install it.
set -eu
cd "$(dirname "$0")/.."
PATH="${BLOOD_BIN:-$HOME/.blood/bin}:$PATH"

die() { echo "package-release: $*" >&2; exit 1; }

version=${1:-$(git describe --tags --always --dirty)}
version=${version#v}
case "$version" in
    "" | *[!A-Za-z0-9._+-]*) die "'$version' is no version" ;;
esac
case "$(uname -sm)" in
    "Linux aarch64") os=linux ;;
    "Darwin arm64") os=macos ;;
    *) die "bloody only runs on arm64 Linux and Apple Silicon, not on $(uname -sm)" ;;
esac

if [ -z "${SKIP_BUILD:-}" ]; then
    mkdir -p build
    blood pkg fetch
    blood build bloody.main -o build/bloody --lto thin </dev/null
    sh web/build.sh
fi
[ -x build/bloody ] || die "there is no build/bloody"
[ -f build/web/viewer.wasm ] || die "there is no build/web/viewer.wasm"

dist=${DIST:-build/dist}
mkdir -p "$dist"
dist=$(cd "$dist" && pwd)
name="bloody-ios-$version-$os-arm64"
app=$PWD/fixtures/swiftui/Tasks/release/Tasks.app

work=$(mktemp -d "${TMPDIR:-/tmp}/bloody-package.XXXXXX")
server=
finish() {
    [ -z "$server" ] || kill "$server" 2>/dev/null || true
    rm -rf "$work"
}
trap finish EXIT
trap 'exit 1' HUP INT TERM

# The canvas and the simulator use the same fonts, and `serve` follows no link out of `web`: so the files
# are in there, and `fonts` is the link.
top="$work/pack/$name"
mkdir -p "$top"
cp build/bloody LICENSE NOTICE README.md "$top/"
cp -R build/web "$top/web"
cp fonts/*-LICENSE.txt "$top/web/fonts/"
ln -s web/fonts "$top/fonts"
chmod -R u+rwX,go+rX,go-w "$top"

# Not who packed it, nor extended attributes of macOS: other systems would unpack those as files named ._something.
if [ "$os" = linux ]; then owner="--owner=0 --group=0 --numeric-owner"; else owner="--uid 0 --gid 0 --numeric-owner"; fi
# shellcheck disable=SC2086
COPYFILE_DISABLE=1 tar $owner -czf "$work/$name.tar.gz" -C "$work/pack" "$name"

# Does what was packed work from another folder, through a link?
mkdir "$work/try" "$work/bin"
tar -xzf "$work/$name.tar.gz" -C "$work/try"
ln -s "$work/try/$name/bloody" "$work/bin/bloody"
(cd / && exec "$work/bin/bloody" serve "$app" --port 0) >"$work/log" 2>&1 &
server=$!
url=
tries=0
while [ -z "$url" ]; do
    url=$(sed -n 's|.* is at \(http://[^ ]*/\).*|\1|p' "$work/log")
    tries=$((tries + 1))
    if [ -z "$url" ]; then
        if [ "$tries" -gt 150 ] || ! kill -0 "$server" 2>/dev/null; then
            cat "$work/log" >&2
            die "the packed bloody does not serve an app"
        fi
        sleep 0.2
    fi
done
for file in index.html viewer.wasm fonts/Inter.ttf; do
    curl -fsS --max-time 20 -o "$work/got" "${url}$file" || die "the packed bloody does not serve $file"
    cmp -s "$work/got" "build/web/$file" || die "the packed bloody serves a different $file"
done
[ -f "$work/try/$name/fonts/Inter.ttf" ] || die "the link to the fonts is broken"

mv "$work/$name.tar.gz" "$dist/"
cd "$dist"
if command -v sha256sum >/dev/null 2>&1; then sha256sum "$name.tar.gz"; else shasum -a 256 "$name.tar.gz"; fi >"$name.tar.gz.sha256"
echo "ok: $dist/$name.tar.gz"

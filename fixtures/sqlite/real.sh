#!/bin/sh
# Builds a test app that is plain C (fixtures/guests/sqlite.m) for this machine and runs it with its own
# libsqlite3, to see what the real one answers.
#
#   sh fixtures/sqlite/real.sh [NAME]
set -eu
name=${1:-sqlite}
here=$(cd "$(dirname "$0")" && pwd)
folder=$(mktemp -d)
trap '/bin/rm -rf "$folder"' EXIT
PATH="$HOME/.local/llvm-20/bin:$PATH"
clang -x c -O1 -fblocks -w -I"$here/../guests/sdk" "$here/../guests/$name.m" -x none -l:libsqlite3.so.0 -o "$folder/app"
TMPDIR="$folder" timeout 20 "$folder/app" 2>&1

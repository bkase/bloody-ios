#!/bin/sh
# Lists what apps import that we do not have: missing.sh APP.app...
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
for app in "$@"; do timeout 20 "$root/build/bloody" missing "$app"; done | sort -u

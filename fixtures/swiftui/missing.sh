#!/bin/sh
# Lists what apps import that we do not have, as our linker sees it: missing.sh APP.app...
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
for app in "$@"; do "$root/build/bloody" missing "$app"; done | sort -u

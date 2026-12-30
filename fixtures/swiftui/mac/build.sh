#!/bin/bash
# Turns a folder of Swift files into an app for the iOS Simulator.
#   build.sh FOLDER OUT [Release] [Debug]
# The app is named after the folder and lands in OUT/release/ and OUT/debug/ (both by default).
# Only *.swift is taken from the folder. The app targets iOS 17.0, or 18.0 or 26.0 if the folder
# holds a file TARGET18 or TARGET26. Compiler messages go to stdout. Exits 1 if a build
# fails; OUT then keeps what it had for that configuration.
# Builds that run at the same time need a different BLOODY_SLOT each.
set -u
PATH=/usr/bin:/bin:/usr/sbin:/sbin
here=$(cd "$(dirname "$0")" && pwd)
work=${BLOODY_WORK:-$here/work}
folder=${1%/} out=$2; shift 2
[ $# -gt 0 ] || set -- Release Debug
name=$(basename "$folder")
[[ $name =~ ^[A-Za-z][A-Za-z0-9]*$ ]] || { echo "error: bad app name: $name"; exit 1; }
low() { tr '[:upper:]' '[:lower:]' <<<"$1"; }

project=$work/projects/$name
mkdir -p "$project/Sources" "$project/$name.xcodeproj" "$work/logs" "$out"
# Unchanged files keep their dates, so that a second build is incremental.
rsync -rc --delete --prune-empty-dirs --include='*/' --include='*.swift' --exclude='*' "$folder/" "$project/Sources/"
[ -n "$(find "$project/Sources" -name '*.swift' | head -1)" ] || { echo "error: no Swift files in $name"; exit 1; }

target="
CODE_SIGN_STYLE = Automatic; CURRENT_PROJECT_VERSION = 1; MARKETING_VERSION = 1.0;
GENERATE_INFOPLIST_FILE = YES;
INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents = YES;
INFOPLIST_KEY_UILaunchScreen_Generation = YES;
INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;
INFOPLIST_KEY_UIUserInterfaceStyle = Light;
LD_RUNPATH_SEARCH_PATHS = (\"\$(inherited)\", \"@executable_path/Frameworks\");
PRODUCT_BUNDLE_IDENTIFIER = dev.bloody.$(low "$name"); PRODUCT_NAME = \"\$(TARGET_NAME)\";
SWIFT_EMIT_LOC_STRINGS = YES; SWIFT_VERSION = 5.0; TARGETED_DEVICE_FAMILY = 1;
"
# A UIKit app that makes its window without a scene is only seen if it does not claim to have scenes.
if grep -rqs 'UIWindow(frame' "$project/Sources" && ! grep -rqsE 'WindowGroup|UIWindowScene|UISceneConfiguration' "$project/Sources"; then
	target=${target/INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;/}
fi
text=$(<"$here/app.pbxproj")
text=${text//@NAME@/$name}
text=${text//@TARGET@/$target}
[ -f "$folder/TARGET18" ] && text=${text//DEPLOYMENT_TARGET = 17.0;/DEPLOYMENT_TARGET = 18.0;}
[ -f "$folder/TARGET26" ] && text=${text//DEPLOYMENT_TARGET = 17.0;/DEPLOYMENT_TARGET = 26.0;}
pbx=$project/$name.xcodeproj/project.pbxproj
[ -f "$pbx" ] && [ "$(<"$pbx")" = "$text" ] || printf '%s\n' "$text" >"$pbx"

# Each configuration has its own derived data, so that both can build at once.
one() {
	local derived=$work/derived-$2${BLOODY_SLOT:+-$BLOODY_SLOT}
	perl -e 'alarm 180; exec @ARGV' xcodebuild -quiet -project "$project/$name.xcodeproj" -scheme "$name" -configuration "$1" \
		-destination 'generic/platform=iOS Simulator' -derivedDataPath "$derived" \
		CODE_SIGNING_ALLOWED=NO COMPILER_INDEX_STORE_ENABLE=NO build >"$work/logs/$name-$2.log" 2>&1 </dev/null || return 1
	mkdir -p "$out/$2/$name.app"
	rsync -a --delete "$derived/Build/Products/$1-iphonesimulator/$name.app/" "$out/$2/$name.app/"
}
pids=() failed=0
for config; do one "$config" "$(low "$config")" & pids+=($!); done
for config; do
	if wait "${pids[0]}"; then echo "== $name $config: built"; else echo "== $name $config: FAILED"; failed=1; fi
	pids=("${pids[@]:1}")
	sed "/Supported platforms for the buildables/d; s|$project/Sources/||g" "$work/logs/$name-$(low "$config").log"
done
exit $failed

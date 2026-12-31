#!/bin/bash
# Plays a list of steps (see README.md) on an app in Apple's simulator and writes down what it shows.
#   apple.sh NAME.app STEPS.txt OUT
#   apple.sh run NAME.app OUT     only runs the app, for up to 20 s: OUT/apple.txt gets what it
#                                 printed, OUT/apple.png the screen at the end
#                                 VAMP_SECONDS=60 lets it run longer, VAMP_PAUSE=60 takes
#                                 hardly any pictures meanwhile, for apps that measure time
#   apple.sh prepare              only builds the player and boots the simulator
# OUT gets NAME.png and NAME.json for each shot, app.log and result.json. Exits 1 if the steps
# could not be played at all; those that failed are in result.json and on stdout.
set -u
PATH=/usr/bin:/bin:/usr/sbin:/sbin
here=$(cd "$(dirname "$0")" && pwd)
work=${VAMP_WORK:-$here/work}
device=${VAMP_DEVICE:-vamp-ref}
kind=com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro
derived=$work/derived-play
mkdir -p "$work/logs" "$work/results"
# One at a time: there is one simulator.
[ "${VAMP_LOCKED:-}" = 1 ] || VAMP_LOCKED=1 exec lockf -k "$work/simulator.lock" "$0" "$@"

udid() { xcrun simctl list devices available | sed -nE "s/^ *$device \(([0-9A-F-]{36})\).*/\1/p" | head -1; }
# Prefer simulator runtime 18, then the newest available runtime from version 17 onward.
runtime() {
	xcrun simctl list runtimes available | sed -nE 's/^iOS ([0-9]+)\.([0-9]+).* - (com[^ ]*).*/\1 \2 \3/p' |
		awk '$1 >= 17 { n = $1 * 1000 + $2 + ($1 == 18 ? 1000000 : 0); if (n > best) { best = n; id = $3 } } END { print id }'
}
prepare() {
	id=$(udid)
	if [ -z "$id" ]; then
		id=$(xcrun simctl create "$device" "$kind" "$(runtime)") || return 1
	fi
	if ! xcrun simctl list devices | grep "$id" | grep -q Booted; then
		xcrun simctl bootstatus "$id" -b >/dev/null || return 1
		xcrun simctl ui "$id" appearance light
		# The same status bar in every picture, and no keyboard tutorial over the first one.
		xcrun simctl status_bar "$id" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
			--cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
		xcrun simctl spawn "$id" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
	fi
	if [ "$here/play/log.c" -nt "$work/log.dylib" ]; then
		xcrun -sdk iphonesimulator clang -target arm64-apple-ios17.0-simulator -dynamiclib "$here/play/log.c" -o "$work/log.dylib" || return 1
	fi
	run=$(ls "$derived"/Build/Products/Play_*.xctestrun 2>/dev/null | head -1)
	if [ -z "$run" ] || [ "$here/play/Play/Play.swift" -nt "$run" ]; then
		xcodebuild -quiet -project "$here/play/Play.xcodeproj" -scheme Play -destination 'generic/platform=iOS Simulator' \
			-derivedDataPath "$derived" COMPILER_INDEX_STORE_ENABLE=NO build-for-testing >"$work/logs/play-build.log" 2>&1 ||
			{ cat "$work/logs/play-build.log"; return 1; }
		run=$(ls "$derived"/Build/Products/Play_*.xctestrun | head -1)
		touch "$run"
	fi
}

prepare || { echo "error: no simulator or no player"; exit 1; }
[ "$1" = prepare ] && { echo "$device $id"; exit 0; }

picture() { xcrun simctl io "$id" screenshot --type=png --mask=ignored "$1" 2>/dev/null; }

if [ "$1" = run ]; then
	app=${2%/} out=$3
	mkdir -p "$out"
	bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist") || exit 1
	xcrun simctl uninstall "$id" "$bundle"
	xcrun simctl install "$id" "$app" || exit 1
	# On a terminal the app's lines come out as they are printed. simctl ends when the app does,
	# and adds a line of its own with the process id.
	xcrun simctl launch --console-pty "$id" "$bundle" > >(head -c 5000000 | tr -d '\r' | sed "/^$bundle: [0-9]*$/d" >"$out/apple.txt") 2>&1 </dev/null &
	launch=$! seconds=${VAMP_SECONDS:-20} end=$((SECONDS + ${VAMP_SECONDS:-20}))
	# Keeps the last picture after which the app was still there, not the home screen it leaves behind.
	# simctl notices the end of the app late, so this looks for the app's own process.
	here_still() { pgrep -f "/$id/data/Containers/Bundle/.*/$(basename "$app")/" >/dev/null; }
	sleep 0.5
	while kill -0 $launch 2>/dev/null && [ $SECONDS -lt $end ]; do
		picture "$out/next.png"
		here_still && [ -f "$out/next.png" ] && mv "$out/next.png" "$out/apple.png"
		sleep "${VAMP_PAUSE:-0.2}"
	done
	[ -f "$out/next.png" ] && rm "$out/next.png"
	if kill -0 $launch 2>/dev/null; then
		xcrun simctl terminate "$id" "$bundle" 2>/dev/null
		echo "run: stopped after $seconds s"
	else
		echo "run: the app ended by itself"
	fi
	[ -f "$out/apple.png" ] || echo "run: it ended too soon for a picture"
	wait $launch
	sleep 0.2 # for the last lines
	exit 0
fi

app=${1%/}
mkdir -p "$3"
script=$(cd "$(dirname "$2")" && pwd)/$(basename "$2") out=$(cd "$3" && pwd)
bundle=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist") || exit 1
result=$work/results/$(basename "$app" .app)-$(date +%s)-$$.xcresult
# A new copy, so that nothing is left of what an earlier run saved.
xcrun simctl uninstall "$id" "$bundle"
xcrun simctl install "$id" "$app" || exit 1
TEST_RUNNER_PLAY_BUNDLE=$bundle TEST_RUNNER_PLAY_SCRIPT=$script TEST_RUNNER_PLAY_OUT=$out \
	TEST_RUNNER_PLAY_LOGGER=$work/log.dylib \
	perl -e 'alarm 300; exec @ARGV' xcodebuild test-without-building -xctestrun "$run" -destination "platform=iOS Simulator,id=$id" -destination-timeout 20 \
	-resultBundlePath "$result" >"$work/logs/play.log" 2>&1 </dev/null &
test=$!
# Pictures that can only be taken from the outside, see askMac in Play.swift.
while kill -0 $test 2>/dev/null; do
	for want in "$out"/*.want; do
		[ -f "$want" ] && picture "${want%.want}.png" && rm "$want"
	done
	sleep 0.1
done
wait $test
echo "xcodebuild test: $?"
xcrun simctl terminate "$id" "$bundle" 2>/dev/null
[ -f "$out/result.json" ] || { tail -40 "$work/logs/play.log"; exit 1; }

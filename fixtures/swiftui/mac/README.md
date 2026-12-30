# Building our SwiftUI apps on a Mac

This folder is only for what Apple's simulator shows: it builds the apps and records references. bloody-ios
itself needs none of it. There, tests are written in Blood with `nav` (../../../docs/NAVIGATION_DSL.md), and
`../compare.py` compares its screens with the pictures and places recorded here.

Needs Xcode with an iOS 17 or later simulator runtime. No packages, no signing identity.
Everything these scripts make goes to `work/` next to them (or `$BLOODY_WORK`).

```sh
./build.sh ../Tasks out                 # out/release/Tasks.app and out/debug/Tasks.app
./build.sh ../Tasks out Release         # only one of them
./apple.sh out/release/Tasks.app steps.txt out/apple      # the moments of Tasks in ../compare.py
```

`build.sh` takes the `*.swift` files of any folder. The app gets the folder's name, the bundle id
`dev.bloody.<name>`, iOS 17.0, arm64, iPhone, portrait and light (`preferredColorScheme` still works).
`app.pbxproj` is the project template. Swift is in language mode 5 without default main actor isolation.

`apple.sh` plays a list of steps, one in a line, such as `tap Add`, `run 1000`, `expect New Task` or `shot adding`;
all of them are in `play/Play/Play.swift`. It is a format of this player alone, for XCTest: `bloody` does not read
it, and no such lists are kept here. Write one when you need new references, with the `shot` names of `WAYS`
in `../compare.py`. It is played on a simulator called `bloody-ref` (iPhone 16 Pro, iOS 18 if installed,
otherwise the newest; made and booted on first use). `play/` is the UI test that does it. It writes:

- `NAME.png`, `NAME.json` for each `shot NAME`: the screen at 3x and the accessibility tree as a flat list
- `result.json`: each line, whether it was ok, why not, and where a tap went
- `app.log`: what the app printed; `app-errors.log`: its stderr, where the system also writes

`./apple.sh run out/release/Tasks.app out` only runs the app, for up to 20 seconds or until it exits:
`out/apple.txt` is what it printed and `out/apple.png` the screen. `BLOODY_SECONDS=60` in front lets
it run longer, `BLOODY_PAUSE=60` takes one picture instead of several a second, for apps that measure time.

Good to know:

- `run N` counts from the moment the finger went up. XCTest's waiting for the app to be idle is off.
- `tap` and `expect` try for two seconds, `refuse` looks once.
- `double NAME` or `double x,y` with `@` taps twice, a `drag` over less than 2 points is a finger that stays
  for that time, and `\u{8}` in `type` is the delete key.
- A switch is tapped on its knob and a button on its text, if it has one with the same label.
- Nothing can be seen in the first second after the launch.
- iOS leaves the keyboard and the field out of a picture taken from inside while a password is typed,
  so such a picture is taken from the Mac.

To clean up: `xcrun simctl delete bloody-ref`, and delete `work/`.

The apps target iOS 17.0. A folder with an empty file `TARGET18` is built for iOS 18.0 instead, one with `TARGET26` for iOS 26.0.
An app that makes its `UIWindow(frame:)` itself, without scenes, gets no scene entry in its Info.plist; with one, its window is never seen.

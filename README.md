<img src="assets/icon.svg" width="64" height="64" alt="">

# bloody-ios

Runs compiled iOS apps on Linux. No Mac, no Xcode, no Apple code: the app's own arm64 machine
code runs natively, and everything it calls (libSystem, the Objective-C runtime, Foundation,
UIKit, the Swift runtime, SwiftUI) is written here, in [Blood](https://github.com/anomalyco/blood).

A running app can be frozen and forked in well under a millisecond, so one box holds thousands of
live copies.

It needs Linux on arm64: the code of the apps is not translated.

## What it runs

- Simulator builds: `xcodebuild -sdk iphonesimulator`, or any toolchain for
  `arm64-apple-ios-simulator`. Release and debug builds of Swift, Objective-C, C, C++, Rust and
  React Native.
- Released apps: unpack the `.ipa` and give it the `.app` in `Payload`. Apps from the App Store are
  encrypted, and those do not run; what open-source projects publish does. An app may bring its own command line, interpreters and
  libraries: Python with numpy runs in the terminal of one that does.

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood build bloody.main -o build/bloody --lto thin
sh web/build.sh                                      # the canvas, once
./build/bloody serve MyApp.app                       # prints the address to open
```

On the canvas every phone is a live process. Fork one as often as you like, and tap in each. A
running app can also be explored by itself: every copy tries one thing there is to do on a screen,
and new screens stay on the canvas.

```sh
./build/bloody explore MyApp.app --screens 200 --out screens      # pictures, and a script for each way there
./build/bloody script MyApp.app test.script                       # plays a test: see sim/src/script.blood
./build/bloody stress MyApp.app 3000 play test.script             # the same test in 3000 live copies
```

Hot reload: with a build command and a folder to watch, every phone on the canvas follows when you
edit the source, each on the screen it was on.

```sh
sh fixtures/guests/build.sh
./build/bloody serve build/guests/tap --build "sh fixtures/guests/build.sh tap" --watch fixtures/guests
```

`BLOODY_FILES=notes.txt:pictures/` puts files of yours into the phone's own folder, where apps can
open them. More such switches are in [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), with how it all works.

## What to know

- **An app runs with your rights.** The simulator is no sandbox: its code runs natively in a process
  of yours. Run apps you do not trust in one, such as `bwrap --unshare-all`.
- The phone has no network: requests fail as they do offline. An app can still talk to a server of
  its own.
- `bloody missing MyApp.app` lists what an app imports that is not written yet. Such a function
  answers zero and is reported when it is called; `BLOODY_STRICT=1` stops there.
- Web views show pages as text, boxes and pictures, run their scripts (in an interpreter of ours) and take
  taps and keys. They are no browser: a page that needs modules, workers, canvas or WebAssembly stays empty.
- An app's extensions run as phones of their own (`bloody run App.app/PlugIns/Widgets.appex`): widgets, controls and
  Live Activities on a page with a tile for each size, share and action extensions in a sheet above another app.
  Those that only a part of iOS asks for something (Siri, thumbnails, Safari) start and are never asked.
- There is one phone, 402 by 874 points, with iOS 18's looks. Its letters are Inter, not Apple's San
  Francisco, and its symbols are drawn here.

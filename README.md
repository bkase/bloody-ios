<img src="assets/icon.svg" width="64" height="64" alt="">

# bloody-ios

Runs compiled iOS apps on Linux. No Mac, no Xcode, no Apple code: the app's own arm64 machine
code runs natively, and everything it calls (libSystem, the Objective-C runtime, Foundation,
UIKit, the Swift runtime, SwiftUI) is written here, in [Blood](https://github.com/anomalyco/blood).

A running app can be frozen and forked in well under a millisecond, so one box holds thousands of
live copies.

```sh
export PATH="$HOME/.blood/bin:$PATH"
blood build bloody.main -o build/bloody --lto thin
sh fixtures/guests/build.sh
./build/bloody stress build/guests/workers 3000
```

To see an app on the canvas, build the page once with `sh web/build.sh` and open the address this prints. Every phone on it follows along when you
edit the app's source:

```sh
./build/bloody serve build/guests/tap --build "sh fixtures/guests/build.sh tap" --watch fixtures/guests
```

The input is a simulator build (`xcodebuild -sdk iphonesimulator`, or any toolchain that targets
`arm64-apple-ios-simulator`). How it works: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

<div align="center">

<img src="assets/avatar.png" width="160" height="160" alt="A vampire bat whose body and wings are phones">

# bloody-ios

**Run a compiled iOS app on Linux. Fork it 3,000 times. See every copy on one infinite canvas.**

[Try it](#try-it) · [What runs](#what-runs) · [How it works](#how-it-works) · [Limits](#limits) · [Docs](#docs)

</div>

![69 live copies of one app on the canvas, each on a different screen it found by itself](docs/pictures/explore.png)

<p align="center"><sub>One app exploring itself. Every phone is a live process you can tap in, inspect and fork again.</sub></p>

bloody-ios runs the app that `xcodebuild` made, unmodified. Its arm64 machine code runs natively on the
CPU. Everything it calls (libSystem, the Objective-C and Swift runtimes, Foundation, UIKit, SwiftUI and
more) is written from scratch here, in [Blood](https://github.com/anomalyco/blood). There is no Mac, no
Xcode and no Apple code at run time.

We saw the [Peach](https://peachsim.com/why) announcement and wanted to know how far we could get by
building the idea ourselves. This is an independent project with no connection to Peach or Apple.

## Fork everything

A running app can be frozen and copied in well under a millisecond. Copies share all memory until they
change it, so a test does not have to start at the beginning, and thousands fit on one machine.

One end-to-end test of the Tasks app, played in 3,000 live copies at once:

| | |
|---|---|
| Start all 3,000 copies | 238 ms, 79 µs per fork |
| All of them done | 3.39 s later, 40 playing at a time |
| Work done | 99,000 steps and 39,000 checks, 0 wrong |
| Memory | about 1.4 MB per copy |

<sub>Measured on an NVIDIA GB10 (arm64, 128 GB), limited to 8 cores. The command is [below](#test-in-thousands-of-copies).</sub>

## Hot reload that keeps its place

![Three phones on 1, 4 and 8 laps, before and after a color changed in the source](docs/pictures/hot-reload.png)

Save a source file and every phone on the canvas follows. Here one color changed; each phone kept its own
lap count. The canvas reported 22 ms for that reload.

## Look inside

![The inspector: the view tree of a SwiftUI app beside the phone, with one row selected](docs/pictures/inspect.png)

Pick anything on the screen and see where it is in the view tree, with its size, position and label, or
read the app's log.

## What runs

![SwiftUI grid, settings in dark mode, a web view, Metal shaders, and Core ML with SQLite and Core Data](docs/pictures/features.png)

- **Languages:** Swift, Objective-C, C, C++, Rust and React Native apps, as release or debug builds.
- **Frameworks:** SwiftUI, UIKit, Foundation, Swift Charts, SwiftData, Core Data, SQLite, Metal, Core ML,
  web views, widgets and app extensions, and more, each as far as apps have needed it.
- **Extensions** run as phones of their own: `bloody run MyApp.app/PlugIns/Widgets.appex`.
- **Builds:** anything for `arm64-apple-ios-simulator`, and released apps whose `.ipa` is not encrypted.

These are open-source apps as their authors published them:

![Code App, Yattee, Prisim, FileManager and Crate running](docs/pictures/real-apps.png)

<p align="center"><sub>
<a href="https://github.com/thebaselab/codeapp">Code App</a> ·
<a href="https://github.com/yattee/yattee">Yattee</a> ·
<a href="https://github.com/Alzaden/PrisimBrowser">Prisim</a> ·
<a href="https://github.com/xsxs18-dev/FileManager">FileManager</a> ·
<a href="https://github.com/oneamendez/crate">Crate</a>.
They belong to their authors and are not part of this repository.
</sub></p>

Of 46 such apps we tried, 45 get through a short script of taps without ending early. That is not a promise
that everything in them works: features that need a server, an account or special hardware do not.

## Try it

You need **Linux on arm64** (the code of the apps is not translated) and Blood. This was built with Blood
0.0.22; Blood is young, and other versions may not compile it.

```sh
curl -fsSL https://blood-lang.org/install.sh | sh
export PATH="$HOME/.blood/bin:$PATH"

git clone https://github.com/bkase/bloody-ios && cd bloody-ios
blood pkg fetch
blood build bloody.main -o build/bloody --lto thin     # a few minutes
sh web/build.sh                                        # the canvas

./build/bloody serve fixtures/swiftui/Tasks/release/Tasks.app
```

Open the address it prints. Tap in the phone, press `F` to fork it, `E` to let it explore itself, `I` to
inspect and `?` for the rest. To run an app of yours, build it with `xcodebuild -sdk iphonesimulator`, copy
the `.app` over and give its path instead.

> [!WARNING]
> **An app runs with your rights.** This is no sandbox: the app's code runs natively in a process of yours.
> Run apps you do not trust inside one, such as `bwrap --unshare-all`.

### Test in thousands of copies

```sh
T=fixtures/swiftui/Tasks
./build/bloody script $T/release/Tasks.app $T/Quick.script              # play a test once
./build/bloody stress $T/release/Tasks.app 3000 play $T/Quick.script    # in 3,000 copies
```

A test is a list of plain lines:

```
tap Finish Buy milk
expect 2 finished, 100 minutes left
tap Add
type Feed the cat
```

All commands are at the top of [`script.blood`](sim/src/script.blood). Time is virtual, so nothing waits for
an animation.

### Find every screen

```sh
./build/bloody explore $T/release/Tasks.app --screens 200 --out screens
```

Each copy tries one thing there is to do on a screen. You get a picture of every new screen, and a script
that leads there.

### Reload while you edit

```sh
sh fixtures/guests/build.sh tap         # needs LLVM 20 in ~/.local/llvm-20
./build/bloody serve build/guests/tap --build "sh fixtures/guests/build.sh tap" --watch fixtures/guests
```

Use your own build command and source folder in the same way.

### See what is missing

`./build/bloody missing MyApp.app` lists what an app imports that is not written yet. Such a function
answers zero and is reported when it is called; `BLOODY_STRICT=1` stops there. More switches are in
[ARCHITECTURE.md](docs/ARCHITECTURE.md).

## How it works

```mermaid
flowchart LR
    A["Your compiled .app<br>(arm64)"] --> B["Mach-O loader"]
    B --> C["App code runs<br>on the CPU"]
    C <--> D["Our libSystem, Swift,<br>UIKit, SwiftUI…"]
    D --> E["Display list"]
    E --> F["Canvas in the browser<br>(WebAssembly)"]
    C -- "freeze, then fork()" --> C
```

- **No emulator.** Each function an app imports from iOS is pointed at ours, with Apple's binary interface.
- **All state lives in the app's own memory**, ours included. That is why an ordinary `fork()` copies a whole
  phone, and why a copy costs only the pages it writes to.
- **Phones never draw pixels.** They send what is on the screen as a list, and the browser draws it.
- **It is all Blood**: simulator, renderer and canvas, apart from a small JavaScript shim for the browser and
  helper scripts for tests.

| Folder | What is in it |
|---|---|
| [`sim`](sim) | The simulator: loader, runtimes, frameworks, server, explorer |
| [`draw`](draw) | Fonts, display lists and turning them into pixels |
| [`viewer`](viewer), [`web`](web) | The canvas and its page |
| [`fixtures`](fixtures) | Test apps with their source, compiled, and what they do on Apple's simulator |

## Limits

- This is a prototype. Hundreds of rarely used system functions are missing.
- Apps from the App Store are encrypted and do not run.
- The phone has no internet: requests fail as they do offline.
- Web views show text, boxes and pictures and run scripts, but they are no browser. Pages that need modules,
  workers, canvas or WebAssembly stay empty.
- There is one phone, 402 by 874 points, with iOS 18's looks. Its letters are Inter, not San Francisco, and
  its symbols are drawn here, so it does not match an iPhone pixel for pixel.

## Tests

```sh
blood test                               # unit tests
sh fixtures/swift/check.sh Name...       # Swift apps, compared with Apple's simulator; no names: all
sh fixtures/guests/check.sh              # Objective-C and C apps
python3 -I fixtures/serve_test.py        # the server, as a browser uses it
```

## Docs

[Architecture](docs/ARCHITECTURE.md) · [SwiftUI](docs/SWIFTUI.md) · [Charts](docs/CHARTS.md) ·
[Letters and fonts](docs/LETTERS.md) · [Databases](docs/STORE.md) · [Protocol of the canvas](docs/PROTOCOL.md)

## License

[Apache 2.0](LICENSE), for everything written here. The fonts in [`fonts`](fonts) and [`fixtures/fonts`](fixtures/fonts) have their own licenses beside them.
iOS, Xcode, SwiftUI and UIKit are trademarks of Apple Inc.

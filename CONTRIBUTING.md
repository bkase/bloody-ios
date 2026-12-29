# Contributing

Bug reports, missing functions and test apps are all welcome. For a large change, open an issue first.

## Clean-room rule

The rule is like Wine's, and there are no exceptions. **Never** put any of this into a commit, issue or pull request:

- text of Apple SDK headers or `.swiftinterface` files, or `.tbd` stubs from an SDK
- disassembled or decompiled Apple binaries, or output of `otool`, `class-dump` and the like run on Apple's frameworks
- Apple source code that was leaked or is under a license that does not fit Apache 2.0
- fonts, icons, SF Symbols, pictures or sounds extracted from Apple's software, or traced from it

Do not work from them either: code written while looking at a disassembled framework is as unwelcome as the disassembly.
If you have seen Apple's internal source for some area, please contribute to another one.

What you may use: public documentation, open specifications and source with a fitting license (name it in a comment),
and what your own test app prints when it calls public APIs. Say in the pull request which of these it was.
This holds for code written with AI tools as well; you answer for what you submit.
[CLEAN_ROOM.md](CLEAN_ROOM.md) has the background.

## Sign-off

Every commit needs a `Signed-off-by` line, with which you certify the
[Developer Certificate of Origin](https://developercertificate.org/):

```
Signed-off-by: Name <email>
```

`git commit -s` adds it, and `git rebase --signoff main` adds it to commits you already have. Contributions are under
[Apache 2.0](LICENSE).

## Setup

You need arm64 Linux or an Apple Silicon Mac, and Blood 0.0.22.

```sh
blood pkg fetch
blood build bloody.main -o build/bloody     # add --lto thin to measure: slower to build, faster to run
sh web/build.sh                             # the canvas

blood test                                  # unit tests
blood test nav_examples                     # whole apps, in forks; needs build/bloody
sh fixtures/guests/check.sh                 # Objective-C, C and C++ apps; needs LLVM 20 in ~/.local/llvm-20
python3 -I fixtures/serve_test.py           # the server
```

[ARCHITECTURE.md](docs/ARCHITECTURE.md) explains how it all works. The rule that matters most: state of the app lives in
the app's memory, never in Blood values kept between calls, or a fork would not copy it.

## How to implement a missing Apple symbol

1. Run `./build/bloody missing MyApp.app`. It lists imports nobody has; `(optional)` ones the app can do without.
2. Run the app with `BLOODY_STRICT=1` to stop at the first missing function it really calls. Missing Objective-C *methods*
   are not imports: they show up as `unrecognized selector` when they are sent.
3. Find out what it should do, from the documentation or a probe app of your own.
4. Can it be one row? Constants and calls that are a single message go into `sim/src/rare_names.blood` (sorted by name),
   properties that only keep a value into `sim/src/props.blood` or `sim/src/late.blood`. Then go to step 8.
5. Otherwise find its file: `grep -n 'UIView ' sim/src/uikit_*.blood`, or `sim/src/fnd_*.blood` for Foundation.
6. Add an arm to the file's `Fn` enum (`ViewFn`, `UrlFn` …) and a row to its table (`VIEW_TABLE`, `URL_TABLE` …):
   `("-[UIView myMethod:]", .MyMethod)`. A C function's row has its linker name, `"_MyFunction"`.
7. Answer it in the file's `match` (`view_call`, `call_url` …). For a method `f.x(0)` is self and `f.x(2)` the first
   argument, `f.d(0)` the first double; `f.ret(v)` and `f.ret_d(v)` answer.
8. Add a test: `*_tests.blood` for plain logic, or an app in `fixtures/guests` with an `.expected` file.
9. Run `blood test`, build, and run `bloody missing` again: the name is gone.

A new file with a table is a new library. Give it a number in `sim/src/api.blood` and check that `h_gate` and `name` there
cover it. A part of UIKit also needs its arms in `part_name` and `part_call` and its `part.define` and `part.bind` in
`create`, all in `sim/src/uikit.blood`; one of Foundation is entered in `sim/src/foundation.blood`. A framework that not every
app links is a kit: see the top of `sim/src/kits.blood`. SwiftUI is different: see [SWIFTUI.md](docs/SWIFTUI.md).

## Pull requests

- One subject each, with a test that fails without the change.
- Say what you ran, and on which system.
- Report security problems privately, as [SECURITY.md](SECURITY.md) says.

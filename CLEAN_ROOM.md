# Provenance and clean-room policy

What is in this repository, what is not, and where the knowledge in it came from. It is written for whoever has to
approve bloody-ios for use at a company, and for anybody who wonders how this can exist without Apple's code.
It describes facts and rules; it is not legal advice.

## What is not here

| Not in this repository | What is there instead |
|---|---|
| Apple source code | Our own implementation, in Blood |
| Apple SDK headers, `.swiftinterface` files, `.tbd` stubs | Partial declarations for test apps, written by us from public documentation ([`fixtures/guests/sdk`](fixtures/guests/sdk)); link stubs that `bloody stubs` generates from the list of what *we* implement |
| Apple frameworks, system libraries, `dyld` caches, Xcode simulator runtimes | Our own libSystem, runtimes and frameworks ([`sim`](sim)) |
| Apple font files | Inter, Geist Mono, Source Serif 4 and Noto Color Emoji, each with its license in [`fonts`](fonts) |
| SF Symbols outlines | Our own geometric drawings ([`sim/src/symbol_art.blood`](sim/src/symbol_art.blood)), not traced from Apple's |
| iOS artwork, wallpapers, app icons | Nothing, or plain shapes |
| Brand logos | Neutral placeholders |

None of the things on the left are needed to build or run bloody-ios, and it does not download them.

**Compiled test apps.** The `.app` folders in `fixtures` are our own apps, built with Xcode. Like every app built
that way, they contain what Apple's toolchain puts into its output: inlined library code and, in debug builds, a
small launcher and a preview stub. The same goes for apps you bring. They contain no Apple framework or
simulator runtime. The simulator is not built from them; they are only test input.

## How compatibility is reached

An app calls iOS by name, with a known calling convention, and expects certain answers. We write functions with
those names that give those answers. What they should do comes from:

- **Public documentation**, including the Human Interface Guidelines for text sizes and system colors.
- **Open specifications and source**: Swift's [ABI documents](https://github.com/swiftlang/swift/tree/main/docs/ABI)
  and runtime, LLVM's file formats, [lzfse](https://github.com/lzfse/lzfse), Unicode, and Apple's public open-source
  Darwin repositories (`xnu`, `Libc`, `dyld`, `libpthread`, published under APSL) consulted as ABI and syscall
  references for the macOS arm64 host port (without copying APSL source code). One macOS hardware-probe run also read
  lines 305–385 of `mach/vm_statistics.h` from the installed macOS SDK to confirm VM flag constants (no header text
  was copied). Files that follow an open specification name it in their comments.
- **Probes**: small apps of ours run on Apple's simulator, on a Mac, that print what comes back: advance widths,
  bounding boxes, spacing, order of callbacks, and Objective-C type encodings via public iOS APIs. Pictures of our own
  apps are measured in the same way. Two areas used additional non-artwork metadata from the simulator during
  development:
  - **System symbol names (`sim/src/symbol_sizes.blood`):** the list of 8,596 public symbol names was read from the
    simulator runtime's `CoreGlyphs.bundle` name lists (excluding private symbols), then verified and measured via
    `UIImage(systemName:)`. No artwork or vector outlines were read or copied.
  - **System symbol redraws (`sim/src/symbol_art.blood`):** to improve visual alignment of our own geometric drawings,
    a Mac probe measured 3×3 ink-coverage grids for 2,450 symbols and generated short plain-text layout descriptions
    for ~630 symbols; no images, vector outlines, or glyph path data ever left the Mac, and nothing was traced.
- **Compiled nibs of our own**: `ibtool` writes a storyboard or xib as a `NIBArchive`, a plain list of classes, keys and
  values. The nib tables (`sim/src/nib*.blood`) were rebuilt on 29 December 2026 — replacing an earlier prototype pass
  that had used simulator runtime probes — so every key in them now has one of
  three sources: it is in a nib compiled from a storyboard or xib we wrote (34 test apps, 166 files; `bloody nib FILE`
  shows what is in one); it is the name of a property in UIKit's public documentation, behind the prefix that keys in
  those nibs have; or it is in the source of Swift's open
  [Foundation](https://github.com/swiftlang/swift-corelibs-foundation). Keys with none of these were removed, so a nib
  that uses one loses that setting.
- **Apps themselves**: which symbols compiled apps import, and what they do with the answers (including inspecting
  open-source third-party app binaries with `objdump`/`nm` for symbol imports and ABI behavior during compatibility
  debugging).

The results that end up here are numbers, names and behavior. That includes tables you may come across: widths of
letters (`draw/src/measured.blood`), names and bounding boxes of system symbols (`sim/src/symbol_sizes.blood`).
A few constants that compiled apps contain, such as the first word of an unused `pthread_mutex_t`, are those of
public headers, because an app would not work with others. No header text is copied.

This follows the practice of other interoperability projects: Wine implements the Windows API under the same names,
and the Liberation and Croscore fonts have the widths of other fonts with letters of their own.

"Clean room" is used here in that sense: independent code, with rules about what may go into it. It does not mean the
formal procedure in which one team writes a specification and a second, separated team implements it.

## Copy protection

bloody-ios does not circumvent technological protection measures, the subject of 17 U.S.C. § 1201 (DMCA):

- It does not decrypt FairPlay. The loader looks at whether an app is encrypted and, if it is, refuses to run it.
- It does not bypass boot or signing checks, on a phone or a Mac. It does not touch Apple's operating systems at all.
- It contains no keys, and no tools to extract or decrypt apps.

It runs apps you build yourself, and other builds that are not encrypted. Whether you may run somebody else's app is
between you and its license.

## What it is not

Some projects run Apple's own software on other machines. A Hackintosh is macOS on a PC.
[simbox](https://github.com/PARABOLAEngineering/simbox), by its README, runs Apple's unmodified simulators on Linux,
with components extracted from a copy of Xcode that the user supplies.

bloody-ios works the other way around: no Apple operating system, framework or simulator runtime ever executes on
Linux. The app's own machine code does, and every library it calls is ours. The price is that what
we have not written is missing; `bloody missing MyApp.app` lists it.

## What it is for

- Tests before a merge, in CI on Linux or macOS (arm64)
- Deterministic verification: the same events give the same run
- A fast feedback loop for AI agents that change an app

It does **not** replace Xcode for building and signing, final QA on real iOS hardware, or App Store submission. It does not
match an iPhone pixel for pixel, and a passing test here is no proof that an app works on a device.

## Rules and contacts

- [CONTRIBUTING.md](CONTRIBUTING.md): what contributors must never submit, and the sign-off on every commit
- [LICENSE](LICENSE): Apache 2.0
- [NOTICE](NOTICE): third-party data and fonts
- [SECURITY.md](SECURITY.md): running apps you do not trust, and reporting vulnerabilities

If you think something here should not be, open an issue that names the file. We will look into it and remove what does
not belong.

iOS, macOS, Xcode, SwiftUI, UIKit and SF Symbols are trademarks of Apple Inc. This project has no connection to Apple.

# How bloody-ios works

## The idea

The app's machine code runs directly on the CPU. We load its Mach-O files, and point each imported
symbol at our own implementation with Apple's binary interface. There is no emulator and no
interpreter. Needs an arm64 Linux host.

## Packages

| Package | What it is |
|---|---|
| `sim` | The simulator: a native program, `build/bloody`. The only package that touches raw memory. |
| `draw` | Display lists, fonts, and turning lists into pixels. Plain Blood, no C, so it also runs in the browser. |
| `viewer` | The infinite canvas, compiled to WebAssembly. |
| `web` | One HTML page and the small JavaScript shim WebAssembly needs to reach the browser. |

## Memory (`sim/src/world.blood`)

Everything about a running app is at a fixed address: world state, images, heap, reference counts,
thread stacks. Blood has no global variables, and that is a feature here: **all state that must
survive between two calls from the app lives in the app's own memory**, so a fork copies all of it.
Add a word to `world.blood` for a new root; allocate the rest with `heap.alloc` (freed, forked,
counted) or `world.statics` (forever). Never keep app state in Blood values across calls.

Reference counts sit in their own packed area, never in the object, so retain/release does not
copy the object's page in a fork.

## The gate (`stubs.blood`, `api.blood`, `frame.blood`)

Each import is an 8-byte stub that puts a function number in x17 and jumps to the gate. The gate
saves the argument registers in a `Frame` and calls `h_gate(number, frame)`.
`number = library * 1024 + index`. Every library file has:

- `enum Fn` and a `TABLE` from linker names to `Fn`,
- `symbols(mut out)`, which adds names (functions and data) to the linker's map,
- `call(index, f)`, one `match` over `Fn`.

Register a new library in `api.blood` (constant, `call`, `symbols`, `name`). In a handler,
`f.x(i)` reads integer argument i, `f.d(i)` a double, `f.stack()` is where stack and variadic
arguments start, `f.ret(v)` / `f.ret_d(v)` answer, `f.x(8)` is where a large struct result goes,
`f.x20()` is Swift's `self`, and `f.jump(address)` continues in the app instead of returning.

Call the app with `guest.call` / `guest.send` (never `k.Call` directly). Handlers run on the
calling thread's own stack, so they may block, and may call the app, which may call us again.

## Threads and time (`sched.blood`)

All app threads are ours and share one Linux thread. They switch only when one blocks (or spins
for 10 ms). So there are no data races inside our code and no locks are needed. Time is virtual:
it jumps to the next deadline when everyone is waiting.

Host code (`main`, `script`, `farm`) runs the app with `sched.run(until)`. When that returns, every
thread is parked and the process can be forked. The host must never call app code itself.

## Objective-C (`objc.blood`, `objc_api.blood`)

`objc.define(name, superclass, bytes)` makes a class; `objc.bind(cls, "-name:", number)` gives it a
method answered by a function number, whose handler gets self in x0, the selector in x1 and
arguments from x2. Compare selectors with `objc.sel("name")`. Instance variables of our classes
are plain offsets into the object, after the 8-byte isa. App classes that inherit from ours are
moved up automatically, so our classes can be any size.

## The screen (`layer.blood`, `draw/src/list.blood`)

Frameworks keep one tree of layers. `layer.picture()` turns it into a display list; whoever wants
pixels rasterizes the list. A running app never draws pixels.

`runloop.run()` is the main thread's loop: due work, then touches (`ui.handle`), then animation
(`layer.tick`), then `ui.update()`, then sleep.

## UIKit and QuartzCore

UIKit is split into *parts* (`part.blood`): each `uikit_*.blood` file has its own classes, one table
from `-[Class method:]` to a function, and one `call`. To add a method, add a row and an arm. A part
is a library number from `api.PARTS` on; the list is at the top of `uikit.blood`.

- Properties that only hold a value are one row in `props.blood`: class, name, offset, kind, and what
  a change asks for (redraw, layout, …). `dealloc` and copies let go of or retain them by the same rows.
- An object's fields are offsets (`V_…` for views, `CT_…` controls, `SC_…` scroll views, `TB_…` tables,
  `W_…` controllers). A subclass starts at its parent's `…_BYTES`.
- `uikit_kinds.blood` says what differs between views: natural size, layout, what to free.
- Every change of a layer goes through `graphics.put`, which turns it into a movement while an
  animation block runs. Records under a view's record without an object (a switch's knob) are *pieces*.
- `autolayout.blood` (constraints), `scrolling.blood` (physics) and `path.blood` are plain arithmetic with
  tests. `uikit_layout.blood` turns constraints into rules and the answer into frames.
- An idle app does nothing: no blinking caret, and `world.WANTS_FRAME` is set only while a scroll view
  glides.

`fixtures/guests/uikit_demo.m` and `uikit_gallery.m` are the test apps, each with a `.script` that
drives it: `./build/bloody script build/guests/uikit_demo fixtures/guests/uikit_demo.script`.

## Trying things

```sh
blood check && blood test && blood build bloody.main -o build/bloody
sh fixtures/guests/build.sh workers                    # compile a test app on Linux
printf 'tree\ntap Tap me\nexpect Count: 1\n' | timeout 20 ./build/bloody script APP
BLOODY_TRACE=1 …    # print every call the app makes
BLOODY_STRICT=1 …   # stop at the first missing function instead of answering zero
```

Always use `timeout`. Do not run bare `ls` in scripts here: it may be an alias that waits.
`git` may be a broken wrapper: use `/usr/bin/git`.

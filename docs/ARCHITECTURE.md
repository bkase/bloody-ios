# How bloody-ios works

## The idea

The app's machine code runs directly on the CPU. We load its Mach-O files, and point each imported
symbol at our own implementation with Apple's binary interface. There is no emulator and no
interpreter. Runs on arm64 Linux and arm64 macOS (Apple Silicon) hosts.

## Packages

| Package | What it is |
|---|---|
| `sim` | The simulator: a native program, `build/bloody`. The only package that touches raw memory. |
| `draw` | Display lists, fonts, and turning lists into pixels. Plain Blood, no C, so it also runs in the browser. |
| `nav` | The language for tests: the screen as a tree, acts, temporal logic, graphs. Plain Blood, no C. |
| `nav_sim` | `nav`'s phones as copies in a `bloody daemon`; the explorer for tests, and lockfiles. |
| `nav_ui` | `nav`'s phones for apps written with Blood's own `pkg/ui`, in the test's process, without the simulator. |
| `examples` | An app for `nav_ui`, Astral Observatory, and tests that use all that `nav` has. |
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

**What a copy costs is the pages it writes to.** A copy shares every page of the frozen app until it
changes one word on it, and then has 4 KB of its own. So:

- Do not sprinkle writes over what was there before the freeze. A table that gets one new row here and
  there costs a page for each of them in every copy. New rows of the method cache go to a small table
  of their own after a freeze (`world.NEW_METHODS`), and caches of types lie side by side
  (`swift.types.metadata_slot`).
- `madvise` on frozen memory brings back what the file holds, not zeros. To empty something in a copy,
  map new memory over it, as `objc.flush` does.
- `snapshot.tidy()` gives back what is not used any more: pages of the heap without a living block,
  stacks of ended threads, the host's own heap. It runs after acts have been played in many copies,
  and in a node on the canvas whenever that has grown by a quarter of a megabyte.
- To find something that is never freed, repeat an act and see whether `nav.Phone.metric("heap_bytes")`
  grows. `python3 fixtures/swift/leaks.py NAME…` does so with everything there is to do on an app's first
  screen, or with a list of acts.
- `blood build bloody.main --symbols -o build/bloody-symbols` names the functions in the backtrace of a
  crash.

## The gate (`stubs.blood`, `api.blood`, `frame.blood`)

Each import is an 8-byte stub that puts a function number in x17 and jumps to the gate. The gate
saves the argument registers in a `Frame` and calls `h_gate(number, frame)`.
`number = library * 1024 + index`. Every library file has:

- `enum Fn` and a `TABLE` from linker names to `Fn`,
- `symbols(mut out)`, which adds names (functions and data) to the linker's map,
- `call(index, f)`, one `match` over `Fn`.

Register a new library in `api.blood` (constant, `call`, `symbols`, `name`). There can be 256, and one
outside the rows in `api.USED` has no stubs. While an app is linked only the names it imports are put
together: long tables ask `links.wants` first (`links.blood`). In a handler,
`f.x(i)` reads integer argument i, `f.d(i)` a double, `f.stack()` is where stack and variadic
arguments start, `f.ret(v)` / `f.ret_d(v)` answer, `f.x(8)` is where a large struct result goes,
`f.x20()` is Swift's `self`, and `f.jump(address)` continues in the app instead of returning.

Call the app with `guest.call` / `guest.send` (never `k.Call` directly). Handlers run on the
calling thread's own stack, so they may block, and may call the app, which may call us again.

## Threads and time (`sched.blood`)

All app threads are ours and share one Linux thread. They switch only when one blocks (or spins
for 10 ms). So there are no data races inside our code and no locks are needed. Time is virtual:
it jumps to the next deadline when everyone is waiting.

Host code (`main`, `gesture`, `hand`, `daemon`, `farm`) runs the app with `sched.run(until)`. When that returns, every
thread is parked and the process can be forked. The host must never call app code itself.

## Objective-C (`objc.blood`, `objc_api.blood`)

`objc.define(name, superclass, bytes)` makes a class; `objc.bind(cls, "-name:", number)` gives it a
method answered by a function number, whose handler gets self in x0, the selector in x1 and
arguments from x2. Compare selectors with `objc.sel("name")`. Instance variables of our classes
are plain offsets into the object, after the 8-byte isa. App classes that inherit from ours are
moved up automatically, so our classes can be any size.

## Foundation (`foundation.blood`, `fnd_*.blood`) and dispatch (`dispatch.blood`, `runloop.blood`)

`foundation.blood` has the table of classes, comparing, hashing and describing; each `fnd_` file has
one kind of object: its layout in the first comment, a `TABLE` of methods, and one `match`. Every
file is a library of its own for the gate (from `api.FOUNDATION_PARTS` on).

- A class of ours carries its family in a tag, so `foundation.family(o)` tells a string from an
  array with one load. It is 0 for the app's own subclasses: those are asked by message.
- `new_…` answers an object the caller owns, the plain name (`string`, `array`) an autoreleased one.
- CoreFoundation's functions work on the same objects.
- The app reads its own folder from the host; everything it writes stays in its memory, so a fork
  has its own files. There is no network but the one between an app and itself, unless `BLOODY_HOST_LOOPBACK=1`: then
  `NSURLSession`, and nothing else, also reaches servers of this machine at 127.0.0.1 (`fnd_host_links.blood`). While such
  a connection is open, runs cannot be repeated exactly. The app's clock goes no faster than the real one as long as a server has
  something to answer: a request, a web socket that opens, or, for up to 100 ms, one that was just sent something. While `nav.advance` lets
  time pass, every open connection counts, as whoever asks for time may be waiting for news from a server; and so does having no network under
  `BLOODY_HOST_LOOPBACK=1`. After every other act of a test, a web socket or a `text/event-stream` that is only open holds up
  nothing: the clock jumps to the next timer as ever, once what has arrived is heard (`foundation.pace`). A fork closes
  its descriptors at once, so the original keeps its connections and the copy finds that it has lost them.
  Servers also look at dates and at numbers that are to be used once. So with `BLOODY_HOST_LOOPBACK=1` the app's date
  is this machine's, unless `BLOODY_NOW` says another: it is put right at every fork and before every act, for the clock
  of a phone nobody touches stands still. Then the phone is in this machine's time zone, too (`TZ`, or `/etc/localtime`), so
  that "today" is the same day for both; otherwise it is in GMT. Both the first launch and each fork draw fresh random numbers; with `BLOODY_SEED` they depend
  only on that and on which fork it is.
- Queues other than the main one run on a few app threads that are used again. The main queue,
  timers and delayed messages are work in the main thread's run loop.

`sh fixtures/guests/check.sh` runs the Foundation test apps and compares what they print with what
an iPhone prints.

## The screen (`layer.blood`, `draw/src/list.blood`)

Frameworks keep one tree of layers. `layer.picture()` turns it into a display list, with the status
bar, Dynamic Island and home bar of `chrome.blood` on top (for UIKit and SwiftUI apps); whoever wants
pixels rasterizes the list. A running app never draws pixels.

`chrome.blood` also decides what is black and what is white up there. A page with a style of its own is
asked (`preferredStatusBarStyle`, `preferredColorScheme`), and so is one that hides the signs or the home
bar (`uikit_status.blood`, `swiftui_status.blood`); without one the clock goes by the ground behind it.
The home bar leaves two seconds after the last touch.

What an app shows has names for those who cannot see it, and tests find things by the same names: a
layer has a label, an identifier and, if that is not all of it, the part of it that shows anything
(`layer.set_seen`). `swiftui_spoken.blood` says which views are elements and how large they are.
What modifiers say of a layer lies over what it says of itself, and can be taken back (`layer.say_over`).

`runloop.run()` is the main thread's loop: due work, then touches (`ui.handle`), then animation
(`layer.tick`), then `ui.update()`, then sleep.

## The server (`serve.blood`, `node.blood`, `session.blood`)

`bloody serve APP` is one process with one loop that never blocks. Every node is a process of its
own, a fork of the node it came from, and talks to the server over a Unix socket (`link.blood`);
the browser only ever talks to the server ([PROTOCOL.md](PROTOCOL.md)). All of them are children of
the server, whoever they were forked from, so it learns how each ended.

A node runs the app with `sched.run_for` up to what the real clock says, sends a picture if
`layer.version()` moved and somebody watches, and sleeps until the app's next deadline or the next
message. An idle node uses no CPU. A crash is caught in `crash.blood`: the process stays, with its
last picture, its log and its past.

One process per build keeps the app as it was right after launch, frozen. New nodes fork from it.
On a reload the new build gets such a process, the server collects every node's past (`session.blood`:
its events, with app time), makes a tree of them, and the new process plays that tree, forking where
the pasts part. When every node has arrived, the server swaps them all at once and ends the old
build's processes. What makes this work is that a run depends on nothing but its events: do not let
real time, real randomness or addresses from the host into the app.

A framework has nothing to do for this: events come through `ui.handle` and pictures from the
layers. If it puts a `draw.Op.Image` in a layer it must give the file to `images.add` first.

## Servers on this machine (`fnd_host_links.blood`, `fnd_arriving.blood`)

An app that talks to a server can be run against one on the host, with `BLOODY_HOST_LOOPBACK=1`. Without it nothing
here is reached. It is for `NSURLSession` and what Swift makes of it, and for the pages of web views with all they bring
along, which are fetched with that; over `http` and `ws`, to `localhost` and `127.0.0.1`
exactly; those are never looked up, and a redirect is asked the same question. A server within the app comes first. BSD
sockets, `NWConnection`, web sockets of pages, `https` and `Data(contentsOf:)` see only the phone. Each request has a connection of
its own.

- **No threads, no locks.** `fnd_host_links.blood` has the connections: to the app each is a socket like those within it.
  The host moves the bytes while the app's threads wait, and before each leap of the clock.
- **As it comes.** An answer from outside may never end. `fnd_arriving.blood` hands it on piece by piece, to a delegate or to
  a task that reads `URLSession.bytes(for:)`; whoever has a completion handler gets the whole. If nobody reads, or the task
  is suspended, the server has to wait.
- **Time.** While an answer is awaited, the app's clock runs no faster than the real one, or 90 seconds of patience would be
  over at once; but servers are waited for no longer than 30 seconds an act. Runs like this are not repeatable, as the server
  is not.
- **Streams of events** (`text/event-stream`) are open all the time and do not hold the clock. It keeps beside the real one for
  25 ms after a server has said something. The daemon says what it lets time pass for (`sched.pass_for`). For an app to come to
  rest after an act, the clock leaps. `nav.advance` may be somebody waiting for the server: then the clock is at most 400 ms
  ahead of the real one, and a word from the server ends the wait at once. After 3 seconds without an event (comments are none)
  it leaps there, too. After 30 seconds of the app's without a word from a stream, the server gets up to 6 real ones to show
  that it is alive, or apps would give up a healthy stream. Where nobody says what time passes for, as in `bloody run` and on
  the canvas, every connection counts and time is real.
- **The door.** Python's servers let five wait, and the kernel tries the others again after 200 ms or a second. So no more than
  four connections at a time are new to a server, and one that is not let in within 5 ms knocks again.
- **Forks.** The connection stays with the process that had it. The copy closes its descriptors first of all, without a word
  to the server, and its loads end with -1005, as after a phone has slept; a GET that nothing has come of yet is asked again.
- **`network off`**, and so `nav.Disruption.NetworkBlip`, breaks open connections with -1005, and new ones fail with
  -1009 until the network is back.

## Tests (`daemon.blood`, `semtree.blood`, `probe.blood`, `gesture.blood`, `nav`)

Tests are Blood programs of their own, which know nothing of `sim` and so compile at once. They say what they
want in the language of `nav`; [NAVIGATION_DSL.md](NAVIGATION_DSL.md) explains it and has the frames of the socket.

- `xctest.blood` is `bloody xctest APP TESTS`: loads a bundle of compiled tests, whose main thread then runs
  `xctest_runner.blood`, in the app's own time. `xctest_names.blood` has the names of XCTest, `xctest_asserts.blood` the
  assertions of Swift. The classes that drive an app are in `xcui_actions.blood`; `xcui_client.blood` is their connection
  to a `bloody daemon` with the app, and `xcui_query.blood` makes the elements of its tree and finds them.
- `daemon.blood` is `bloody daemon APP --socket PATH`: one process that keeps the app as it was after its launch,
  frozen, and passes requests on. Every phone is a fork of that or of another phone, in a process of its own, so a
  crash ends one phone and not the test, and a test can hold several. Named snapshots in it are for tests in other
  processes to begin from, at the same time. An app gets 40 seconds of computing for an act.
- `hand.blood` does one `nav.Act` to the app in its process and lets it come to rest. `bloody stress … play`
  uses it as well.
- `semtree.blood` puts together what is on the screen: SwiftUI's layers, UIKit's views, elements that a view only
  tells about (`accessibilityElements`), pages. `nav`'s locators find things in it. A tree is made in a fork that is
  thrown away, so asking an app changes nothing in it.
- `probe.blood` is the way in for apps that want to tell more: `dlsym` finds `bloody_probe_v1`, a table of functions
  for the route, facts, numbers and seeds. On a real phone there is no such symbol.
- `gesture.blood` moves fingers, presses keys, lets time pass and takes pictures. `session.blood` writes down what
  was done, for reloads.

In `nav`, a phone is the service `Phone`, and what a test wants besides is a layer around it: `Phone.Monitor` checks
laws after each act, `Phone.Adverse` disturbs, `Phone.Traced` writes down. `nav.tl` has the laws: about one run (past
and future), about the graph of all runs, about margins, and about twins. `nav_sim.Daemon` is a `Phone` over the socket.
`nav_ui` makes one of a `ui.ios.Surface`, for apps in Blood, so the same tests run without a simulator.

`bloody explore --out` writes such tests (`NNN.blood`) and the graph of what it found (`graph.json`).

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

- What Swift apps see of UIKit beyond its classes (configurations, accessories, snapshots, data
  sources) is in `uikit_structs.blood`, `uikit_overlay.blood` and `uikit_diffing.blood`; section 17 of
  `SWIFTUI.md` says how they belong together.

`fixtures/guests/uikit_demo.m` and `uikit_gallery.m` are the test apps. `./build/bloody serve
build/guests/uikit_demo` shows one, and `./build/bloody explore build/guests/uikit_demo` goes through it.

## Extensions (`extension.blood`, `kit_widget_home.blood`, `kit_widget_live.blood`)

An `.appex` is run like an app: its program starts in `NSExtensionMain`, which is `extension.begin`. It may read all
of the app around it and uses its libraries. Nothing connects the two phones; what is shared through an app group
is not shared here.

- Widgets: the function the compiler noted in `__swift5_entry` makes the `WidgetBundle`; every configuration leaves
  a record, and a page shows a tile for each family it supports. Timelines run by the virtual clock, with their
  reload policy (five minutes at least). Controls and Live Activities follow. An activity needs data that only the
  app has: the app's phone says it as JSON when it calls `Activity.request`, and the extension is started with that
  text (`BLOODY_ARGS='{"attributes":…,"state":…}'`).
- Share and action extensions: the class or storyboard named in `Info.plist` is shown as a sheet above a page that
  stands for another app. It gets one `NSExtensionItem` with what the phone was started with (an address, the path of
  a file, or words), or else with something its activation rule takes. Once it has called
  `completeRequest` or `cancelRequest` the page says how it ended.

## Metal (`kit_metal.blood`, `gpu_*.blood`)

There is no graphics processor here, and shaders run all the same. A shader is compiled for lanes of 64
pixels, vertices or threads: `gpu_air.blood` reads the compiled ones in an app's `.metallib` (LLVM bitcode),
`gpu_msl.blood` compiles source that an app brings along. Both make the same steps (`gpu_code.blood`),
`gpu_tidy.blood` leaves out what nobody needs, and `gpu_lanes.blood` does four numbers at a time.
`gpu_draw.blood` draws triangles, lines and points with depth and blending, `gpu_texture.blood` reads and
writes pixels.

What an app commits is a list of records (`gpu_work.blood`). If all a list does is to paint something for a
layer, it waits until somebody looks at that picture: an app that draws sixty times a second costs next to
nothing while nobody watches, also in a thousand copies. Anything that reads what was made, or changes what
is needed for it, does the waiting work first.

Once an app uses buffers that name other buffers and textures, nobody can tell what a list needs, and nothing
waits any more. Threads that wait for each other stop their machine at the barrier and go on when all have come.

There is all that a phone's GPU does but this: tile, object and mesh shaders, tessellation, ray tracing, sparse
textures, places of samples that an app chooses, and counters. `MetalMore` compares the pixels with a Mac's GPU.
A `default.metallib` may also be a source: it is compiled when it is loaded, so that shaders can be changed
without Apple's tools. The tests with shaders run a second time in that way.

Core Image's kernels of an app's own (`kit_picture_kernels.blood`) run in the same way.

SwiftUI's shaders (`shaders.blood`, `swiftui_shaders.blood`) work on what a layer shows. A display list has a
picture instead of it, whose record holds the drawings and the shader; the pixels are made when somebody
looks. `colorEffect` goes over each drawing by itself and `distortionEffect` and `layerEffect` over all together, none
beyond the edges of the view, as on a phone. `bloody shaders FILE` says what becomes of a `.metallib` or a `.metal` file.

## OpenGL ES (`kit_gl.blood`, `gpu_glsl.blood`)

GL has no renderer of its own: textures, buffers and pipelines are Metal's. A shader in GLSL becomes a struct in Metal's
language, word by word: uniforms, inputs and outputs are its fields, so its functions see the globals as they did. The
first row in memory is the lowest one, as in GL; only what a layer shows is turned over. The guest `gl` draws 16 pictures,
compared with what the driver of a Linux machine draws.

## Libraries in C and their neighbours

| Kit | What | Compared with |
|---|---|---|
| `kit_xml*.blood` | libxml2: trees, pages, XPath, writing, readers | Linux's libxml2 (`xml`, `xmlmore`) |
| `kit_archives.blood`, `unpacking.blood` | libarchive; bzip2, xz, zstd, LZMA | Linux's libarchive (`archives`) |
| `rsa.blood`, `rare_keys.blood` | keys of the Security framework | OpenSSL (unit tests) |
| `kit_math*.blood`, `solving.blood` | LAPACK, BLAS, BNNS, vImage | only against itself (`maths`) |
| `kit_samples.blood` | Core Media's buffers and samples | nothing yet (`samples`) |
| `kit_ml*.blood`, `kit_vision.blood` | Core ML and Vision | a Mac (`fixtures/ml`) |
| `kit_pencil.blood` | PencilKit; its data format is our own | nothing yet (`uikit_pencil`, `uikit_picker`) |
| `kit_speech.blood` | `SpeechAnalyzer`, transcribers, languages: none is installed | nothing yet; its functions are called in unit tests |

## Web pages (`kit_pages.blood`, `js_*.blood`, `css_*.blood`, `web_*.blood`)

`kit_pages.blood` has the classes of WebKit and JavaScriptCore. Behind them is an engine of our own:

- **The language** (`js_run`, `js_grammar`, `js_objects`, …) works on cells in the app's memory, so a fork has its page
  with it. A `JSContext` of an app has the same engine and no document: whatever asks for one must bear that there is none.
- **The page.** `js_dom` has the nodes, `css_*` reads sheets and says what counts for an element, `web_*` lays out and paints
  with the operations everybody else draws with. A change of a script marks the page; it is laid out once, when somebody asks.
- **Frames** (`js_frames`) are a second window and document in the same context, each in a view of its own. An app is asked
  about a frame after it has heard what the scripts before it posted.
- **`canvas`** in two dimensions (`js_canvas`) is a display list; WebGL (`js_gl`) goes through `kit_gl` to our shaders.
- **Media queries.** What `matchMedia` gave tells its listeners when the phone turns, the text grows or darkness falls.
- **No network** but what the app serves itself, and this machine if you allow it. Web Audio runs its clock and is silent, as is the rest of the phone.

To compare, a page runs in a browser engine on Linux as well; `fixtures/guests/web_*.m` are compared with Apple's simulator.
One difference is known: `scrollTo` beyond the end of a page says so until the script is over on Apple's, and stops at the
end at once here.

## Services that need an account, a camera or a server

CloudKit, WeatherKit and Live Text answer as they do in Apple's simulator without an account: they refuse with the same
error, or look and find nothing. What such an object is told to remember it remembers. The table `REFUSALS` in
`swift_strangers.blood` has the errors, `kit_scan.blood` the types of VisionKit; `fixtures/swift/SvcAbsent` compares.

## Letters and words (`typeset.blood`, `faces.blood`, `uikit_rich.blood`, `draw/src/measures.blood`)

Text is as wide as on an iPhone, in letters of free fonts that are drawn into Apple's measured widths. Fonts an
app brings are read from their files. [LETTERS.md](LETTERS.md) explains both, how attributed strings,
languages and formats work, how to measure Apple's letters again, and what is not there.

## Swift and SwiftUI (`swift*.blood`, `swiftui*.blood`)

A Swift app expects its libraries to have been compiled by Apple's compiler: it refers to their
types through descriptors and to their protocols through witness tables, and lays out its own
structures around theirs. We declare those things in tables and generate the real binary forms:

- `swift.types.Type { name, of, has }` is a type by its mangled name, its generic parameters with
  their conditions, and its fields. Layout, metadata and value witnesses follow from the fields.
  Where the public ABI fixes a layout (frozen types, inlinable code) the fields are Apple's; where
  it does not they are ours.
- `swift.types.Protocol { name, wants }` lists requirements in witness-table order.
- `swift.witness.Conformance { name, of, to, wants, gives }` connects the two; `gives` names
  functions from the tables, or associated types.

`swift.names` turns mangled names into metadata, `swift.meta` makes metadata, `swift.values` copies
and destroys values, `swift.code` holds the few machine-code pieces (calls with Swift's extra
registers).

Both sides are split into **parts**, one file each (`swift.parts`, `swiftui.parts`). A part has its
own library number (`api.LISTS` …) and thus 1,024 function numbers, its own tables of types,
protocols, conformances and functions, `call`, and 32 words of the world at its `ROOT`. All
protocols are declared first, then all types, then all conformances, so parts may refer to each
other freely. Adding to a part touches no other file.

[SWIFTUI.md](SWIFTUI.md) explains how a SwiftUI view becomes a picture, and how to add a view, a
modifier, a control, a container and so on, with an example of each.

### Tasks, Combine, logs (`swift_task*.blood`, `swift_flow.blood`, `oslog.blood`)

A Swift task (`swift.task`) is a heap object. While it waits, all there is of it is a function and
a context to go on with: no thread, no stack. So a fork copies sleeping tasks like any other
data, and they cost no CPU. Ready tasks run on a few green threads, those of the main actor on the
main thread (`swift.executor`). `swift_async.blood` explains how one of our functions can be
`async`: its row in a part's table starts with `~`, and it ends in `finish`, `leave` or `call`.

Combine is a chain of *steps* (`swift.flow`), one per operator; values go down it and demands go
up. Whoever needs to know that an `ObservableObject` is about to change calls
`swift.flow.watch_object(object, code, me)`, and `unwatch` when it no longer matters.

What an app logs is dropped unless `BLOODY_LOG=1` is set, which writes it to stderr.

### What apps keep (`predicates*.blood`, `store*.blood`, `swiftdata*.blood`, `coredata*.blood`)

SwiftData and Core Data are two faces of one engine whose rows, files included, are in the app's memory.
[STORE.md](STORE.md) explains it, and how to add to it.

### Swift Charts (`charts*.blood`)

A `Chart` is a view whose content is a description of marks until it knows how large it is; then it is
laid out and drawn in one go. [CHARTS.md](CHARTS.md) says how, how to add to it, and what is not there.

### Debug builds

Xcode's debug build of `NAME.app` is a small executable that links `NAME.debug.dylib`, which has
the app, and looks up its entry point there. The loader takes both as they are (`loader.blood`);
the previews such a build carries are declared in `swiftui_previews.blood`, and nobody shows them.

`fixtures/swiftui/missing.sh APP.app` lists what an app imports that nobody has yet.
`fixtures/swift/check.sh` runs small Swift programs and compares what they print with what they
printed on Apple's simulator.

### Released apps

An `.ipa` is a build for the device: its imports are the same, only its chained fixups and its nibs
differ now and then. What apps of the world need that small tests do not:

- **Rare functions.** `rare_names.blood` has sorted lists of `name=what`: what a call answers when that is
  a constant, or `.` when `rare_*.blood` does something. `props.blood` and `late.blood` do the same for
  properties. Start there before writing a new file.
- **Missing functions** get a stand-in that answers zero and says so once (`api.missing`), because
  most of what an app imports it never calls. `bloody missing` lists them, `BLOODY_STRICT=1` stops.
- **What the app overrides.** UIKit asks an object by message for what an app may have changed: `loadView`
  asks for `nibName`. Reading our own field instead works in every test and fails in the next app.
- **Finding out.** `bloody explore APP --screens 300 --out FOLDER` walks through an app and names what
  crashed, with the way there. That is the quickest way to learn what an unknown app lacks.

Libraries can come and go while the app runs. `dlopen` (`loader.blood`, `link_late`) maps a file of the
bundle with all it needs, and gives its thread-local variables a place in what every thread has to spare;
nobody touches that memory before. `dlclose` unloads an image, runs its endings and maps it anew the
next time, unless it has classes, Swift types or thread-local variables: Apple's stay, too.

A thread that writes to a pipe lets the reader go first, and an open pipe that is empty is not at its
end (`fnd_handles.blood`): apps wait in a loop for what their reader has not seen yet, and virtual time
stands still while a thread is busy.

Files that the user picks lie in `phone.files`; the sheets for photos and files are ours, in the app's
own process, so a test can press everything in them.

## Particles, the palette of tools, paste buttons

`layer_particles.blood` works out where a `CAEmitterLayer`'s particles are from the time and a seed alone, so nothing is
stored for a picture and a fork shows the same ones. `kit_pencil_picker.blood` is the palette above a canvas that is first
responder. A `UIPasteControl` (`rare_more.blood`) is pale until something on the pasteboard fits the `pasteConfiguration`
of its target.

## Trying things

```sh
blood check && blood test && blood build bloody.main -o build/bloody
sh fixtures/guests/build.sh workers                    # compile a test app on Linux
sh fixtures/guests/check.sh                            # run test apps with known output
blood test nav_examples                                # tests with nav; yours can use nav_sim.Daemon("APP")
python3 -I fixtures/serve_test.py                      # test the server like a browser would
python3 -I fixtures/loopback_test.py                   # test an app that talks to a server of this machine
BLOODY_TRACE=1 …    # print every call the app makes
BLOODY_LOG=1 …      # print what the app writes to Apple's log
BLOODY_STRICT=1 …   # stop at the first missing function instead of answering zero
BLOODY_ARGS="-demo" … # launch arguments, as a scheme in Xcode gives them
BLOODY_ENV="A=1 B=2" … # the app's environment; for values with spaces a line each, the last one ending in a newline
BLOODY_NOW=1798191660 … # the app starts at that second after 1970, not on 1 January 2026, 9:41 UTC
                    # (or, with BLOODY_HOST_LOOPBACK=1, now)
BLOODY_HOST_LOOPBACK=1 … # `NSURLSession` may load from http:// and ws:// servers at 127.0.0.1 or localhost
BLOODY_FILES=a:b …  # files and folders of this machine's that are to be on the phone
BLOODY_SHOTS=dir …  # where `nav.shot("NAME")` puts NAME.png and NAME.frames
BLOODY_BIN=path …   # the `bloody` that tests start; BLOODY_DAEMON=socket: a daemon that runs already
                    # (`nav_sim.Daemon.WithArgs(APP, ARGS)`: a phone in it with launch arguments of its own)
BLOODY_SNAPSHOT=name … # with BLOODY_DAEMON: phones of `nav_sim.Daemon` are copies of this snapshot in it, not launches
                    # (`nav_sim.save_snapshot`; `python3 -I fixtures/pinned.py -h` does all of it)
BLOODY_PACE="250 100 1000" … # after each act of a test: at least so many ms, until nothing moves for so many, at most so many (500 250 2000)
BLOODY_SEED=7 …     # other random numbers; the same seed gives the same ones again
```

`bloody stress APP COPIES` forks that many copies at once and says what each costs; with `play FILE` every
copy does the acts in that file, a JSON list of `nav.Act`, and answers that differ from the first copy's are counted. All are
there from the start, but only twice as many as there are processors play at a time: a copy needs
several times more memory while it plays than when it waits.
`fixtures/swift/check.sh` is the large test: small programs, each with what Apple's simulator printed or
showed. Of apps that somebody has to touch it only says that they start.

To measure, and for a program that others use, add `--lto thin` to `blood build`: it takes a minute
instead of seconds, and our own code runs three times as fast, because without it every read of a
word in the app's memory is a call (`k.r64`).

Always use `timeout`. Do not run bare `ls` in scripts here: it may be an alias that waits.
`git` may be a broken wrapper: use `/usr/bin/git`.

# Between the canvas and the simulator

One WebSocket at `/ws`, binary messages, little-endian. The first byte is the kind. The other end is a browser, or a
program of its own that says so with `hello`. A *node* is one
running copy of the app; nodes form a tree, because each was forked from another.

## Simulator to browser

| Kind | Body | Meaning |
|---|---|---|
| 1 node | `node u32, parent u32 (0xffffffff: none), state u8, fork_us u32, private_kb u32, name…` | A node appeared or changed. State: 1 running, 2 exited, 3 starting, 4 crashed. `name` is UTF-8 to the end. |
| 2 picture | `node u32, version u32, list…` | The node's screen, as an encoded `draw.List`. `version` goes up by one or more: pictures a browser is too slow for are left out. |
| 3 gone | `node u32` | The node was closed. |
| 4 outline | `node u32, json…` | The layer tree: `{id, name, label, hidden, frame: [x, y, w, h], children}`. |
| 5 log | `node u32, text…` | Text the app printed. |
| 6 image | `hash u64, file…` | Pixels for `Op.Image`, sent once per connection, before the first picture that needs it. If it was away for long it may come again. |
| 7 status | `json…` | `{app, version, reloads, reload_ms, nodes, private_kb, building, error, exploring, screens, tries, wrong, explore_ms}`. `reload_ms` is from the last write to the app until the first new picture; `building` is true while the build command runs; `error` is "" or text for the user, such as what the compiler said. The last five are about the explorer: whether it is at work, the screens it has found, the copies it has made for that, how many of those crashed or did not come to an end, and for how long it has been at it. |
| 8 recipe | `hash u64, recipe…` | How to make the pixels for `Op.Image`: see [Recipes](#recipes). Instead of 6, and as that before the first picture that needs it; only to who said `CAP_GPU_RECIPES`. |

## Browser to simulator

| Kind | Body | Meaning |
|---|---|---|
| 1 event | `node u32, kind u8, finger u8, x f32, y f32, dx f32, dy f32, code u32` | Touch, key or scroll; kinds as in `events.blood`, points from the top left. |
| 2 fork | `node u32, count u32` | Fork a node `count` times. Node 0xffffffff: `count` new copies as the app was at launch. |
| 3 close | `node u32` | End a node. Its children stay. |
| 4 watch | `node u32, on u8` | Send pictures for this node. Nodes off the screen are not watched and send nothing. |
| 5 outline | `node u32` | Ask for a layer tree. |
| 6 restart | `node u32` | Start this node again from launch. |
| 7 explore | `node u32, screens u32, fast u8` | Explore from this node until there are so many screens; 0 stops. Unless `fast`, copies keep to their clocks, and all of them are shown. |
| 8 hello | `caps u32` | What this end can do. Bit 0 `CAP_GPU_RECIPES`: it makes images from recipes of kind 1. Bit 1 `CAP_SHADER_RECIPES`: with bit 0, also from those of kind 2. Bit 2 `CAP_LIFT`: it lifts nodes. A browser does not send this, and gets what it always got. Best sent first, before any `watch`. |
| 9 lift | `node u32, on u8` | Somebody holds this node in front of all others: its process should run before other work of this machine. Copies that are made of it start unlifted. |

The server sends WebSocket pings between messages, which a browser answers by itself. From the
answers it knows how far the browser is, and it sends no new picture while the browser has more
than 64 KB left to read.

## Images that are worked out later

What an app has a graphics processor draw is not drawn before somebody looks. What it reads back itself
the simulator always works out on the CPU; how it gets on a screen is up to who shows it. A node hears
what all who watch it need. If each of them takes recipes, it sends those and never works out a pixel; if a
browser looks on too, it sends both, under the same name. An image that has no recipe comes as pixels, to everybody.

The name of an image is a hash of what is in it: of its recipe if the node has sent one, else of its file. So copies of
an app that have gone different ways never mean different images by one name, and the same image has one name. When
others begin to watch, the names of a node's images can change, and with them comes a new picture. The server keeps all
images of the pictures that open nodes show, and of the others the newest 64 MB. One that it no longer has
the node sends again.

## Recipes

Little-endian. A text or other bytes come after their length, a `u32`; so do lists after how many there are.
Numbers of textures, buffers and so on count from 1, and 0 is none. Constants are those of Metal (`MTLPixelFormat`, `MTLLoadAction` …)
unless something else is said. First `BLDYRCP1`, then `kind u8`.

### Kind 1: work for a graphics processor

`width u32, height u32, pixel_format u32, flip_y u8`, then these lists, `output_tex_id u32` and `opaque u8`: whether the
picture is shown as if its alpha were 1.

| List | Each |
|---|---|
| libraries | `id u32, hash u64, is_source u8, data, macros [(name, value)]`. A `.metallib`, or a source for the compiler. |
| pipelines | `id u32, is_compute u8, lib_id u32, fn0, fn1_lib_id u32, fn1, constants [(index u32, type u8, bytes)], attributes [(index u32, format u32, offset u32, buffer u32)], layouts [(index u32, stride u32, step_fn u32, step_rate u32)], colors [(index u32, pixel_format u32, blend u64)], depth_format u32, stencil_format u32, sample_count u32, alpha_to_coverage u8` |
| buffers | `id u32, bytes` |
| textures | `id u32, type u32, w u32, h u32, depth u32, format u32, layers u32, levels u32, samples u32, usage u32, storage u32, has_pixels u8, pixels`. Without pixels it is empty at first. Rows follow each other without gaps; for each layer, face or slice come all levels, the largest first. |
| samplers | `id u32, bits u64`, as `sampler` in `sim/src/gpu_texture.blood` makes them |
| depth and stencil | `id u32, depth u64, front u64, back u64`. Depth is `compare \| writes << 8`; for the others see `stencil` in `sim/src/gpu_work.blood`. |
| commands | `op u8`, then as below |

`blend` has the channels that are written in bits 0 to 3, whether it blends in bit 4, and then a byte each: source, target
and operation for the color, and the same for alpha.

| Op | Body |
|---|---|
| 1 pass | `colors u8 × (tex u32, resolved u32, load u8, store u8, level u32, slice u32, clear f64 × 4), has_depth u8 [tex u32, load u8, store u8, clear f64], has_stencil u8 [tex u32, load u8, store u8, clear u32]` |
| 2 draw | `pipe u32, primitive u8, start u32, count u32, instances u32, base_instance u32, indexed u8, index_buf u32, index_offset u32, index_type u8, base_vertex i32, has_viewport u8 [f64 × 6], has_scissor u8 [u32 × 4], cull u8, winding u8, ds u32, front_ref u32, back_ref u32, blend_color f32 × 4`, then, each `n u8 ×`: vertex buffers `(slot u8, buf u32, offset u32)`, fragment buffers, vertex textures `(slot u8, tex u32)`, fragment textures, vertex samplers `(slot u8, sampler u32)`, fragment samplers |
| 3 dispatch | `pipe u32, mode u8 (0: grid counts groups, 1: threads), grid u32 × 3, group u32 × 3`, then, each `n u8 ×`: buffers, textures, samplers, `(slot u8, bytes u32)` of memory for a group |
| 4 copy pixels | `src_tex, src_slice, src_level, src_x, src_y, dst_tex, dst_slice, dst_level, dst_x, dst_y, w, h`, all `u32` |
| 5 copy bytes | `src_buf, src_offset, dst_buf, dst_offset, size`, all `u32` |
| 6 mipmaps | `tex u32` |
| 7 fill | `buf u32, offset u32, size u32, value u8` |

4 to 7 are reserved: a picture whose work includes any of these is not put off, so today it comes as pixels. So does one
that the app draws with OpenGL ES, and one that needs what has no place here: a depth bias, lines instead of triangles, depth
clamping, swizzled textures, constants that go by name, several layers in one pass, more than 32 MB.

### Kind 2: a shader of SwiftUI's

`mode u8` (0 `colorEffect`, 1 `distortionEffect`, 2 `layerEffect`, 3 a paint), `area f32 × 4, scale f32, max_offset f32 × 2,
lib_hash u64, is_source u8, library, function`, the arguments `(kind u8, payload)`, and an encoded `draw.List`.

`area` is the rectangle of the picture in the space of the view, in points: x, y, w, h. The picture has `w × scale` by `h × scale`
pixels, and the shader is given `area.xy + (pixel + 0.5) / scale` as the place. The list is what the shader is applied to, already in its place in
the picture; for mode 0 each thing in it goes through the shader alone, and is then laid over those before. Its images are other images of this
protocol and come before. Kinds of arguments: 0 the view's rectangle `f32 × 4`; 1 numbers `f32 × n`; 2 a color
`f32 × 4`, multiplied by alpha; 3 a list of numbers `n u32, f32 × n`; 4 of colors `n u32, f32 × 4n`; 5 an image
`hash u64, w u32, h u32`; 6 data.

## Films

`bloody film APP --acts ACTS.json --out STREAM_OR_PIPE [--fps 60]` does the acts, a JSON list of `nav.Act`, in app time, and writes
what is on the screen for somebody else to draw: `BLDYFLM1, fps u32, width f32, height f32` (in points), then parts:

| Tag u8 | Body |
|---|---|
| 1 asset | `hash u64, is_recipe u8, bytes`. An image, once, before the first frame that needs it. |
| 2 frame | `pts_ns u64, list`: an encoded `draw.List`, with the finger over it while there is one. |
| 3 repeat | `pts_ns u64`: the same as the frame before. |

## Exploring

The explorer walks through an app without anybody. For everything there is to do on a node's screen
it makes a copy, which does it and says what its own screen is like then. A copy whose screen is
built like one that was seen before is closed; any other stays as a node, named after what was done,
and the walk goes on from there. A copy that crashed or does not come to an end stays as well. What
has been tried least often anywhere comes first. Nobody ever has to find a way back: the copy that
everything began with is still where it was. Nodes it has found stand still, and cost nothing but
their memory, until somebody touches them.

`bloody explore APP --out FOLDER` does the same without a canvas and writes down what it found: for each
screen `NNN.png` and `NNN.blood`, a test that leads there; `screens.json`; and `graph.json`, with every edge,
also those to screens that were known.

Tests do not use this protocol. They talk to `bloody daemon` over a Unix socket; its frames are in
[NAVIGATION_DSL.md](NAVIGATION_DSL.md) and at the top of `sim/src/daemon.blood`.

## Hot reload

The server watches the app bundle. When it changes and has been quiet for a moment, a new copy of
the app is launched. Every node keeps, in its own memory, the list of everything that happened to
it since launch, with virtual times; forks inherit it. The new version replays each node's list, so
every node on the canvas keeps its place and its state, now running the new code. The simulator is
deterministic and skips waiting, so a replay takes milliseconds. With each finger that came down the
list says what it touched, by identifier or label: if the new version has that elsewhere, the finger goes
there. What has no name of its own, or is not on the screen any more, is touched where it was. A build that does not load, or that crashes where the old one did
not, changes nothing but `error` in the status.

With `--build COMMAND --watch FOLDER` the server also runs the command whenever a source file in
the folder changes.

## Who may connect

The server listens on 127.0.0.1. A request must name this machine in `Host` (`localhost`, an IP
address, a name without dots, or one given with `--name`), and a WebSocket must come from a page of
this same server (`Origin`), so other websites cannot reach the apps.

# Between the canvas and the simulator

One WebSocket at `/ws`, binary messages, little-endian. The first byte is the kind. A *node* is one
running copy of the app; nodes form a tree, because each was forked from another.

## Simulator to browser

| Kind | Body | Meaning |
|---|---|---|
| 1 node | `node u32, parent u32 (0xffffffff: none), state u8, fork_us u32, private_kb u32, name…` | A node appeared or changed. State: 1 running, 2 exited, 3 starting, 4 crashed. `name` is UTF-8 to the end. |
| 2 picture | `node u32, version u32, list…` | The node's screen, as an encoded `draw.List`. `version` goes up by one or more: pictures a browser is too slow for are left out. |
| 3 gone | `node u32` | The node was closed. |
| 4 outline | `node u32, json…` | The layer tree: `{id, name, label, hidden, frame: [x, y, w, h], children}`. |
| 5 log | `node u32, text…` | Text the app printed. |
| 6 image | `hash u64, file…` | Pixels for `Op.Image`, sent once per connection, before the first picture that needs it. |
| 7 status | `json…` | `{app, version, reloads, reload_ms, nodes, private_kb, building, error, exploring, screens, tries, wrong, explore_ms}`. `reload_ms` is from the last write to the app until the first new picture; `building` is true while the build command runs; `error` is "" or text for the user, such as what the compiler said. The last five are about the explorer: whether it is at work, the screens it has found, the copies it has made for that, how many of those crashed or did not come to an end, and for how long it has been at it. |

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

The server sends WebSocket pings between messages, which a browser answers by itself. From the
answers it knows how far the browser is, and it sends no new picture while the browser has more
than 64 KB left to read.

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

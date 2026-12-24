# Between the canvas and the simulator

One WebSocket at `/ws`, binary messages, little-endian. The first byte is the kind. A *node* is one
running copy of the app; nodes form a tree, because each was forked from another.

## Simulator to browser

| Kind | Body | Meaning |
|---|---|---|
| 1 node | `node u32, parent u32 (0xffffffff: none), state u8, fork_us u32, private_kb u32, name…` | A node appeared or changed. State: 1 running, 2 exited, 3 starting, 4 crashed. `name` is UTF-8 to the end. |
| 2 picture | `node u32, version u32, list…` | The node's screen, as an encoded `draw.List`. |
| 3 gone | `node u32` | The node was closed. |
| 4 outline | `node u32, json…` | The layer tree: `{id, name, label, hidden, frame: [x, y, w, h], children}`. |
| 5 log | `node u32, text…` | Text the app printed. |
| 6 image | `hash u64, file…` | Pixels for `Op.Image`, sent once per connection, before the first picture that needs it. |
| 7 status | `json…` | `{app, version, reloads, reload_ms, nodes, private_kb, error}`. |

## Browser to simulator

| Kind | Body | Meaning |
|---|---|---|
| 1 event | `node u32, kind u8, finger u8, x f32, y f32, dx f32, dy f32, code u32` | Touch, key or scroll; kinds as in `events.blood`, points from the top left. |
| 2 fork | `node u32, count u32` | Fork a node `count` times. |
| 3 close | `node u32` | End a node. Its children stay. |
| 4 watch | `node u32, on u8` | Send pictures for this node. Nodes off the screen are not watched and send nothing. |
| 5 outline | `node u32` | Ask for a layer tree. |
| 6 restart | `node u32` | Start this node again from launch. |

## Hot reload

The server watches the app bundle. When it changes and has been quiet for a moment, a new copy of
the app is launched. Every node keeps, in its own memory, the list of everything that happened to
it since launch, with virtual times; forks inherit it. The new version replays each node's list, so
every node on the canvas keeps its place and its state, now running the new code. The simulator is
deterministic and skips waiting, so a replay takes milliseconds.

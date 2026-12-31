# Blood Navigation & Temporal Logic DSL (`nav`)

> **Say where you want to be and what must hold; the phones find the way, and then try to ruin it.**

This document specifies the replacement of the legacy line-oriented `.script` text DSL (`sim/src/script.blood`, `bloody script`, `*.script`) with an embedded **Blood 0.0.22** navigation, exploration, and temporal-verification DSL powered by Blood's effect system (`service` / `layer` / `bundle` / `provide`), ~90 µs copy-on-write `fork()` snapshots, virtual time, native `pkg/ui` (`ui.ios.Surface<Msg>`) support, and a fast-compile daemon boundary.

---

## 1. Core Architectural Decisions

1. **Fast-compile daemon boundary, not `libbloody.so` in-process.**
   `sim/` is ~1,200 Blood files (~484k lines), pins guest memory to fixed virtual addresses (`world.BASE`), installs `SIGVTALRM` + crash signal handlers, and assumes single-threaded `split_beside()`. Instead:
   - `sim/` builds once (`blood build bloody.main -o build/bloody --lto thin`) and runs as `bloody daemon APP --socket PATH` (or `bloody serve` with a control socket), holding a frozen template process per app build (~91 µs forks).
   - User tests live in small Blood packages depending only on `nav` + `nav_sim` (or `nav_ui`), compiling as `--dev` executables in ~150 ms without ever touching `sim/`.
   - App crashes never crash the test runner, and one test can hold **multiple live phones** simultaneously.

2. **Phones as first-class handles + single-`act` Blood effect stack.**
   - `Phone` is an ordinary Blood `service` (never an `extern service`, so wrapping layers work with `..` forwarding).
   - All state-changing actions pass through one `act(a: Act)` operation (modeled on `anomalyco/opencode-drive`), keeping queries separate and making wrapping layers (`Phone.Traced`, `Phone.Monitor`, `Phone.Adverse`, `Phone.Linted`, `Phone.Recorded`) one-method overrides.
   - `Phone.fork()` / `Phone.switch_to(h)` expose phones as explicit handles so tests can compare two live worlds side-by-side (adverse twins, `Tap` vs `Activate`, locales, Tier A vs Tier B differential checks, Glamorous Toolkit composable examples).

3. **Three separate hook channels (never overload VoiceOver actions for debug backdoors).**
   - **Observe (Unified Semantic Tree):** merges SwiftUI layers (carrying `accessibilityValue`, `accessibilityTraits`, `accessibilityHint`, `accessibilityCustomActions`—not just label/ident), UIKit views, `UIView.accessibilityElements` (`UIAccessibilityElement` frames converted to screen space), WebView DOM, and Blood `pkg/ui` `UiA11yNode`s.
   - **Act (`Tap` vs `Activate`):** `Tap` delivers a real hit-tested touch; `Activate` invokes `accessibilityActivate`. Comparing both catches hit-testing and occlusion bugs automatically.
   - **Deep App Hooks (`dlsym("bloody_probe_v1")`):** one C symbol answered by `bloody` (`sim/src/libsystem.blood`) and `NULL` on real iPhones. Reachable from Swift, ObjC, Rust, React Native, Flutter, and Blood `pkg/ui` for `.probeRoute(...)`, `Probe.fact(...)` (evaluated inside a throwaway ~90 µs **probe fork** so inspection is side-effect free), `Probe.metric(...)`, `Probe.sometimes(...)`, and `#if DEBUG` `Probe.seed(...)`.

4. **Native Blood `pkg/ui` (`ui.ios.Surface<Msg>`) support in two tiers.**
   - **Tier A (`nav_ui` — pure in-process Blood):** drives `ui.Scene` / `ui.ios.Surface<Msg>` directly via `ui.Window.headless`, `ui.FakeShell`, `ui.OutlineText`, and `ui.ios.route`, projecting `ui.engine.Sem` / `ui.ios.visible` into `nav.SemTree` and feeding `pkg/ui/inspect/audit.blood` layout warnings directly into `nav` metrics (`layout.overlap_px`, `layout.clip_violations`, `layout.text_overflow`). Zero Mach-O, zero Xcode, instant `blood test`.
   - **Tier B (compiled Blood `pkg/ui` `.app` in `bloody-ios`):** walks `BloodSurface.accessibilityElements` (universal path that also unlocks Flutter & custom Metal views) and supports optional `blood_ui_*` simulator fast-path hooks. Running identical `nav` flows across Tier A and Tier B gives a differential oracle.

5. **Four-layer Temporal Logic DSL (`nav.tl`) built for agents & search.**
   - Formulas are pure, Arena-indexed Blood data ASTs (zero stored closures, serializable over the daemon socket, fork-safe):
     1. **ptMTL + LTL3 (Past + Future Metric LTL over finite traces):** `always`, `eventually`, `within`, `next`, `until`, `weak_until`, `release`, `leads_to`, `leads_to_within`, `once`, `once_within`, `historically`, `since`, `prev`. Evaluates online via O(1) past-time registers + Brzozowski formula progression with 3-valued verdicts (`.True`, `.False`, `.Pending`).
     2. **Branching-Time CTL over the recorded fork graph:** `ag`, `af`, `eg`, `ef`, `au`, `eu`, `always_can` (`AG EF`). Runs in O(|V|+|E|) fixed-point labeling over `AppGraph` (with cross-edges recorded!), honestly reporting `.Pending` when untried edges remain vs `.False` on confirmed trap SCCs.
     3. **STL Quantitative Robustness ($\rho \in \mathbb{R}$):** numeric `MetricCmp` atoms produce signed margins combined with `min`/`max`/`-ρ` semantics; Go-Explore prioritizes cells with lowest robustness $-\rho$ to climb toward tight-margin violations before crashes happen.
     4. **HyperLTL over Forked Twin Pairs:** `forall_twins` (Adverse Twins: `.LeaveAndReturn`, `.TextSizeAndBack`, `.NetworkBlip`, `.ActEarly(ms)`, `.DoubleTap`) and `forall_actions(.TapVsActivate)`.

6. **Angelic tests with holes + Go-Explore declared-cell archive + Graph Explorer.**
   - **Angelic holes:** `reach` / `somehow` let fork search fill missing navigation paths, caching resolved steps in a lockfile (CI replays with zero search; broken paths diff for approval and never silently self-heal).
   - **Go-Explore archive:** declared cell keys (`RouteKey`), `prefer` watermarks, `sometimes` signposts, text input dictionary (empty, long, emoji, RTL, negative, realistic values), L# / APE apartness cell splitting, STADS Good-Turing novelty estimate (`seen_once / tries`), and build-to-build route graph diffs (`diff_graphs`, Mermaid export).

7. **Complete removal of the legacy text `.script` DSL.**
   - Delete `sim/src/script.blood`, `sim/src/script_tests.blood`, `bloody script`, and all `*.script` files across `fixtures/`.
   - Extract pure gesture/screenshot helpers (`moves`, `along`, `shoot`, `point`) into `sim/src/gesture.blood`.
   - Migrate `serve_explore.blood` to emit `.blood` DSL tests and record cross-edges.
   - Migrate `farm.blood`, `fixtures/swift/check.sh`, `fixtures/swiftui/compare.py`, `fixtures/swift/leaks.py`, `README.md`, and `docs/ARCHITECTURE.md`.

---

## 2. Workspace & Package Layout

```
workspace.blood: ["sim", "draw", "viewer", "viewer/page", "nav", "nav_sim", "nav_ui", "examples"]
```

| Package | Caps / Deps | Role |
|---|---|---|
| `nav/` | `caps: []` (pure Blood, zero FFI) | Core types (`SemNode`, `SemTree`, `Locator`, `Act`, `NavError`, `Verdict`), effect services (`Phone`, `Choice`, `RouteKey`, `InputOracle`, `Invariant`), wrapping layers, DSL combinators (`branch`, `unmoved_by`, `reach`, `somehow`, `Lockfile`, Blood codegen), `nav.tl` 4-layer temporal logic AST + Brzozowski/ptMTL/STL/CTL/Hyper evaluators, `AppGraph` + Go-Explore + L# apartness + STADS + Mermaid + graph diff. |
| `nav_sim/` | `deps: [nav]` + Unix socket FFI | Thin client for `bloody daemon` over Unix domain socket (`nav_sim.Daemon`), multi-phone handle multiplexing, explorer driver, probe-fork query support, optional `BLOODY_CANVAS` attachment. |
| `nav_ui/` | `deps: [nav, ui]` | Native Tier A Blood `pkg/ui` backend (`ui.ios.Surface<Msg>` + `ui.Window.headless` + `ui.FakeShell` + `ui.OutlineText`), projecting `ui.engine.Sem` to `nav.SemTree` and `ui.audit_frame_panes` to `nav` layout metrics. |
| `examples/` | `deps: [nav, nav_sim, nav_ui, ui]` | Runnable end-to-end test projects: `Tasks.app`, `Settings.app`, `Weather.app`, `Tiles.app`, `Shapes.app`, plus a native Blood `pkg/ui` `BloodTasksApp` tested via Tier A with shared navigation & temporal logic specs. |
| `sim/` | Prebuilt runtime (`build/bloody`) | Engine fixes (`sched.blood`, `session.blood` v2, `swiftui_modifiers.blood`, `semtree.blood`, `probe.blood`, `daemon.blood`, `gesture.blood`), upgraded graph `explore.blood`/`serve_explore.blood`, legacy `script.blood` removed. |

---

## 3. Daemon Control Wire Protocol (`bloody daemon APP --socket PATH`)

`--arg WORD` and `--env NAME=VALUE`, each as often as needed, give the app launch arguments and an environment;
`nav_sim.Daemon.With(APP, ARGS, ENV)` starts a daemon like that. They show in the list of processes: what is secret
belongs in `BLOODY_ENV`, which a daemon takes over from whoever starts it, like `BLOODY_ARGS` and `BLOODY_HOST_LOOPBACK`.

Length-prefixed frames over a local Unix domain socket (`u32 LE` payload length + `u8` kind + payload; JSON or compact little-endian binary):

| Kind | Direction | Name | Payload / Semantics |
|---|---|---|---|
| `1` | Client → Daemon | `LAUNCH` | *(empty)* → forks frozen template, returns `OK(node_id u32)`. With launch arguments, a JSON list such as `["-KEY","value"]` (whatever follows the binary's path in `argv`), forks the app from before its launch and launches it with those instead of `BLOODY_ARGS`, without loading it again; that launch is kept frozen, so the next `LAUNCH` with the same list only forks it. A body that does not begin with `[` is as an empty one. |
| `2` | Client → Daemon | `FORK` | `node_id u32` → forks `node_id` (~91 µs CoW), returns `OK(child_id u32)`. |
| `3` | Client → Daemon | `CLOSE` | `node_id u32` → closes process, returns `OK`. |
| `4` | Client → Daemon | `ACT` | `node_id u32, act_json…` → executes structured `Act` (resolving semantic `Locator` inside the node, advancing virtual time, logging to Session Log v2), returns `OK(now_ns u64, settled u8)` or `ERR(code u8, msg…)`. |
| `5` | Client → Daemon | `TREE` | `node_id u32, probe_fork u8` → extracts unified `SemTree` JSON (in a throwaway ~90 µs probe fork when `probe_fork == 1` so getter side effects are discarded), including `route`, `facts`, and `metrics`. `2`, for UI tests, tells also of what is off the screen or cut off by a list, with the trait `unseen`, and of what lies behind something, with the trait `covered`; it leaves out what the app says of itself, and has the keyboard's place in `metrics`. |
| `6` | Client → Daemon | `METRICS` | `node_id u32, log_mark u64` → returns `private_kb`, `now_ns`, `new_log_mark`, `log_text`, `heap_bytes`, `route`, `facts`, `metrics`. |
| `7` | Client → Daemon | `SHOT` | `node_id u32, path…` → renders PNG (+ `.frames` if no `.png` suffix) in a child fork. |
| `8` | Client → Daemon | `RELAUNCH` | `node_id u32, args_json…` → saves persisted state (`end_life`: all files incl. `tmp/`, defaults, keychain), starts fresh launch with `begin_life`, returns `OK(new_node_id u32)`. `args_json` is a list as for `LAUNCH`; without it the app has the arguments again that it had. `Act.RelaunchWith` does the same and keeps the node. |
| `9` | Client → Daemon | `PROBE_SEED` | `node_id u32, name_len u32, name…, arg…` → invokes registered `bloody_probe_v1` seed callback inside `node_id`. |
| `10` | Client → Daemon | `EXPLORE_ACTS` | `node_id u32` → returns candidate semantic `Act`s discovered by `semtree` + `ui.pressed` + `accessibilityElements` + keyboard state. |
| `11` | Client → Daemon | `QUIT` | Cleanly shuts down daemon and all child phone processes. |
| `12` | Client → Daemon | `SAVE_SNAPSHOT` | `node_id u32, name…` → keeps a frozen copy of `node_id` under `name` until the daemon ends or the name is used again, returns `OK`. The phone goes on; the copy is nobody's phone and cannot be touched or closed. |
| `13` | Client → Daemon | `LAUNCH_SNAPSHOT` | `name…` → forks that copy, returns `OK(node_id u32)`. Any client may ask, any number of times. `ERR(6)` names the snapshots there are if there is none of that name. |
| `14` | Client → Daemon | `SCREENSHOT` | `node_id u32` → the screen as a PNG file, `OK(png…)`, 3 pixels to a point, drawn in a throwaway fork. With `x f64, y f64, w f64, h f64` behind it, only that part, in points and as far as it is on the screen; `ERR(7)` if nothing of it is. |
| `15` | Client → Daemon | `SET_PASTEBOARD` | `node_id u32, type_len u32, type…, data…` → puts `data` on `UIPasteboard.general` in place of what is there (`public.utf8-plain-text`, `public.png`, …), posts the notification and lets the app come to rest, returns `OK`. An empty type empties it. |
| `16` | Client → Daemon | `GET_PASTEBOARD` | `node_id u32, type…` → `OK(data…)` of the first thing of that type or a kind of it; a `UIImage` is encoded for `public.png`. `ERR(1)` if there is none. Without a type: a JSON list of the types there are. |
| `17` | Client → Daemon | `TOUCHES` | `node_id u32`, a JSON list of fingers, each `{"places":[{"ms":0,"x":10,"y":20},…],"up":600}` → makes the gesture and lets the app come to rest, returns `OK` as `ACT` does. For what no `Act` is: a press that turns into a drag, a second finger that comes in between. |
| `18` | Client → Daemon | `PACE` | `node_id u32`, up to four numbers as text, as `BLOODY_PACE` has them (`250 100 1000`), or nothing for the usual → how long this phone and its copies get after each act from now on, returns `OK`. |
| `19` | Client → Daemon | `WATCH` | `node_id u32, which u64, folder…` → puts a picture `WHICH-MS.png` into the folder every 50 ms of the app's time from now on, also while a gesture lasts; without a folder no more. Returns `OK(ms u64)`, for how long it does so already. |
| `20` | Client → Daemon | `END_LIFE` | `node_id u32`, launch arguments as in `RELAUNCH` → the app goes to the background and `OK(life…)` is what it has saved. The phone is of no more use after that. |
| `21` | Client → Daemon | `BEGIN_LIFE` | `life…` → `OK(node_id u32)` of a phone that goes on from there, also in another daemon, whose environment the app then has. |
| `22` | Client → Daemon | `GET_FILE` | `node_id u32, path…` → `OK(data…)` of a file the app has written or came with, or `ERR(1)`. |
| `23` | Client → Daemon | `PUT_FILE` | `node_id u32, path_len u32, path…, size u64, data…` → puts a file of `size` bytes on the phone, `OK`. Of a file that ends in zeros those may be left out. |
| `24` | Client → Daemon | `SET_DATE` | `node_id u32, ns u64` → the app's date is from now on that many nanoseconds since 1970, as long as it follows this machine's and that is not far off, `OK`. |
| `25` | Client → Daemon | `LAUNCH_ALONE` | launch arguments as in `LAUNCH` → `OK(node_id u32)` of a phone that is nobody's copy: the connections the app has made while it was launched are still there. Takes as long as a launch does. |
| `128` | Daemon → Client | `OK` | `body…` |
| `129` | Daemon → Client | `ERR` | `code u8` (`1=NotFound, 2=Ambiguous, 3=NotSettled, 4=Crashed, 5=Exited, 6=Protocol, 7=HookFailed`) + UTF-8 message. |

The daemon never waits for a phone: it passes requests on and goes on with other connections (`epoll`, `kqueue`), and
every phone is a process, so those of different clients compute at the same time. Requests about one phone, and those of
one connection, are answered in turn.

### Many tests from one snapshot

Bring the app somewhere once, then have any number of test processes begin there:

```rust
test "pin" {
    provide { std.sys.Host, nav_sim.Live, nav_sim.Pins.Daemon(APP), nav_sim.Pinned } {
        pair()?
        nav_sim.save_snapshot("paired")?
        speak_german()?
        nav_sim.save_snapshot("german")?
    }
}
```

With `BLOODY_DAEMON=SOCKET BLOODY_SNAPSHOT=paired`, `nav_sim.Daemon(APP)` is a copy of that phone instead of a new launch,
without a change to the test. `nav_sim.Daemon.Snapshot(APP, "german")` says so itself; `Daemon.WithArgs` always launches.
Set `BLOOD_NO_VERDICT_CACHE=1`, as `blood test` does not know what is in a daemon. `fixtures/pinned.py` starts the daemon,
pins and runs the tests. A copy has none of the connections to servers of this machine (`BLOODY_HOST_LOOPBACK=1`): the app
has to make new ones, as after any fork.

### Pictures and the pasteboard

What `nav.Phone` has no word for is asked of `nav_sim.Pins` (or of a `nav_sim.Client`, which has the same functions):

```rust
provide { std.sys.Host, nav_sim.Live, nav_sim.Pins.Daemon(APP), nav_sim.Pinned } {
    let png = nav_sim.screenshot(.None)?                               // all of the screen, as a PNG file
    let add = nav_sim.read_picture(nav_sim.screenshot(.Some(nav.tree()?.find(nav.button("Add"))?.frame))?)?
    assert add.at(2.0, 2.0) is .Some(c) && c.is_near(WHITE, 4)         // points; `pixel` counts pixels
    nav_sim.set_pasteboard(nav_sim.TEXT, "a word")?
    assert nav_sim.pasteboard(nav_sim.PNG)? is .None
}
```

`nav_sim.Pins.With(APP, ARGS, ENV)` is the same for an app that is told something.

`nav.paste_text` puts a text into the focused field as one change, where `nav.type_text` presses a key for each character.

---

## 4. Probe Symbol ABI (`bloody_probe_v1`)

`dlsym(RTLD_DEFAULT, "bloody_probe_v1")` returns a pointer to a static table of function pointers inside `bloody` (and `NULL` on real iOS devices / Xcode Simulator):

```c
typedef struct BloodyProbeV1 {
    uint32_t version;                                           // 1
    void (*set_route)(const char *route, const char *params);   // current route identity
    void (*set_fact)(const char *key, const char *value);       // key/value fact
    void (*set_metric)(const char *key, double value);          // numeric STL metric
    void (*mark_sometimes)(const char *name, int32_t hit);      // Antithesis signpost
    void (*register_seed)(const char *name, void (*fn)(const char *arg)); // #if DEBUG seed hook
} BloodyProbeV1;
```

All probe state lives in guest memory (`world.blood` slot), so forks inherit routes, facts, metrics, and registered seeds with zero cross-contamination.

---

## 5. Session Log v2 (`sim/src/session.blood`)

Each recorded session entry preserves:
- Virtual timestamp (`at_ns`),
- Low-level event (`TOUCH_DOWN/MOVE/UP`, `KEY`, `SCROLL`) **plus** optional semantic intent metadata (locator kind/text) and environment events (`ENV_NETWORK`, `ENV_LOCATION`, `ENV_PERMISSION`, `ENV_TEXTSIZE`, `ENV_OPEN_URL`, `ENV_FOREGROUND`, `ENV_DARK`).
- On hot reload, `session.plan()` builds the shared prefix tree and replays both semantic intents and environment changes so layout shifts do not break replay.

---

## 6. Verification Plan

1. **Pure unit tests (`blood test`):**
   - `nav`: ptMTL past+future progression, LTL3 3-valued verdicts, STL quantitative robustness, CTL `AG EF` / `AF` / `EU` softlock detection, HyperLTL twins, lockfile diffing, Go-Explore cell archive, L# apartness splitting, STADS estimate, Mermaid & graph diff, Blood DSL codegen.
   - `sim`: existing unit tests + new tests for `semtree`, `session` v2, `probe`, `explore` cross-edge graph, `gesture`.
   - `nav_ui`: native Tier A tests against a real Blood `pkg/ui` `ui.ios.Surface<Msg>` app (`BloodTasksApp`) exercising navigation, temporal logic specs, and `audit.blood` layout robustness.
2. **Live end-to-end tests against real compiled `.app` fixtures:**
   - Build `build/bloody` and run `examples/` (`Tasks.app`, `Settings.app`, `Weather.app`, `Tiles.app`, `Shapes.app`) over `bloody daemon`, verifying navigation flows, ptMTL/CTL/STL/HyperLTL laws, Adverse Twins, Angelic `reach` + lockfile, and Go-Explore graph output.
   - Verify `bloody explore` emits `.blood` files (no `.script` files) and records cross-edges.
   - Verify zero remaining `sim/src/script.blood`, `bloody script`, or `*.script` files in the repository, and verify `fixtures/serve_test.py` passes.

# SwiftUI: how it works and how to add to it

SwiftUI apps are compiled against Apple's library: they contain mangled names, read our type
descriptors and witness tables, and pass values the way Apple's compiler does. So every type and
function here is declared with the name and layout the app expects, and what happens behind it is
ours. Read the first two sections once; then take the example that is closest to what you add.

1. [From a view to a picture](#1-from-a-view-to-a-picture)
2. [Parts: where things go](#2-parts-where-things-go)
3. [Declaring types](#3-declaring-types)
4. [Example: a view (`Divider`)](#4-example-a-view-divider)
5. [Example: a modifier (`opacity`), and rows that make modifiers](#5-example-a-modifier-opacity-and-rows-that-make-modifiers)
6. [Example: an environment value (`dismiss`, `disabled`)](#6-example-an-environment-value-dismiss-disabled)
7. [Example: a control (`Toggle`)](#7-example-a-control-toggle)
8. [Example: a container (`VStack`, `LazyVStack`, a picker)](#8-example-a-container-vstack-lazyvstack-a-picker)
9. [Example: something over everything (`fullScreenCover`)](#9-example-something-over-everything-fullscreencover)
10. [Example: something that moves (`animation(_:value:)`)](#10-example-something-that-moves-animation_value)
11. [Fingers, keys, wheels, scrolling](#11-fingers-keys-wheels-scrolling)
12. [Views that tell the views around them](#12-views-that-tell-the-views-around-them)
13. [State, bindings, objects](#13-state-bindings-objects)
14. [When what runs](#14-when-what-runs)
15. [Finding names, testing, comparing with Apple](#15-finding-names-testing-comparing-with-apple)
16. [What is not there](#16-what-is-not-there)

## 1. From a view to a picture

There are three trees, each kept from one update to the next:

| Tree | File | One for | Remembers |
|---|---|---|---|
| **nodes** `n` | `swiftui_nodes` | every view value and every modifier | the value, state, environment, what it read |
| **items** `i` | `swiftui_items` | everything that is laid out | sizes it answered, its place, its layers |
| **layers** `l` | `layer` | everything that is drawn | position, color, drawing, running animations |

An update (`swiftui_app`) goes through them in this order, and each step only visits what is marked:

1. **evaluate**: a node asks its view what it consists of. For a view of the app that is its
   `body`; for one of ours a hook in its part. A child with the same type and key as last time is
   the same view and keeps its state; it is only evaluated again if its value changed, or
   something it read (a state, an object, an environment value).
2. **gather**: a node *stands for* a list of items. A `Group`, an `if`, a `ForEach` are no items
   themselves; a modifier on three views is three items.
3. **layout**: a parent proposes a size, the child answers, the parent places it.
4. **draw**: items write what changed into their layers.
5. **life**: `onAppear`, `onChange`, `onPreferenceChange`, `task` … run. If they change something,
   it all starts again; when nothing changes any more, views that are gone get their `onDisappear`.

All of it lives in guest memory, because an app is forked thousands of times. **Never keep anything
about an app in a Blood value between two calls**: use the words of `MEMORY` a node (five) and an item (four)
each have, `heap.alloc` for more, and your part's `ROOT` for what exists once.

A node's **shape** says what it is to the layout. `evaluate` returns it:

| Shape | The node is |
|---|---|
| `GROUP` | nothing itself: all views in its content, one after the other |
| `LEAF` | one item with nothing inside |
| `CONTAINER` | one item, with all views of its content inside |
| `EACH` | an item around each view of its content: every modifier |
| `ROWS` | one item that makes the views of its content when it wants them |

## 2. Parts: where things go

SwiftUI is split into parts, one file each: `swiftui_controls`, `swiftui_lists`, `swiftui_fields`,
`swiftui_navigation`, `swiftui_presentation`, `swiftui_tabs`, `swiftui_gestures` … A part has a
library number (`api.CONTROLS`), and everything about it follows from that:

- **kinds** of its views: `KIND = library * 64`, then `KIND + 1` … A kind is the number a type gets
  when it is declared, and by which the core finds the part that knows the type.
- **functions**: rows of `TABLE`, `VALUES` and `MAKERS`.
- **environment keys**: `library * 256 + row of VALUES`; from `+ 128` on, keys the app cannot name.
- **words in the world**: `ROOT`, 32 of them.

A part file has the same skeleton everywhere; `swiftui_lists.blood` is an empty one:

```
enum Fn { … }                        what the rows of TABLE do
PROTOCOLS, TYPES, CONFORMANCES       declarations, see 3
TABLE: [(str, Fn, u64)]              functions the app calls: name, what it does, a number
VALUES                               environment values, see 6
MAKERS                               functions that only make a view or a modifier, see 5
create()                             runs once before the app is loaded
call(i, f)                           runs row i of TABLE; f has the registers
evaluate, size, arrange, draw, …     the hooks
```

**Hooks** are how the core asks about a kind. All are listed and explained in `swiftui_usual.blood`,
which also has the usual answer of each; a part answers for its own kinds and passes on the rest:

```
pub fn size(i: u64, kind: u64, pw: f64, ph: f64) -> geo.Size needs { guest.App } {
    match kind {
        STAR => swiftui.layout.all_of(pw, ph)
        _ => swiftui.usual.size(i, kind, pw, ph)
    }
}
```

| About a view (node `n`) | About what is laid out (item `i`) | About fingers and keys |
|---|---|---|
| `evaluate` what it consists of | `size` how large for this proposal | `covers` can it be touched here |
| `end` free what `MEMORY` leads to | `arrange` where the views inside go | `touch` |
| `effect` something to do after the update | `draw`, `drawn` write layers | `scroll` a wheel |
| `leave` it goes off the screen | `guide` alignment lines | `key` |
| `settled` everything has its place | `spacing` distance to neighbors | |
| `bind`, `compares` property wrappers | `end_item` | |
| `initial` value of an environment value | | |

A large control gets a file of its own that the part's hooks call: `swiftui_toggles` for `Toggle`.

Handlers get their arguments from a `frame.Frame`: `f.x(i)`, `f.d(i)`; `f.x20()` is Swift's `self`,
`f.x(8)` where a large result goes; `f.ret`, `f.ret_d`, `f.ret_bool`, `f.set(i, v)` answer. What
goes in registers and what by address is decided by the type: see `resilient` in the next section,
and `fixtures/swift/CoreArgs.apple`, which lists it for some hundred types of Apple's.

## 3. Declaring types

```
(DIVIDER, swift.types.Type { name: "7SwiftUI7DividerV", resilient: true })
(TOGGLE, swift.types.Type { name: "7SwiftUI6ToggleV", of: "1 x:7SwiftUI4ViewP", has: "label:x isOn:7SwiftUI7BindingVySbG", resilient: true })
```

- `name`: mangled, without `$s`: module, then length and name, then `V` struct, `O` enum, `C` class.
- `of`: how many type parameters, then what they must conform to. `x` is the first, `q_` the
  second, `q0_` the third.
- `has`: the fields in their order, `name:TYPE`; for an enum the cases, those with a payload first.
  They need not be Apple's own fields as long as the app cannot see them.
- `resilient`: leave it out only for types Apple marks `@frozen` (`Text`, `Color`, `Binding`,
  modifiers whose name starts with `_`): those the app takes apart itself and passes in registers,
  so **their fields must be exactly Apple's**. All others go by address, whatever is in them.

Common types: `Sb` Bool, `Si` Int, `Sd` Double, `SS` String, `SaySSG` [String], `T…Sg` optional,
`12CoreGraphics7CGFloatV`, `yyc` () -> (), `yycSg` its optional, `xyc` () -> T, `ySbc` (Bool) -> ().

A type conforms to a protocol by a line in `create`:

```
swiftui.parts.conform(VIEWS, "7SwiftUI4ViewP", "Body=s5NeverO")
swiftui.parts.options("7SwiftUI4EdgeO3SetV", "s4Int8V")      an OptionSet with all its methods
```

or, if it only does under a condition, a row in `CONFORMANCES` with the middle of the symbol's name
as the app spells it. `==`, `hash(into:)`, `allCases`, `Equatable`, `Hashable`, `CaseIterable` and
the numbers of enum cases of our plain types come from their declaration: write nothing for them.

`Protocol` rows say what conforming types must have; `ToggleStyle` in `swiftui_controls` is typical.

## 4. Example: a view (`Divider`)

In `swiftui_stacks`. The type and its kind:

```
const DIVIDER: u64 = 5516
(DIVIDER, swift.types.Type { name: "7SwiftUI7DividerV", resilient: true })
```

`Divider()` takes nothing and has no fields, so the function behind it is a row in `TABLE` that does
nothing. It is a `View` because its name is in the list `VIEWS`, which `create` declares.

```
("7DividerVACycfC", .Nothing, 0)
```

It consists of nothing else, so `evaluate` answers `LEAF`. How large it is depends on the stack
around it; it takes all of what it is offered in one direction:

```
DIVIDER => if swiftui.items.axis(i) == swiftui.items.HORIZONTAL { geo.size(HAIRLINE, swiftui.layout.or(ph, swiftui.layout.IDEAL)) }
           else { geo.size(swiftui.layout.or(pw, swiftui.layout.IDEAL), HAIRLINE) }
```

A proposal may be `NONE` (SwiftUI's `nil`: what would be ideal?) or infinite. `or`, `less`, `all_of`
and `maybe` in `swiftui.layout` deal with that. Then it draws itself where the fields `X Y W H` of the
item say, and answers `into`: nothing is inside that needs another layer.

```
DIVIDER => {
    swiftui.screen.fill(i, "Divider", swiftui.styles.separator(swiftui.items.env(i)), 0.0, geo.rect(X, Y, W, H of i), mut into)
    into
}
```

`swiftui.screen` is the only way to layers. The first call of `layer_at`, `own` or `fill` in a pass
gives the item its first layer, the second its second, and so on; layers from last time are used
again and those left over are removed. Drawings (`draw.Op`) go in with `draw_once(l, key, ops)`,
where `key` is a text that is different for every drawing.

What a view needs from outside: `swiftui.items.env(i)` in the environment (`swiftui.colors.is_dark`,
`swiftui.styles.tint_word`, `swiftui.texts.font`), `swiftui.items.field(i, "name")` in its value.

## 5. Example: a modifier (`opacity`), and rows that make modifiers

A modifier is a struct that conforms to `ViewModifier` with `Body = Never`. `.opacity(0.5)` makes a
`ModifiedContent<Content, _OpacityEffect>`. In `swiftui_modifiers`:

```
const OPACITY: u64 = 5257
(OPACITY, swift.types.Type { name: "7SwiftUI14_OpacityEffectV", has: "opacity:Sd" })
```

and its name in the list `PLAIN_MODIFIERS`, which `create` declares as `ViewModifier`s. In a release
build that is already all the app needs: the compiler builds the struct into the app. In a debug
build `opacity` is a function, and for other modifiers it is one in every build. Such a function is
one row in `MAKERS`, and from the row come both the function and the descriptor through which the
app learns what its `some View` is (`…QOMQ`):

```
swiftui.opaque.Maker { name: "4ViewPAAE7opacityyQrSdF", makes: "7SwiftUI14_OpacityEffectV" }
```

The usual `evaluate` of a modifier adds its content and answers `EACH`, the usual `size` and
`arrange` leave everything as it is. So only `draw` remains: a layer as large as the item, with
one number that moves by itself if the update belongs to an animation, and the content goes in it:

```
OPACITY => {
    let l = swiftui.screen.own(i, "Opacity", mut into)
    swiftui.screen.set(l.parent, layer.OPACITY, std.num.min(std.num.max(k.rf64(at), 0.0), 1.0))
    l
}
```

### What a maker row can say

`makes` is the modifier's type, written with the function's own type parameters: `x` is the view,
`q_` and `q0_` the function's. `of` has these parameters and what they conform to; the default is the
one of a method of `View` without parameters of its own. `takes` says, argument by argument, which
field it fills; without it the arguments are the fields in their order.

| in `takes` | means |
|---|---|
| `name` | the argument is the value of field `name` |
| `name?` | the same, but the field is an optional of it |
| `content()` | the argument is a `@ViewBuilder` closure that runs now; the field gets the view |
| `label:7SwiftUI18LocalizedStringKeyV` | the argument is a key, the field a `Text` |
| `label:q_` | the argument is a string of type `q_` (`StringProtocol`), the field a `Text` |
| `icon:symbol`, `icon:picture` | the name of a symbol or a picture; the field is an `Image` |
| `edge:vertical`, `edge:horizontal` | a `VerticalEdge` or `HorizontalEdge`; the field is an `Edge` |
| `-:TYPE` | an argument nobody needs: `-:q_m` is a metatype |
| `field=2` | no argument: the field is 2 |
| `keyPath=21248` | no argument: the field is the key path of the environment value with this key |
| `keyPath>q_`, `keyPath>q_Sg` | the argument is a key path, and `q_` (or an optional `q_`) the type it leads to; Swift does not pass that type then |

`does` is `.Modify` (default), `.Create` for an `init` of a whole view, `.Contain` for a function
whose result has the view in its first field, and `.Nothing` when the work is done by a row of
`TABLE` with the same name and only the descriptor is wanted. Some rows as patterns:

```
.navigationTitle("Inbox")            name: "4ViewPAAE15navigationTitleyQrAA18LocalizedStringKeyVF", makes: "…TitleModifierV", takes: "title:7SwiftUI18LocalizedStringKeyV"
.navigationTitle(someString)         name: "4ViewPAAE15navigationTitleyQrqd__SyRd__lF", …, takes: "title:q_", of: "2 x:7SwiftUI4ViewP"
.toggleStyle(s)                      makes: "7SwiftUI18EnvironmentSettingVyq_G", takes: "value key=22913", of: "2 x:7SwiftUI4ViewP q_:7SwiftUI11ToggleStyleP"
Toggle(isOn:label:)                  makes: "7SwiftUI6ToggleVyxG", takes: "isOn label()", does: .Create
Toggle("…", isOn:)                   makes: "7SwiftUI6ToggleVyAA4TextVG", takes: "label:7SwiftUI18LocalizedStringKeyV isOn", of: "0", does: .Create
```

`EnvironmentSetting` puts a value under a key of ours that the app cannot name. `vamp tables`
works out all rows and stops at one that names a type or field that does not exist.

What a row cannot say is written by hand in `call`: fill a block with the modifier's fields and give
it to `swiftui.opaque.wrap(f, view type, modifier type, block)`; put a `.Nothing` row in `MAKERS`
if the function returns `some View`. `opacity`'s neighbor `.Ratio` is a short one.

**When the exact type matters.** If an app imports a function that returns `some View` but not the
`…QOMQ` of the same name, its compiler looked into the function and knows the type behind it. Then
`makes` must be Apple's own type with Apple's fields: `font` makes an
`_EnvironmentKeyWritingModifier<Font?>`, `disabled` an `_EnvironmentKeyTransformModifier<Bool>`. If the
app imports the `…QOMQ`, it asks us, and the modifier can be any type of ours.

## 6. Example: an environment value (`dismiss`, `disabled`)

A row in the part's `VALUES` gives the app a getter, a setter and a key path:

```
swiftui.environment.Value { name: "9isEnabledSbv", type_: "Sb", starts: .Word(1) }
swiftui.environment.Value { name: "7dismissAA13DismissActionVv", type_: "7SwiftUI13DismissActionV" }
```

`name` is the getter's name after `17EnvironmentValuesV`, without its last letter; `starts` what it
is if nobody has set it (`.Zero`, `.Word`, `.Number`, `.Case`, or `.Made`: the hook `initial`
writes it). Its key is `library * 256 + row`, so new rows go to the end:

```
pub const IS_ENABLED: u64 = api.VALUES * 256
```

Reading: `swiftui.environment.byte / word / number / maybe / find(env, KEY)`, where `env` is
`swiftui.items.env(i)`, or `c.env` during `evaluate`. An app's view that reads a value is evaluated
again when that value changes, and no other view.

Setting for the views inside: a new environment for the children that are added from then on. An
environment is a counted object that never changes; `keep_env` holds on to it for the node.

```
c.env = swiftui.nodes.keep_env(n, swiftui.environment.with_word(c.env, IS_PRESENTED, 1))
c.env = swiftui.nodes.keep_env(n, swiftui.environment.with(c.env, DISMISS, type, address of the value))
swiftui.nodes.add_field(mut c, CONTENT, "content")
```

A modifier that sets one is a maker row: `takes: "keyPath=KEY value"` with
`_EnvironmentKeyWritingModifier` for a value the app knows, `"value key=KEY"` with `EnvironmentSetting`
for a secret one. `.disabled(true)` must not undo what a view further out said, so it transforms:
`.Disable` in `swiftui_values`.

A value the app calls, such as `dismiss()`, is a struct with what it needs in it, and its
`callAsFunction` is a row in `TABLE`:

```
(0, swift.types.Type { name: "7SwiftUI13DismissActionV", has: "isPresented:7SwiftUI7BindingVySbGSg", resilient: true })
("13DismissActionV14callAsFunctionyyF", .Dismiss, 0)
.Dismiss => { if swiftui.state.bound(f.x20()) != 0 { swiftui.state.turn(f.x20(), false) } }
```

## 7. Example: a control (`Toggle`)

`swiftui_toggles.blood` is a whole control in 110 lines: a label, a binding, styles, touches, and a
knob that slides. Its declarations are in `swiftui_controls`: the type, two styles, the style
protocol and its configuration, maker rows for the three `init`s, `toggleStyle` and `labelsHidden`.

**Evaluate** reads the binding on behalf of its own node (`follow`; for other types `read_for`): the
app's view that wrote `$flag` does not depend on the flag, the control does.

```
pub fn evaluate(n: u64, mut c: swiftui.nodes.Kids) -> u64 needs { guest.App } {
    let binding = swiftui.nodes.field(n, "isOn").0
    let on = swiftui.state.follow(n, binding)
    let style = swiftui.styled.of(c.env, swiftui.controls.TOGGLE_STYLE_KEY)
    if style.is_custom() {
        swiftui.styled.add_control(mut c, style, "7SwiftUI11ToggleStyleP", "7SwiftUI24ToggleStyleConfigurationV", [("isOn", binding)])
        return swiftui.nodes.GROUP
    }
    let i = swiftui.items.own(n)
    if swiftui.nodes.has(n, ON) != on { swiftui.items.repaint(i) }
    if on { swiftui.nodes.raise(n, ON) } else { swiftui.nodes.lower(n, ON) }
    if swiftui.controls.is_enabled(c.env) { swiftui.items.raise(i, swiftui.items.TOUCHABLE) } else { swiftui.items.lower(i, swiftui.items.TOUCHABLE) }
    if !swiftui.controls.hides_labels(c.env) { swiftui.nodes.add_field(mut c, LABEL, "label") }
    swiftui.nodes.CONTAINER
}
```

- **Styles**: `toggleStyle` puts the style under a key; `swiftui.styled.of` says which one is there.
  One of ours has a kind and the control draws itself accordingly. For one of the app's,
  `swiftui.styled.add` calls its `makeBody(configuration:)`, and the control consists of what comes
  back. `configuration.label` is a *stand-in*: a type with the fields `node part stamp` and the kind
  `swiftui.modifiers.STAND_IN` that becomes the label itself wherever the style puts it.
- **Parts**: `add_field(mut c, LABEL, "label")` adds a view as part 1. In the item it is
  `swiftui.items.part(i, LABEL)`, as one item even if the label has several views, or 0.
- **Own flags** (`FLAG_A`, `FLAG_B`, `FLAG_C`) and `MEMORY` are for the control. A change in them is
  no change of the view, so say it: `swiftui.items.repaint(i)` if it looks different,
  `swiftui.items.invalidate(i)` if its size may be another, `swiftui.nodes.mark(n)` if it consists of
  something else.

**Size** and **arrange** see section 8. **Draw** makes one layer around everything and one for each
thing that moves. A switch slides although nobody asked for an animation:

```
swiftui.motion.gently(!track.fresh) { =>
    swiftui.screen.color(track.parent, layer.BACKGROUND, if on { ink(env) } else { … })
    let knob = swiftui.screen.layer_at(i, "Knob", geo.rect(track.x + x, track.y + RIM, KNOB + more, KNOB), mut track).parent
    …
}
```

**Touch**: raise `TOUCHABLE`, answer `covers` where a finger counts, and act in `touch`:

```
pub fn touch(i: u64, t: swiftui.touch.Touch) -> swiftui.touch.Reply needs { guest.App } {
    let n = k.r64(i + swiftui.items.NODE)
    match t.phase {
        .Down => { press(i, n, true)        .Watch }
        .Move => .Watch
        .Up => {
            press(i, n, false)
            swiftui.state.turn(swiftui.nodes.field(n, "isOn").0, !swiftui.nodes.has(n, ON))
            .Take
        }
        .Cancel => { press(i, n, false)     .Ignore }
    }
}
```

Only change state and return: the update comes at the end of the run loop's turn. The view may be
gone after code of the app ran, so do that last. `swiftui.life.run_closure(field)` calls an
`() -> ()` of the app, `swiftui.life.tell(field, [address, …])` one with arguments.

`Button` (`swiftui_controls`) is the other model: it shows that it is pressed in a way that depends on
the style, a finger may wander 70 points off it, and its style may be a `PrimitiveButtonStyle`.

## 8. Example: a container (`VStack`, `LazyVStack`, a picker)

`VStack` is a container whose content is a `@ViewBuilder` result in a field:

```
VSTACK => { add_named(mut c, 0, "content"); holds(n, swiftui.items.VERTICAL) }     // evaluate
```

`holds` tells the item its axis (so that a `Spacer` or `Divider` inside knows) and answers
`CONTAINER`. Whatever the content is made of, groups, `if`s, `ForEach`s, `AnyView`s, the item then
simply has the views in `swiftui.items.kid(i, 0..count(i))`. A stack leaves the rest to
`swiftui.flow`, which any container of rows can use:

```
VSTACK => swiftui.flow.size(kids, rule, pw, ph)
VSTACK => swiftui.flow.arrange(kids, rule, b, mut out)
```

By hand, `size` measures and `arrange` pushes a `Spot` for each view that is to be seen; both ask for
the same proposals, and answers are remembered, so asking twice costs nothing:

```
let s = swiftui.layout.measure(kid, swiftui.layout.less(pw, 32.0), ph)
out.push(swiftui.layout.Spot { item: kid, x: 16.0, y, pw: swiftui.layout.less(b.pw, 32.0), ph: b.ph })
out.push(swiftui.layout.aligned(kid, swiftui.layout.CENTER, swiftui.layout.MIDDLE, w, h, pw, ph))
```

What a container can ask a view inside, through all modifiers around it:

- `swiftui.layout.priority`, `z_index`, `spacing`, `guide(i, key, down, box)`
- `swiftui.items.tag(i)`, and `is_tagged(i, address, type)`: is this the selected one? That is the
  loop of a `Picker` or `TabView`: read the selection with `read_for`, find the tagged view; to
  select, copy the tag into a room and `swiftui.state.write(swiftui.state.bound(selection), room)`.
- `swiftui.items.trait_of(i, KEY_KIND)`: any value written with `_trait`, as `tabItem` or
  `listRowBackground` might. A trait key is a declared type with `holds: "Value=…"` and a kind.

**Not all views at once.** `LazyVStack` sets `c.lazy = true` before it adds its content and answers
`ROWS`: a `ForEach` in it then only counts its elements. While the item is laid out it asks for the
ones it wants, with the sections they are in:

```
for r in swiftui.rows.runs(node) {              // elements that follow each other
    if r.role == swiftui.rows.HEADER { … }      // or FOOTER, or ROW; r.section is the Section's node
    for j in first..last { let items = swiftui.rows.cell(r, j) }
}
swiftui.items.refill(i, [items that are in sight])
```

`swiftui_lazy.blood` does this for stacks and grids: it measures what is in sight, guesses the rest
from what it has seen, and says `swiftui.items.outgrown(i)` when the guess was wrong. A `List` is this
plus decorations. An item that depends on what part of it can be seen calls
`swiftui.layout.depends_on_place(i)`; `into.visible` in `draw` is that part.

**Several children, one shown** (tabs, a navigation stack): add all as parts, `arrange` only the one
in front, and call `swiftui.life.show(node, on)` for each, so that `onAppear` and `onDisappear` run
and preferences of hidden ones do not count.

## 9. Example: something over everything (sheets, alerts, menus)

A sheet belongs to the view that presents it: it is a part of that modifier's node, has its
environment and ends with it. Only its item is lifted out of the page. In `swiftui_presentation`
a modifier of kind `PRESENTS` shows its content (`EACH`) and, while the binding is true, one more
part, a view `CARD` of ours around what the app's closure makes:

```
if kind == CARD {
    swiftui.nodes.add_field(mut c, CONTENT, "content")
    swiftui.nodes.raise(n, swiftui.nodes.APPEARED)       // so that `leave` runs
    swiftui.over.put(swiftui.items.own(n))               // over everything, offered the whole screen
    return swiftui.nodes.CONTAINER
}
```

`CARD` sizes itself (`all_of`), draws its background, and places the content where it can be seen.

Three things make it behave like Apple's:

- **Later than the page.** SwiftUI looks after what is presented when the page is done with a change.
  So `present` reads the binding, calls `swiftui.life.afterwards(n)`, and acts only when
  `swiftui.life.is_due(n)`; until then it keeps the card as it was with `swiftui.nodes.keep`.
- **`dismiss`** inside means this binding: `show` puts it into the environment before adding the part.
- **Coming and going**: springs of `swiftui.over.calm()` in the first `draw`; `hide` when the binding
  turns off, then a timer after which the part is dropped and `onDismiss` runs. If the presenting
  view itself ends, `leave` lets the layers stay until they are out of sight; the views are gone at
  once.

What is over everything takes all touches; raise `swiftui.items.THROUGH` for something that does not.
Preferences of what is in there do not reach the page.

Only one thing is presented at a time at each level: whoever comes second waits (`is_free`,
`call_next`), as on a phone.

| file | what |
|---|---|
| `swiftui_presentation` | the modifiers and types, when something is shown, `dismiss`, `onDismiss`, what sheets are told (`presentationDetents` and so on, read as preferences of the content) |
| `swiftui_sheets` | cards: detents, dragging, the darkness and the page stepping back behind them, covers, inspectors |
| `swiftui_popovers` | a bubble with an arrow, which is a card of another form (`presentationCompactAdaptation(.popover)`) |
| `swiftui_alerts` | alerts and dialogs; `plan` and `order` say where everything goes and are UIKit's too |
| `swiftui_menus`, `swiftui_entries` | menus beside a button; every view in a menu becomes an entry |
| `swiftui_lifts`, `swiftui_rowmenus`, `swiftui_piles` | `contextMenu`, for a view, for the rows of a list, or for several selected rows at once |
| `swiftui_openers`, `swiftui_groups` | `Menu`, `ControlGroup` |
| `swiftui_dialogs`, `swiftui_photos` | files and photos: sheets that say they are not there and end with "Cancel"; the types of the photo library |
| `swiftui_quicklook` | `quickLookPreview`: a cover with UIKit's `QLPreviewController` (`uikit_previews`) in it, shown by a `UIViewControllerRepresentable` like one of the app's |

UIKit's are made of the same pieces, so that both look the same: `uikit_alerts` takes its plan from
`swiftui.alerts.plan`, `uikit_sheets` its heights, springs and stepping back from `swiftui.sheets`,
`uikit_bubbles` its place from `swiftui.popovers`, `uikit_menus` places and glass from `swiftui.menus`,
`uikit_lifts` (`UIContextMenuInteraction`) where things go from `swiftui.lifts.places`. `uikit_pickers`
has the controllers that show files, photos, fonts and colors.

For other parts:

- A control that opens a menu ends its `evaluate` with `swiftui.menus.popup(mut c, "content", "selection")`
  (`popup_view` for a view it makes itself) and calls `swiftui.menus.open(n, item)` when it is tapped.
- `swiftui.presentation.leave_around(item)` is `dismiss()` for something drawn natively in a sheet, and
  `cover(n, true)` darkens tints behind, as a sheet does.
- `swiftui.modifiers.content_shape(node, kinds)` is what the app says with `contentShape`.
- `swiftui.sheets.is_in_bubble(item)`: a bar in a popover is lower.
- `symbols.said(name)` is what UIKit calls a symbol; menus have those names (chapter 22).
- Glass (`swiftui.panels.glaze`) and its lines (`line_ops`) are the same for alerts, menus and bubbles.
- `swiftui.presentation.shade_screen(true)` takes the hue out of the tint of the screen itself; in UIKit
  `uikit.shown_tint(view)` is the tint as it is just now.

### When the app hears what

Measured on Apple's, and the same here (`PreOrder`, `PreKeys`, `PreAlerts` in `fixtures/swift`):

- A binding that turns off starts the movement; the views in a sheet disappear, and `onDismiss` runs,
  when it is out of sight: 550 ms later for a sheet, 522 ms for a cover, 415 ms for an alert or a
  dialog.
- A button in an alert or a dialog sends it away *first*. Its action and the binding (told twice) come
  when it is gone (`swiftui.presentation.leave_first`, `finish`). A finger that drags a sheet away tells
  the binding at once.
- The keyboard goes under a sheet, a cover, a dialog and an alert. Under an alert the field loses its
  focus; under the others it keeps that and cannot be typed into (`keyboard.sleep`). When what lies
  over it goes, the keyboard comes back in the same moment (`keyboard.wake`), and the focus when it is
  gone, before the action of the button. With a popover or a menu the keyboard stays.
- The screen loses the hue of its tint while something lies over it that has to be dealt with. A sheet
  keeps its own, whatever comes over that.

### Where menus and lifted views go

- The menu of a button goes down in the upper half of the screen and up in the lower one, at the edge
  of the button that is nearer to the edge of the screen; the items are the other way round when it
  goes up, unless the app says `menuOrder(.fixed)`. In a bar only an icon leaves out the room around it.
- A view that is held grows by 26 points, at most by 15 %, or shrinks to the screen less 16 at each
  side. The menu is below it in the upper half of the screen and above in the lower one; below a
  preview of the app's own if it fits. The view makes room if the menu fits nowhere. Their edges are one
  below the other at the side of the screen that the view is on, or in the middle, and on the left for
  whatever begins at the edge of the screen (`swiftui.lifts.places`, `PreAlign`).

## 10. Example: something that moves (`animation(_:value:)`)

Nothing of ours runs while something moves. An update lays everything out in its final place; if it
belongs to an animation, `swiftui.world.MOTION` holds it while items are drawn, and
`swiftui.screen.set` lets the layer's number go there over time instead of setting it. So whatever is
drawn with `set`, `color`, `fill`, `own` and `layer_at` animates by itself, frames included.

`withAnimation` and `Binding.animation` put the animation into the transaction of the change.
`animation(_:value:)` is a modifier that switches it on for the views inside it (`swiftui_motion`):

```
evaluate   swiftui.seen.notice(n)                  // has the field `value` changed? then TURNED
draw       remember MOTION; if TURNED { MOTION = the modifier's animation }
drawn      MOTION = what it was
effect     swiftui.seen.over(n)                    // the update is done
```

Views that come fade in and those that go fade out, unless something else is said. Section 18 tells
what happens then, and what is behind it. For a part's own movements:

| | |
|---|---|
| `swiftui.motion.gently(moving) { => … }` | what is set in there slides, asked for or not |
| `layer.animate(l, field, to, delay, length, curve)` | one number of one layer, now |
| `swiftui.animation.spring / cubic / …`, `move_to(o, l, field, v)`, `time(o)` | with an `Animation` |
| `swiftui.motion.let_go(i, animation, field, v)` | the item ends, its layers leave this way |
| `swiftui.motion.animation_at(n)` | the animation that a change at node `n` belongs to in this update, or 0 |
| `swiftui.changes.draw(i, into, layer.CONTENT, way, data, ops)` | a drawing whose numbers go from the old to the new: section 18 |
| `swiftui.motion.after(ns, function, context)` | a closure of the app's, later |
| `runloop.after(ns, runloop.FUNCTION, address, word, every)` | a function of ours; `swift.parts.address(library, TABLE, Fn.X)` is its address. Cancel it in `end` |
| `swiftui.life.again_in(n, seconds)` | evaluate the node again: clocks, `TimelineView` |

A number that only our code can work out, frame by frame, needs a timer: `ScrollView` glides this
way, every 1/120 s. Prefer a layer animation.

## 11. Fingers, keys, wheels, scrolling

A finger that comes down is offered to every `TOUCHABLE` item under it, from the innermost out. Each
answers `.Ignore`, `.Watch` or `.Take`. Everybody who watches hears every move, until one takes it;
the others then get `.Cancel`. That is how a button in a list looks pressed at once while the list
may still turn it into scrolling after ten points: `touch` in `swiftui_scrolls`. The event that
decides may come from a timer too: `swiftui.touch.take(i)`, for a long press.

The views' gestures are items around the views, each with a tree of recognizers
(`swiftui.recognizers`), and follow Apple's rules of who goes before whom; section 18 has them.
A control of ours that is its own gesture is best an item too (a modifier with `EACH`, `TOUCHABLE`),
with what it knows in the item's `MEMORY`. `swiftui.touch.local(i, x, y)` gives points in the item,
`swiftui.touch.near(i, x, y, slop)` says whether it is still there. Coordinate spaces by name are in
`swiftui.spaces`.

Keys go to one item: `swiftui.touch.take_keys(i)`, or `take_keys(0)` for nobody. Its `key` hook
gets a `GOT_KEYS` first and a `LOST_KEYS` in the end, and in between `events.KEY`s: a code point, 8 for
delete, 10 for return. What it does not use goes to the items around it. `FocusState` follows by
itself. Text fields and the keyboard are in section 17.

`scroll` gets wheel events; `ScrollView` shows how. Content that is scrolled moves by the layer's
`SCROLL_X` and `SCROLL_Y` alone; `swiftui.layout.moved(i)` tells what is inside and cares.

## 12. Views that tell the views around them

Nothing is passed up when a view says something. A node that sets a preference calls
`swiftui.preferences.announce(n)`; whoever wants to know walks the tree below when everything is
evaluated:

- `swiftui.preferences.collect(n, key type, out)` reduces a `PreferenceKey`, as the app sees it.
- `swiftui.preferences.find_all(n, KIND, not_below, mut out)` finds all nodes of a kind, in order,
  without looking into nodes of kind `not_below`. This is for what bars and windows want to know:
  let `navigationTitle` be a modifier with the title in a field that announces itself, and have the
  stack look for it below the page that is in front, but not in another stack in there.

A node that calls `swiftui.life.listen(n)` gets `settled(n)` after every pass. There it looks again and
calls `swiftui.items.invalidate(own item)` if what it found is something else than last time.

A view that belongs to one place and is shown in another, such as a button in a `toolbar`, stays a
part of the modifier's node, whose `EACH` does not show it. The bar takes its item with
`swiftui.items.joined(swiftui.nodes.child(n, SLOT), swiftui.items.IN_HSTACK)` and puts it into its own
item with `refill`, while it is laid out. (`find_all`, `listen` and `settled` are there for this, but
nothing uses the three together yet: whoever builds the first bar should expect to adjust them.)

## 13. State, bindings, objects

A `@State` is a *location*, an object that outlives the views that mention it, knows which nodes read
it, and marks them when it is written. A `Binding` is a location too: the state itself, closures, a
key path into another one. In `swiftui.state`:

| | |
|---|---|
| `follow(n, binding) -> bool` | a `Binding<Bool>`, and `n` is evaluated again when it changes |
| `read_for(n, binding, out)` | any `Binding`, the same |
| `turn(binding, on)` | sets a `Binding<Bool>` |
| `write(bound(binding), room)` | sets any; the value in `room` is used up |
| `peek(bound(binding), out)` | reads without depending on it |

Property wrappers are types with a kind whose part implements `bind`; `swiftui_wrappers` has all of
Apple's and calls `update()` of the app's. `@Observable` and `ObservableObject` classes are watched
while a node's code runs, between `swiftui.nodes.start_reading(n)` and `stop_reading`. If you call a
closure of the app that makes views, put it between these two: `show` in `swiftui_presentation`.

Values of the app's types are handled by `swift.values`: `copy(to, from, t)`, `take`, `destroy`,
`room(t)`, `drop`, `case_of` and `set_case` for enums and optionals. `swift.hashing.equal(a, b, t)`
compares.

## 14. When what runs

- `swiftui.life.later(n)` during `evaluate`: `effect(n)` runs when the picture is up to date, last
  view first, innermost modifier first. That is SwiftUI's order.
- A node with the flag `swiftui.life.WAITS` gets `effect` when it first stands for a view.
- `leave(n)` when it goes off the screen, only if `APPEARED` is raised.
- `swiftui.life.afterwards(n)`: once more when the page has come to rest; section 9.
- `swiftui.life.at_the_end(function, context)`: when the update is over.

- When the app starts (`swiftui.launch`): the app is made, its delegate hears `willFinish` and
  `didFinishLaunching`, the app's `body` runs, the scene connects, the app's `body` runs once more if
  it reads `scenePhase`, then the views come, with `scenePhase` `.inactive`. After the first picture it
  is `.active`, for the app first, then for its scene's delegate, then for the views.

`body`s run parents first, in the order of the views; `onChange` closures get the value from before
the update. `fixtures/swift/CoreOrder.swift` prints all of this on Apple's side.

## 15. Finding names, testing, comparing with Apple

```
build/vamp missing APP           names the app imports that we do not have
build/vamp tables                checks all rows of MAKERS
VAMP_STRICT=1 build/vamp …       stops with the name at the first thing that is not there
build/vamp daemon APP --socket PATH     phones for tests, which are written with nav (NAVIGATION_DSL.md)
sh fixtures/swift/check.sh       runs the probes and compares with what Apple printed
python3 fixtures/swiftui/compare.py Tasks     uses an app and compares places and pictures
```

`xcrun swift-demangle` or `~/.local/llvm-20/bin/llvm-cxxfilt` do not know Swift's rules on Linux;
read a mangled name with `Mangling.rst` of the Swift repository beside it, or copy one that is
imported by an app: `vamp missing` on a debug build is the best source, as nearly every modifier is
a function there.

**Probes** (`fixtures/swift/Core*.swift`) are small apps that print what happens; Apple's simulator
has printed the `.expected` files. To learn how something behaves, write one, compare, and keep it.
`CoreFrames.swift` shows how to print the frames of any layout, `CoreMoves` is for looking at
places on the way of an animation (`nav.expect_at`, `nav.expect_size`).

Every probe runs as a release and as a debug build (`NameDbg.app`), which go through different
functions of ours and must print the same.

Mistakes that cost time:

- A `$` in a Blood string is written `$$`.
- An `init`'s arguments are its own (release or take them); those of methods are not.
- `swift.arrays.EMPTY` is where the empty array is noted: the array is `k.r64(swift.arrays.EMPTY)`.
- A type parameter that a key path argument tells is not passed; one that a metatype tells is.
- `VALUES` rows are numbered: add at the end. A constant such as `22913` in a row is
  `library * 256 + 128 + …` of the key's constant.
- Do not read a binding with `peek` in `evaluate`: the control would never hear of a change.

## 16. What is not there

- Letters and words: [LETTERS.md](LETTERS.md) has its own list.
- Right to left ([how it works](#23-right-to-left)): the lists of an edited page have their chevrons 8 points
  further in than Apple's, the wheels of a `UIPickerView` keep their order, and of the 113 symbols for which
  Apple has another drawing there we show the mirrored one, clocks and digits included.
- Motion: symbol effects move as measured, but the parts of a symbol are those of our drawings.
  For an exact quarter turn with two fingers, a phone sends `rotation nan`. Here the app gets a number. A
  `phaseAnimator` around an `Animatable` modifier of the app's waits two to four times as long
  between phases on Apple's. The first row of a lazy stack that becomes the last leaves over the top
  edge there, and over the lower one here; rows that go far away start or end up to one row from
  Apple's, which are not the same twice. `navigationTransition(.zoom)` and the sheets' own movements
  are described with their parts.
- Shaders: a view with more than 48 drawings goes through a `colorEffect` as one; a `visualEffect` takes one
  shader, which gets its colors as in light mode and works before the effect's other filters; a pattern in letters
  starts up to 3 points from where Apple's does; `Shader.compile(as:)` is missing.
- Accessibility: names, values, hints, traits, actions, what is hidden and what stands for a view go into the
  tree; the buttons of `accessibilityActions { }` are accepted and forgotten.
- Order: siblings that disappear together, several `task`s that start together, and the bodies of
  views on whose size nothing depends can run in another order than Apple's.
- Navigation, bars and tabs: the phone is a compact one, so a split view is always a stack, its
  `columnVisibility` is kept and changes nothing, and tabs have no sidebar (`TabSection` and
  `TabViewCustomization` are there, their JSON is ours). A screen that zooms goes back by its button,
  a swipe from the edge or by pulling it down, not by pinching; how small it gets under the finger is
  a guess. `navigationSubtitle` and `ToolbarSpacer` are accepted, `navigationDocument` draws nothing.
  A `.status` beside nothing but a `Spacer` and a button is 5 points off. Closures of `userActivity` run once when a view appears, on Apple's three times.
- Lists and scrolling: `sectionIndexLabel` arrived in OS 26. A `Table` shows its first column, as on
  any iPhone; columns side by side, for a wide screen, are missing, and with them sorting and hiding by
  the titles (`TableColumnCustomization` can be written down, in a form of ours). A single `TableRow`
  takes nothing that is dropped on it. Indicators show how far a scroll view is and cannot be dragged.
  On a phone, VoiceOver can still read a few rows above the screen; ours are gone when they are out of
  sight. A `ScrollTargetBehavior` of the app's is not asked for its `properties` (OS 18.4), and
  `accessibilityScrollAction` is never called. A lazy stack with sections that starts at an id in the
  middle guesses where that is on Apple's and can be a hundred points off; ours is exact.
- What is shown over something else: files and photos cannot be picked or saved (the sheets say so,
  "Cancel" works, and `onCancellation` or `.failure(userCancelled)` reaches the app); keyboard
  shortcuts in menus are accepted and not shown, as on a phone; `PresentationSizing` is asked nothing,
  as in a compact width. Quick Look shows pictures and text; of all other files (PDF, too) it says the
  name, the kind and the size. Titles of tiles in menus are not hyphenated.
- Fields: `findNavigator`, `writingToolsBehavior` and `focusEffectDisabled` are accepted and do nothing;
  nothing is corrected, there is no emoji keyboard, and the words above the keys are ours, not Apple's.
  A text of thousands of characters is set anew with every key, about a millisecond for 3000.
- Controls: the pipette of the color sheet says that it is missing; colors put aside there are kept
  as long as the app runs; colors that one mixes are called `#RRGGBB`. A calendar with a time below
  it is not cut off where there is less room than it needs. What a share sheet's activities do beyond
  "Copy" is up to nobody: they close the sheet and tell the app that it was shared. `hoverEffect`,
  `help` and `defaultHoverEffect` are for a pointer, which a phone does not have.
- UIKit, alone or inside SwiftUI: rows and cells are moved by hand within their table or collection
  (`uikit_carry.blood`), but not dragged out of it or between two of them; an empty place of a
  collection does not offer a context menu; the diffable data sources are those of Swift, not the
  classes of Objective-C. A sideways section of a compositional layout comes to rest up to 24 points
  short of where a fling takes it on Apple's.
- Scenes: one window. `openWindow`, commands and their shortcuts are accepted and do nothing;
  `backgroundTask` never runs, since nothing goes to the background; `DocumentGroup` is missing.

## 17. Text, focus, the keyboard, and UIKit

| what | where |
|---|---|
| a text that is being typed into: selection, undo, words, rows | `editing`; `editing.hand` for fingers, `editing.keys` for keys. UIKit's fields use the same |
| `TextField`, `SecureField`, `TextEditor` | `swiftui.editor` (what happens), `swiftui_editor_page` (how it looks), `swiftui_editor_touch` |
| styles, submit, focus, focused values | `swiftui.fields`, `swiftui.submit`, `swiftui.focus`, `swiftui.offered` |
| the bar with Cut, Copy, Paste | `editmenu` |
| `textSelection(.enabled)` | `swiftui.selectable` |
| the keyboard | `keyboard`, its keys in `keyboard_keys` |
| views and controllers of UIKit's in SwiftUI | `swiftui.bridge`, `uikit_hosting` |
| SwiftUI in UIKit: hosting controllers, cells | `swiftui.hosts` |
| start of an app, delegates, `scenePhase` | `swiftui.launch` |
| several scenes, modifiers of scenes, commands | `swiftui.windows` |

What other parts use of it:

- `keyboard.height()` is what it takes of the screen; the safe area (`swiftui.over.safe()`) has that
  taken off already, `swiftui.over.safe_without_keys()` has not. `into.keys` in `place` says the same
  for `ignoresSafeArea(.keyboard)`. A bar above the keys asks for its height with
  `keyboard.make_room(h, bare)`.
- A control that is no field but wants keys calls `swiftui.touch.take_keys(i)` in `touch`; the
  keyboard comes only for who says `keyboard.want(traits)` when it gets them.
- `swiftui.scroller.reveal(i, rect_on_screen)` scrolls whatever is around an item. Fields do it with
  the line that has the caret, when they get the keys and when the keyboard comes.
- `editmenu.show(around, items, …)` puts Apple's black or white bar over a rectangle on the screen;
  `editmenu.offer_words(around, words, dark)` offers to copy a text.
- `layer.set_hint(l, s)`: a field is found in tests by its placeholder too, as with Apple's.
- `uikit.board_text()` and `uikit.set_board_text(s)` are the pasteboard.
- `swiftui.life.at_the_end(function, context)` runs when everything of an update has happened.
  `swiftui.world.DEPARTING` is 1 while `onDisappear` closures run.
- `events.is_waiting()`: between two keys that arrive together the frameworks bring everything up to
  date, so each key sees what the one before did.

Rules that were measured, and that are easy to break:

- `focused = .x` is a wish until the update is over; reading it right away gives the old value.
- `set` of a binding is called twice for each key, and twice when a field gets the focus.
- While a field has the focus it shows what was typed, even if the setter keeps something else. It
  takes the app's text when that becomes another one, or when the focus goes.
- `onSubmit` closures run from the outermost to the innermost, up to a `submitScope`.
- A field that goes away has lost the focus before its `onDisappear`, but a `FocusState` still says
  the old value in there.
- `defaultFocus` focuses nothing on a phone, and a `.focusable()` view never has the focus there.
- What `clipped()` or `clipShape` cut off still takes fingers.
- A real keyboard does not change the shift of the one on the screen, unless the app puts another text
  into the field or a toolbar over the keys is made anew.
- A focused field is scrolled until its text just touches the edge of what covers it, and not again
  while one types (`swiftui.scroller.reveal`).
- Fields follow `UITextField.appearance()`: `backgroundColor` and `clearButtonMode`.

### SwiftUI in UIKit

Every tree of SwiftUI's views that something of UIKit's shows is a *host* (`swiftui_hosts`): a
`UIHostingController`, a cell with a `UIHostingConfiguration`, or the view that such a configuration
makes. Hosts have worlds of their own (safe area, focus, sheets), but one clock and one state.

- A finger goes to the innermost host at that place; if nothing there wants it, to those around it.
- A controller with a host that is a screen of a `UINavigationController` hands its title, its toolbar
  and its search to that controller's bars (`swiftui_hosts_screens`), and links push another host.
  Scroll views in it move the large title and the bars' grounds (`swiftui.hosts.scrolled`,
  `uikit.host_scrolled`). `navigationDestination(isPresented:)` and `(item:)` do nothing there without
  a `NavigationStack`, as on Apple's; nor does `searchable` show a field.
- `scenePhase` is `.background` in a host. `dismiss` closes a presented controller or pops one.
- `swiftui.hosts.belong(host, owner)`: the host is the inside of a control of UIKit's (`UIDatePicker`
  is SwiftUI's `DatePicker`), which says what the environment is; `surround(host)` when that changes.

### UIKit's lists

| what | where |
|---|---|
| where the items of a collection go, as arithmetic | `collecting` (with tests) |
| layouts: flow, own, compositional, lists | `uikit_layouts`, `uikit_compositional` |
| cells in sight, selection, changes | `uikit_collection`; for tables `uikit_table`, `uikit_table_edits` |
| what a cell shows: list and other content configurations | `uikit_contents`, `uikit_backgrounds` |
| accessories, swipes | `uikit_accessories`, `uikit_swipes` |
| a screen without content | `uikit_empty` |
| pages, wheels, dates | `uikit_pages`, `uikit_wheels`, `uikit_dates` |
| those same things as structs of Swift's | `uikit_structs` (rows: properties, enums), `uikit_overlay` (functions, closures) |
| snapshots, diffable data sources, registrations | `uikit_snapshots`, `uikit_diffing` |

- A configuration is one object of ours, whether Objective-C or Swift holds it; Swift's struct is a
  reference to it that is copied before it changes. A new property is a row in `props` and, for Swift,
  a row in `uikit.PROPERTIES`.
- A cell hears of its state once before it is laid out, however often that has changed: `settle_cell`.
  Whoever changes something that belongs to the state calls `cell_updates(cell)`, which only marks it.
- Cells are measured when they come into sight. If something above what one looks at turns out to be
  longer, `uikit_scroll.slip` moves the content, the finger and the glide along.
- Colors with a name are equal only to themselves, as on Apple's, however alike they are.
- What a subclass written in Swift overrides with a bridged struct (`updateConfiguration(using:)`,
  `configurationState`) has another name in Objective-C, `_bridged…`: ask with `cell_override`.

### UIKit's bars and searching

| what | where |
|---|---|
| navigation, tab and tool bars | `uikit_bars` |
| `UISearchBar`, `UISearchController`: the bar, what lies over the screen meanwhile | `uikit_search` |
| `UISearchTextField`, its glass and its tokens | `uikit_search_field` |
| suggestions | `uikit_offers` |

- `bar_parts(bar, item)` says where everything of a navigation bar is, `bar_rests` how high it is
  before anything scrolls and how much of that can go. Whoever adds a part adds it there: layout,
  scrolling and the way from one screen to the next all ask these two.
- What a search lays over a screen is one view, `SE_COVER`: the veil, the controller with results, the
  list of suggestions, in this order. It has the screen's safe area and goes where the screen goes.
- What is asked of a text field's subclass (`textRect(forBounds:)`, `leftViewRect(forBounds:)`, …) is
  asked each time it is laid out, because an app may override any of them: `asked_rect`.

## 18. What moves, and what fingers do

| what | where |
|---|---|
| `Animation`, curves, springs: where one is after so much time | `swiftui.animation`, `curves` (pure) |
| what an animation remembers (its turn, its speed), so that another can take over | `swiftui.course` |
| animations under way, for a number of a layer or any data | `swiftui.runs`, `layer.travel` |
| `animatableData` of any type as numbers; amounts of such data | `swiftui.vectors`, `swiftui.amounts` |
| drawings that change: shapes, effects, texts, transformations | `swiftui.changes` |
| words of a text that go to other lines; digits that roll | `swiftui.wording`, `swiftui.rolling` |
| `Animatable` views and modifiers of the app's: a body for every picture | `swiftui.movers` |
| `withAnimation`'s completion | `swiftui.completions` |
| views that come and go: *passages* and their phases | `swiftui.passing`; what a transition looks like: `swiftui.transitions` |
| rows that come into sight or leave it while others make room | `swiftui.spots` |
| `matchedGeometryEffect` | `swiftui.matched` |
| `phaseAnimator`, `keyframeAnimator`, `KeyframeTimeline` | `swiftui.animators`, `swiftui.keyframes` |
| `symbolEffect` | `swiftui.symbol_effects`; the parts of a symbol: `symbols.Drawn.parts` |
| `sensoryFeedback` | `swiftui.feedback` |
| gestures: trees of recognizers, who gets the finger | `swiftui.recognizers`, `swiftui.touch.pass` |
| `draggable`, `dropDestination`, `onDrag`, `onDrop`, rows of a `ForEach` | `swiftui.drags` |

**The clock.** Everything moves by the app's virtual time and by pictures of 1/60 s: `ui.picture()`
is when the picture being made is shown. An animation starts with the picture after the change. While
one is under way `ui.wants_frame` says so and the run loop makes pictures; else nothing runs. All
state is in guest memory, so a fork in the middle of an animation goes on by itself.

**Overtaken animations.** A run knows the way it goes and not from where to where: what is shown is the
value the app has set, less what all runs still have to go. So `layer.set` on a number that moves
only moves its end. Curves add up; a spring takes the place of what was there, from where that is and
as fast (`swiftui.animation.merge`). SwiftUI's usual spring is not a formula but small steps
(`curves.flow`), which is why it looks a little different when pictures are late.

**A drawing that changes** gives `swiftui.changes.draw` the data that Apple calls `animatableData` (type
and address, or some numbers). For every picture on the way the part's `on_the_way` is asked for the
drawing with the data in between; colors, widths and points of the same kind of drawing move
without that (`draw.numbers_of_both`). `Way` says how two drawings that cannot be compared follow each
other. A fade that is overtaken by the next one is not drawn inside of it: `draw.overtaken` keeps the
drawings side by side, each with its share, and forgets those that nobody sees any more. Whatever you
keep for a movement that can be interrupted for ever has to end like that; an app left alone for ten
minutes shows it: compare `nav.Phone.metric("heap_bytes")` after `nav.advance(60000)` and after nine minutes more.

**Coming and going.** Nodes tell `swiftui.passing` who arrives, departs and returns. A departing view
stays a node with an item, out of the layout, until its transition is over, and is the same view
again if it comes back. `prepare` puts items around it that look as `swiftui.transitions.look(steps,
phase, rect)` says; lazy stacks and grids do the same. Lists do not: their rows go through
`swiftui.motion.arrive(layer)` and `depart(node)`, which play the same looks on the layers alone. A
container that takes views away itself should call those two.

A transition of the app's is a small tree of views around the item, not above its node. What that tree
puts into the environment (a font, a style, a `textRenderer`) still reaches the view: the passage gives
its outermost node (`WEARER`, flag `DRESSED`) the environment that the placeholder in the tree has,
whenever either of them changes. `transition(.symbolEffect)` is a record in such an environment, too.

**Rows out of sight** have no views. When others make room in an animated update, those that come into
sight have never been anywhere: `swiftui.spots.come` says from their number where they would have been,
and `place` sends them home from there; `leaving` and `slide_off` have the layers of those that are
pushed out go on to where the rows are now. A container that only makes what one sees keeps a block
of `spots.keep` for that. What comes from far away starts not much more than a screen beyond the edge,
as measured (`far`). In a list a row that changes places goes in front of the others, and all of it
takes the 0.3 seconds of UIKit's tables, 25 ms before SwiftUI's own animations begin.

**Matched geometry** needs the final layout first. The first pass of an update leaves everything where it
was; `matched.start` puts what appeared to where it comes from, `follow` sends it home; each is a layout
pass of its own, and only pages with such views have them.

**Completions** run just behind the picture after the last one that moved, even if nothing moved at all.

**Texts that change.** `contentTransition(.numericText())` keeps the letters that both texts begin with
and those that both end with; what is between rolls, letter after letter, with the app's animation.
`.interpolate` moves whole words (`swiftui.wording`), and a changed text without either fades.

**Symbols.** An effect is a record in the environment that the images below find
(`swiftui.symbol_effects.KEY`); it draws each part of a symbol into a layer of its own and moves those
with every picture (`tick`). A state such as `scale` or `disappear` is there at once when it becomes
active, whatever the animation, and only the way back from it is seen. `replace` is a way of
`swiftui.changes`.

**Fingers.** A finger is a disc: its middle and 31 points on two circles around that. Where nothing can
be tapped exactly in the middle, it means the button or the gesture that most of the points are on. One
is enough where there is nothing at all, 3 have to be there beside something that does nothing, 5 in
something that takes fingers itself (`swiftui.touch.meant`). Then, from the innermost view out,
everybody hears of it, in this order of rank: `highPriorityGesture`, the view's own, gestures around it; `simultaneousGesture` is
asked besides. A gesture that may still be recognized makes those behind it wait, and what they
wanted to say is said, or never, when it is decided. A long press that has begun to count keeps
taps behind it away; a button behind a gesture acts, but does not look pressed; a scroll view takes the
finger after 10 points unless a drag inside has it. A recognizer of UIKit's whose delegate lets it work
alongside others takes the finger from no gesture and nothing that scrolls; if it is for a movement, buttons
lose the finger when it begins, whatever its `cancelsTouchesInView` says. Recognizers are pure trees over
`swiftui.recognizers.Input` and can be tested without an app. Two fingers of a `nav.pinch` or `nav.rotate` in a
test, or the wheel with ctrl in the viewer, move at the same time; `events.moves_too` keeps them one
step.

**Drags between views** are made on the page: what is dragged is a picture of the view that follows the
finger, the payload an `NSItemProvider` (`uikit.provides`). A list or grid that wants to take drops
between its rows answers in `swiftui.drags` through `DynamicViewContent`'s modifiers; nothing else is
needed. A gap opens before the row that is under the finger; that row's number is what the app is told.

**Lines.** Text and `UILabel` do not leave a short word alone in the second of exactly two lines
(`swiftui.lines.keep_company`).

## 19. Navigation, bars and tabs

| what | where |
|---|---|
| `NavigationStack`, `NavigationView`, links and destinations: names and types | `swiftui.navigation` |
| the screens of a stack: which there are, how one follows the other, the swipe back | `swiftui.pages` |
| `NavigationPath` and its form that can be written down | `swiftui.routes` |
| `NavigationSplitView` on a phone: a stack whose columns always exist | `swiftui.split` |
| the bar of a screen, at the top and the bottom | `swiftui.bars`; where things go in the row is arithmetic, in `swiftui.barlines` |
| `toolbar` and everything else that is said about bars | `swiftui.toolbars` |
| `searchable`: the field in the bar, scopes, tokens, suggestions | `swiftui.search`, `swiftui.searchbar` |
| `TabView`, its bar, its pages with dots | `swiftui.tabs`, `swiftui.tabbar`, `swiftui.paging`, `swiftui.tabcontent` |
| screens and covers that zoom out of a view, what lies behind a screen | `swiftui.zooms`, `swiftui.grounds` |
| bars at the bottom and over the keyboard for views that are in no stack | `swiftui.loose` |
| `UINavigationBar.appearance()` and the like, for SwiftUI's bars too | `uikit_looks` |
| the `UINavigationController` and `UITabBarController` that apps find behind stacks and tabs | `uikit_standins` |
| controllers of UIKit's that an app pushes there, as screens of the stack | `swiftui.foreign` |
| titles that are bindings: the menu's "Rename", `RenameButton`, the field for the title | `swiftui.renaming` |
| in which order things hear `onDisappear` that lie behind others when all of it goes | `swiftui.farewell` |
| links into the app, `userActivity`, `onContinueUserActivity` | `swiftui.activities`, for delegates `uikit_links`; `nav.open_url` in a test |

A stack's node holds *entries*, one object for each screen that is on it. `swiftui.pages.entry(page)`
is that of a page, and `word(e, …)` a number in it. A page is evaluated when its screen first shows
and stays until the screen is popped; `seen` are the two that are drawn while one slides. The bar is
an item of its own beside the page, so that the bars of two screens can become one another while the
screens slide.

What other parts use of it:

- `swiftui.pages.page_around(n)` and `around(n)`: the page and the stack around a node, or 0.
  `closest(n, kind)` looks for any kind and stops where something presented begins.
- `swiftui.pages.push_held(stack, n, view)`, `renew_view(n, view)`, `take_back(n)`: a view of yours as
  a screen, as a picker with `.navigationLink` does. `leads(stack, item)`: is there a destination.
- `swiftui.bars.scrolled(i, past, left)` is what whoever scrolls calls: large titles, the field of a
  search and the backgrounds of both bars follow without a layout pass. `settle_at(i, past)` is where
  a glide has to end so that a large title is there or not.
- `swiftui.bars.around(i, label)` is the room around a button in a bar, `item_env` the environment of
  what is in one, `leave(env)` that of what such a thing presents.
- `swiftui.loose.foot(n)` is how much a bar takes at the bottom of the window, sheet or `TabView` at
  node `n`. Whoever adds another place that views can be shown in without a stack asks it for the safe
  area, and lets `swiftui.loose.inside` put the bar there.
- `swiftui.bars.keys_height()` is what the keyboard covers beyond the edge that is always covered.
- `swiftui.searchbar.is_suggested(env)`: is a view a suggestion; `searched_by(n)` for which search.
- `swiftui.presentation.dismissing(env, location)`: an environment whose `dismiss` and
  `presentationMode` set a `Bool` to false.
- `uikit.bar_look(n, class, covers, tone)`, `tab_look(n, chosen, covers, tone)`: what the app says about
  the bar over the stack or tabs at node `n`, or about all bars; `looked(class, at)` the same for any class.
- `uikit.controller_at(n)` is the controller that something of UIKit's at node `n` is inside of. SwiftUI's
  stacks and tabs have no controllers here; when an app asks for one (`navigationController`,
  `children`, `parent`) it gets a *stand-in*, made then, whose methods do to the stack what the app
  wants. `is_standin(c)` says so. Extensions of the app's that override `viewDidLoad` and its like are
  called for them, for all stacks and tabs from the start.
- `swiftui.tabs.page(x)` is the outermost node with nothing but the tab of item `x`, which is what comes
  and goes; `page_over(view, n)` the same for whatever is in it. `node(x)` can be that of a modifier
  around several tabs.
- `Into.under` says how far something covers the edges although views around ignore that: whatever is
  UIKit's on Apple's, as pages are, keeps clear of it all the same. `Into.kept` is what the app itself keeps
  at an edge with `safeAreaInset`: the screens of a stack in there and their bars take no notice of it.
- `swiftui.bars.keeps(e)`: does a finger at the left edge leave this screen alone? So it does without a bar
  or without the button back. UIKit's own stacks ask their recognizer's delegate, which is the
  recognizer itself until an app sets another (`uikit_bars.leads_back`).
- `swiftui.styles.is_said(env)`: has the app itself, not the system, said how what is here is painted? Buttons,
  links, menus and labels of groups have that color then, not the tint. `swiftui.toolbars.is_symbol(n)`:
  a button that is a symbol and a whole item of a bar; that takes the tint all the same.
- `swiftui.cells.follow_links(i)`: rows whose link is open stay gray while it is.
- `swiftui.life.put_ahead(n)`, `put_first(n)`, `depart_first()`: for the few places where Apple's order
  of `onAppear`, `onDisappear` and `onChange` is not the usual one.

- `swiftui.sharing.with_rename(env, function, context)`: an environment whose `rename` does this.
- `keyboard.expect(may_be_large, before, is_empty)` and `Traits.waits` are for a field whose return key
  is gray until something is written in it, as that of every search is.

Rules that were measured, and that are easy to break:

- On the right of a bar what a `toolbar` has with no place of its own comes first, then what is to be at
  the edge (`topBarTrailing` and `navigationBarItems`, those of the outer modifier first), `navigation`
  if a button leads back, `primaryAction`, and what confirms or destroys. On the left are what is to be
  at that edge, what cancels, and `navigation` if nothing leads back.
- The bar at the bottom of a stack keeps the first `toolbarBackground` that any screen has for it, with its
  visibility and `toolbarColorScheme`, for good (`swiftui.pages.first_foot`); without `.visible` nothing is
  behind it, ever.
- The arrow of a link is the row's if the link is all there is in the row; beside other views it is the
  link's own, which is then as wide as it can be (`swiftui.cells.points`). It has a quarter of the color
  the app has given the link.
- A destination is evaluated one round after its value has come to the path, when `onChange` of the
  path has run. After the button back it is the other way round: the screen below appears first.
- The first screen's `onDisappear` runs when the push is over for the eye, 0.5 s after it began; its
  state stays. A `task` of a covered screen is cancelled then, and starts again when it comes back.
- Whatever goes away with screens or tabs behind it: these hear that they come and go once more, first
  the covered screens of a stack, then what shows, then the first screen again (`swiftui.farewell`).
  What it had presented hears after all others that it goes (`swiftui.life.late`).
- When a window, a pushed screen or a sheet is new, the modifiers around all that it shows hear first that
  they appear, then the views inside, the last one first. They go in the same order. The rows of a new
  list come after everything else that comes, and after what went; those of a list go from the first to
  the last (`swiftui.life`, `swiftui.rows.goers`).
  What has never been on the stage of a new stack comes only when what it replaces has gone
  (`swiftui.life.hold_back`).
- A tab is evaluated when it first shows, and keeps its state. So does a page of the page style, as
  far as the number of pages and their tags can be known without it (`swiftui.paging.rests`).
- A bar shows its background only while something is behind it. The first screen has no bar if there
  is nothing to say in it, further ones always have.
- Bars are UIKit's: of a gradient that an app wants behind one they show only the first color, of
  `color.gradient` that color.
- What a `toolbar` has for the top is lost outside of a stack, what it has for the bottom is not. For
  the keyboard counts only what is said on the screen with the field, not around its stack.
- A tap on the tab that is there already sets the selection once more, goes back to the tab's first
  screen, or if that shows, to where its scroll view begins.
- A scroll view follows a finger from about half a step before it was sure of it, to where the finger
  goes up, and is thrown as fast as the finger was one step before the last (`scrolling.finger_speed`).
  Where it would come to rest with less than 60% of a large title gone, that comes back.
- Columns of a split view have large titles, but the middle one a small one if it has a toolbar and came
  first, for as long as it shows the same view. Going back tells `preferredCompactColumn` only if the one
  gone back from was preferred.
- A tab bar that a screen hides stays hidden on the screens pushed over that one.
- A keyboard goes for good when its screen is covered. It lies in front of a tab bar, and moves a bar
  at the bottom up, or takes its place if there is a `.keyboard` item.
- `swiftui.items.HEAD` and `TAIL` are only right after an item's `drawn` has run: use the first of its
  `LAYERS` in there.

## 20. Controls

| what | where |
|---|---|
| how a control looks and moves, for UIKit's and SwiftUI's alike | `controls` (switch, slider, stepper, segments), `wheels`, `months`, `datewheels`, `dates` (pure) |
| `Button`, `Link`, their styles, `Menu`'s button | `swiftui.controls`, `swiftui.openers` |
| `Toggle`; a label with a control behind it | `swiftui.toggles`, `swiftui.beside` |
| `Picker`: which style means what | `swiftui.pickers`; closed: `swiftui.picked`; `segments`, `options` (rows), `wheels` |
| `Slider`, `Stepper`, `ProgressView`, `Gauge` | files of that name; declared in `swiftui.meters` |
| `DatePicker`, `MultiDatePicker` | `swiftui.datepicking`, `swiftui.datepanels`; declared in `swiftui.dates` |
| `ColorPicker`, `UIColorWell` | `swiftui.colorwells`, `uikit_wells`, their sheet `swiftui.colorpanels` |
| `LabeledContent`, `Label`, `GroupBox`, `ControlGroup` | `swiftui.labeled`, `labels`, `groupboxes`, `groups` |
| `ShareLink`, `PasteButton`, `RenameButton` | `swiftui.sharing`; the sheet with activities `uikit_activity`, the pasteboard `uikit_boards` |
| `Transferable`, `UTType` | `swift.transfer`, `swift.filetypes` |
| styles of the app's, for any control | `swiftui.styled` |
| `UISlider`, `UISwitch`, `UIProgressView`, `UIPageControl` | `uikit_control`; `UISegmentedControl`: `uikit_segments`, `UIStepper`: `uikit_stepper` |
| one control for many things (`sources:`) | `swiftui.sources` |

What other parts use of it:

- `swiftui.styled.of(env, key)` is the style in an environment, `styled.add(…)` puts what a style of the
  app's makes of a control into the tree. In there the style *around* that one counts, so a style can
  say `Label(configuration).border(.red)`. `styled.add_control(…)` does the same for a control that is one
  thing to whoever looks for it: all that the style has made of it goes by its texts.
- `layer.set_seen(l, rect)` says that only a part of a layer, or more than it, shows something: a symbol
  is smaller than its line, a button in a `ControlGroup` is as large as its cell, a circle's stroke
  reaches beyond it. `layer.seen(l)` is what the tree of a test (`semtree.blood`) and taps by name go by, as Apple's
  accessibility frames do; `layer.extent(l)` is all there is to see in a layer and what is in it.
- `swiftui.shapes.painted_in(…)`: the rectangle a gradient in a shape goes by. One that is trimmed
  counts as a whole, or every progress ring would have its colors elsewhere.
- `uikit.mask_ops` draws a picture in one color whatever it is, `uikit.image_ops` only symbols and
  templates; `symbols.said` is the name of a symbol in UIKit, `symbols.spoken` that in SwiftUI.
- What is off: `paints.accent_off(env)` is the gray of the tint and of icons, `LABEL_OFF_KEY` the color
  of a `Label`'s words in a button that is a row, which stay dark there.
- `swiftui.controls.is_enabled(env)`, `hides_labels(env)`; `plate(env)` and `radius(env, w, h)` for what is
  behind a bordered button; `press(i, on)` makes a button look pressed. `OFF_KEY` in an environment is the
  color of buttons in there that cannot be used (`AS_OTHERS`: they look like the others); `VALUE_KEY` says that a view is
  the title of a menu's button or the value in a link, where a `Label` looks another way.
- `swiftui.controls.dress(n, c, made, strong)` gives a button's label its environment; `is_default(env)`: is it
  the button that Return presses (`keyboardShortcut(.defaultAction)`)? Its letters are semibold then, unless the label
  or a style of the app's says something about them; a button that is a row or stands in a bar does not change.
- `swiftui.beside.size/arrange/place` for a control with a label in front of it; `beside.called(i, slot)` is
  the name under which it is found, also when its label is hidden or it stands in a `LabeledContent`.
  `beside.more_for_rows(env, ph)` is the odd third of a point that a menu picker asks a row for.
- `swiftui.labeled.is_grayed(env)`: is something gray only because it is a value? `without_gray(env)`
  is the environment around that.
- `uikit.looked_word(class, at, dark)`: what the app set with `UISwitch.appearance()` and its like. SwiftUI's
  controls follow it, as Apple's do because they are UIKit's.
- `panes.on(layer)` and `next(name, rect)`: layers for a drawing that is made anew every time, such as a
  month; the first piece gets the layer the first piece had last time, and so on.
- `wheels`: a cylinder with rows that a finger can throw, for whatever draws the rows. How high the rows are
  and how high the wheel is decides how far around it each is (`seen`, `turn_to_reach`, `window` take both).
  A `UIPickerView` lower than 216 points has rows of 24, unless its delegate says it; SwiftUI's stay as they are.
- `swiftui.colors.accent_in(env)` is `Color.accentColor`: what `accentColor(_:)` said, else the tint *around*
  the innermost list, page or `TabView`, which mark their insides with `swiftui.styles.hosted(env)`. A tint
  that is set in there colors controls and not that color.
- In a row of a list `.secondary` and what is below it are 50, 25 and 18 % of black or white, everywhere else
  the system's label colors; `styles.secondary_word(env)` is that color for what a control says beside its
  label. Headers, the values of `LabeledContent` and of pickers keep the label colors in rows, too.
- `swiftui.styles.is_on_material(env)`: is there a material behind this? Gray plates of buttons are white there.
- `uikit.alignment_insets(view)`: constraints and stack views line up what a view says it is, not its frame
  (`alignmentRectInsets`): a slider's 0 2 1 2, segments' 0 0 1 0, a switch's 0 0 0 2, and the app's own.
- Whoever asks the app or SwiftUI for something while the app waits, as a test does between two taps, does
  so between `sched.enter_main()` and `sched.leave_main()`: code of the app may run, and it wants a thread.
- `swiftui.colors.ground(level, env)` is `.background` on a level, 0 for a page. `swiftui.groupboxes.depth(env)` says
  in how many boxes a view is: each makes `.background` one level more. `swiftui.styles.chosen_background(env, r)` is
  what `backgroundStyle` has said instead; under a style of the app's all levels look the same.
- `swiftui.colors.in_scheme(env, dark)` is the environment of a window or sheet that is dark; `.colorScheme(…)` on a
  view changes only the colors in it, not what is the window's (materials, plates of `UIKit`).
- `swiftui.styles.Place.used_for`: in front of a material `.primary` and the levels below it look different in
  `SHAPES`, in `LETTERS` (also lines: anything stroked) and in `SYMBOLS`; a `Canvas` paints as if there were none
  (`DRAWINGS`).
- `swiftui.spacing.apart(s)` and `stacked(above, below)`: what a control asks of its neighbours in a stack that has
  other views at its ends.
- `layer.PIECE`: a layer that belongs to the layer it is in, and is freed with it. `panes` set it for what they make;
  whoever makes layers in a layer that nobody else knows sets it too, or forks grow with every page that is turned.
- `layer.set_identifier(l, name)` for the parts of a control that Apple gives an identifier (`Increment`,
  `DatePicker.NextMonth`). Scripts find a thing by its label, then by its placeholder, then by its identifier;
  a picture also by what its symbol is called ("Favorite" and `star`).
- `swiftui.nodes.borrow(object)` marks a `@State` that a closure of a view further out reads
  (`ForEach(items.indices) { items[$0] }`): a branch on its way out does not hear of its changes any more, or
  it would ask for an item that is gone.
- `swiftui.spoken.widen(l, content, r)`: for accessibility the element `l` is as large as `r`, counted from the corner
  of the layer that holds the layers of `content`. Frames there: a plain button, or one of a style of the app's, is as
  large as what there is to see of its label, any other at least as its layout; a shape as large as its path; the
  picture in the icon of a `Label` that has a background is as large as that.
- A modifier that says something of the layers in it (`accessibilityLabel`, `accessibilityIdentifier`, …) says it with
  `layer.say_over`, `pass_over` or `widen_over`, never with `set_label`: that lies over what the layer says of itself,
  which may be drawn anew without the modifier, as the modifier may without it. `layer.take_back` comes first whenever
  the modifier is drawn again (`swiftui.spoken.again`), so that it finds the layers as they are without it.
- `swiftui.spacing.Edge.symbol`: a picture in a stack is as far from what is below it as it reaches below its line
  (`symbols.less_air` takes away what grows with the letters); `spacing.NONE` where there is none.
- `accessibilityRepresentation` draws what stands for a view into a layer that is `layer.HIDDEN` and `layer.HEARD`:
  nobody sees or touches it, but the tree has it, with all names from modifiers around it. The view itself is seen and
  touched and not heard of (`swiftui.spoken.is_replaced`). A walk through layers for somebody who listens asks
  `layer.is_unspoken(l)`, one through items `swiftui.modifiers.heard_inside(i)`. One element is as large as the view,
  several stay as large as they are.
- `swiftui.screen.silence(l)` takes all names off a layer and what is in it; `cells.only_name(l)` is the name of
  the only thing in there that has one.

Rules that were measured, and that are easy to break:

- What `f.ret(…)` writes is register 0: read `f.x(0)` before, not after it.
- `state.write(object, from)` takes the value at `from`: it must not be released or destroyed after.
- In `draw` the parts of an item are not placed yet: ask `measure`, not their `X` and `Y`. In `drawn` they
  are, and the first of the item's own `LAYERS` is its layer.
- A row of a list with one control in it is called like that control; a control in a `LabeledContent` by
  both labels ("Count, Total"), a toggle the other way round.
- What a picker's value looks like: with a picture it is not said, in a link nothing of it is. A picker
  that opens a menu has a gray plate with `.bordered` whatever the tint, size and shape.
- Holding a stepper repeats after 0.5 s; holding a button does so only with `buttonRepeatBehavior(.enabled)`.
- A wheel goes on by itself only if it was faster than 230 points a second; its speed is the mean of the
  last three moves of the finger.
- Everything about a slider is at whole points, its knob as well. `UISlider`'s knob is 31 points wide, of
  which one sees 27; the slider SwiftUI shows is 4 points narrower than the `UISlider` in it.
- Segments that go by their content share the room in proportion to it, 17.6 points more for each.
- What a style of the app's puts into a box of its own is in a box, too: a `GroupBox` in it is white.
- A slider's track keeps the color it had at first when the phone turns dark.
- Dates elsewhere: a compact picker writes the date in the `.medium` style of the locale, times of 24 hours
  have digits of one width, and a week begins as in the country of the locale. `VAMP_NOW` (seconds since
  1970) sets the day, to compare with a picture of a calendar that was taken on another one.
- The page of a `.navigationLink` picker has a small title, and choosing what is chosen already stays there.

## 21. Lists, forms and scrolling

| what | where |
|---|---|
| `List`, `Form`: names, types, the styles, what a place in a list means for what is in it | `swiftui.lists` |
| the rows under each other, sections, headers that stay at the top | `swiftui.listing`; where a header has to be is arithmetic, in there too |
| one row: insets, the color behind it, lines, chevron, badge, fingers | `swiftui.cells`; what a row says about itself: `swiftui.rowtraits` |
| what is selected; edit mode; `onDelete`, `onMove`; moving by hand | `swiftui.choosing`, `swiftui.editing`, `swiftui.edits`, `swiftui.moves` |
| `swipeActions` | `swiftui.swipes` |
| `refreshable` | `swiftui.pulls` |
| `ForEach`; the inits of `List` and `OutlineGroup` that make one | `swiftui.each`, `swiftui.trees` |
| which rows are made, and how long the others are | `swiftui.rows`, `swiftui.rulers` |
| lazy stacks and grids; `Grid` | `swiftui.lazy`, `swiftui.grids` |
| `ScrollView`: names and layout; how it moves; the modifiers around it; where it stops | `swiftui.scrolls`, `swiftui.scroller`, `swiftui.surroundings`, `swiftui.targets` |
| `ScrollPosition`, `ScrollViewReader`; `scrollTransition`, `visualEffect` | `swiftui.positions`; `swiftui.visuals` |
| where the view with an id is, also in rows that nobody has seen | `swiftui.targets`, `swiftui.ids` |
| `DisclosureGroup`, `Table`, `ContentUnavailableView` | `swiftui.disclosures`, `swiftui.tables`, `swiftui.empties` |
| `Group(subviews:)` and its relatives, `containerValue`; `_VariadicView` | `swiftui.subviews`, `swiftui.variadic` |

**Long lists.** A list with 10,000 rows starts 3 ms later than one with 10, and a frame of scrolling
takes well under 1 ms whatever its length. That holds as long as nothing is done for each element:

- `ForEach` keeps the elements' ids as 64-bit keys (`swiftui.each.key`), which it works out once for each
  collection it is given, and finds again what it had by them. A row is a node only while it is in
  sight: `swiftui.each.row(n, j)` makes it, `show(n, first, last)` says which are to stay.
- A row whose modifiers are around the `ForEach` (`.onDelete`, `.padding()`) is still one row for each
  element: `add_content` hands `LAZY` through whatever wraps a view without being a container.
- `swiftui.rulers` knows how long each row is, or that nobody knows. Those count as long as the first
  ones that were measured. So the end of the content moves while rows are seen for the first time, and
  whoever scrolls corrects the offset, so that nothing jumps: `swiftui.scroller.shift`, `grow_around`.
- `swiftui.items.outgrown(i)` has everything around an item laid out again; `forget_size(i)` only
  has it measured again when somebody asks. The second is right for "the content is longer now".

What other parts use of it:

- `swiftui.lists.in_row(env)`: is the view in a row; `in_place(env, place)` an environment that says where
  it is; `leave_row(env)` that of something shown over the row. `has_header_letters`, `is_prominent` for
  text in headers; `beside_rows(env, footer)` is the environment of a header or footer.
- `swiftui.rowtraits.item_color(i)`, `swiftui.cells.words(i)` (what the row is called), `cells.pin(i, on)`.
- `swiftui.choosing.lead(n)`: a link in this list was followed; it shows its row gray until it is back.
  `choosing.leave(n)` when the screen goes.
- `swiftui.each.finish(out, type, closure, path, how)` makes a `ForEach` from Blood, as pickers and
  tables do: the closure is a function of ours with a context.
- `swiftui.scroller`: `around(i)` finds what scrolls around an item, `reveal(i, rect, outer)` shows part of
  it, `go(i, point, animation)`, `ask(n, kind, …)` for after the next layout, `covered_top(i)` for how much a
  bar hides right now, `margins(i)`. A focused field is revealed when the keyboard has come.
- `swiftui.subviews.resolve(n, c, type, at, parts)` gives an app's closure the views or sections that
  a view is made of.

Rules that were measured, and that are easy to break:

- A row is 44 points high at least, and has 11 above and below its text; but what is at most 36 high,
  such as a switch, fits into the 44. Heights are rounded up to a pixel. `defaultMinListRowHeight`
  changes the 44.
- Lines between rows begin where the row's first text begins, `alignmentGuide(.listRowSeparatorLeading)`
  moves them. Grouped lists have none above the first and below the last row of a section.
- What a view says to its container (tag, badge, insets, background, container values) counts more than
  what its section or a group around it says; among modifiers on one view the inner one.
- A glide of speed v ends 0.4995 v further on, losing 0.2% each millisecond (1% with `.fast`). What has
  a goal (`viewAligned`, a large title that must not stop halfway) gets there as if thrown just so.
  How fast a finger was that has gone up is `scrolling.finger_speed`.
- Paging turns the page if the finger was faster than 200 points a second, whatever the distance.
- `scrollTo(id)` without an anchor moves as little as possible. An anchor means the part of the view that
  bars do not cover; and a large title is out of the way by then.
- An id on a section, its header or its footer means the first row of the section in a list, below a
  header that stays at the top; in stacks and grids it is the first view, the header. Ids that are
  written with `.id(…)` in rows nobody has seen are found: `swiftui.ids` looks at the types first and
  makes only views that can have one.
- A list goes to a row as a UIKit scroll view does, half a cosine wave of 0.3 s, whatever animation the
  app asks for (`swiftui.motion.across_list`). Lists and forms do not hear `scrollPosition` at all and
  never tell it anything; `ScrollViewReader` is for them.
- A position that is there before the scroll view is: only lazy stacks and grids start there. The place
  is worked out without what bars cover, then the bar at the top moves it.
- A list that is dragged past the place where the large title is gone is put on exactly that place for
  one step, and goes on from there.
- Phases: the modifiers farthest out hear of a new phase first. A jump ends in `idle` without
  `animating` before it. A `List` without a style tells nothing but the first `idle`; with a style, and
  as a `Form`, it tells them all.
- `onScrollGeometryChange` hears of zeros first (in a list or on a page of a stack), then a scroll view
  of its size without insets, then of everything. The `containerSize` of a scroll view is what is
  between its insets, that of a list is all of it.
- A row that is moved by hand gets the place of the row the finger is on (not of the one its own middle
  is on). Over a row of another section, or one with `moveDisabled`, it goes back to its own.
- A `ScrollView` in a row is no longer in the row: links in it have no chevron and the tint, buttons in
  it are single buttons.
- An action of `swipeActions` happens by itself once the finger has gone 0.59 of the row's width from
  where it came down. A destructive one, such as the `Delete` of `onDelete`, also waits until the
  finger is 49 points from the other side of the list. In edit mode the red circle only shows the
  button.
- Rows of plain and inset lists have the background of the screen behind them, and what `.background`
  puts behind a list shows through. Grouped lists are gray, but white while they have no row at all.
- Coming back to a list, the row that was followed fades from gray; it is not selected.

## 22. Symbols

`Image(systemName:)`, `UIImage(systemName:)` and `Label(_:systemImage:)` know 6,147 names, all the names we
found on OS 18.6. Every one is measured and drawn: 2,424 have a drawing (or share one), 3,723 are
made of those. The drawings are ours: they suggest what the name says, and nothing in them is traced
from Apple's or compared with their outlines. Measured are only frames, the edges of the ink and of each
level, how much of it is covered, colors, steps and labels.

| what | where |
|---|---|
| sizes, drawing, colors, weights | `symbols` |
| the rules that make a name of others | `symbol_making` (the same namespace) |
| drawings, and names for the same one | `ART`, `SAME` in `symbol_art`; how one is written stands above them |
| frames and edges | `SIZES` in `symbol_sizes` |
| what VoiceOver says | `SAID` in `symbol_names` |
| symbols that move | `swiftui.symbol_effects` |
| UIKit's images of symbols, configurations | `uikit_symbols` |

What to call:

- `symbols.measure(name, size, weight, scale)` is the frame with the baseline, exact to the pixel in text
  of 17 points and within one elsewhere. `symbols.Drawn { name, size, … }.ops(…)` are the drawing
  operations, `.parts(…)` the same one part at a time, for what moves by itself or shows a value.
- `symbols.exists(name)`: is there such a symbol? For an unknown name, as on a phone, `UIImage(systemName:)`
  is `nil`, an `Image` is empty and takes no room but the space beside it in a `Label`, and the program
  says `No symbol named 'x' found in system symbol set` once.
- `symbols.variant(name, fill, …)` is what `symbolVariant` makes of a name, `symbols.said(name)` what
  UIKit and all menus call it, `symbols.spoken(name)` what SwiftUI does. 997 have a name of their own;
  the others are called what they are (`leaf`, `iphone.gen3`).

**A new drawing** is a row in `ART`, such as `("trash", "s M 4 6 L 20 6 …")`: words for how something is
drawn, then outlines, in a box of 24 by 24 that is then fitted into the measured edges. Other symbols can
be parts of it. Filled, circled, slashed and badged ones and those with a half filled come by
themselves; look at how they come out before you draw one by itself. A symbol added after OS 18.6 needs
a row in `SIZES` first, from a probe on the Mac that draws `UIImage(systemName:)` at 100 points.

**Looking at them** needs no app:

    blood build symbols.tool.main -o build/symbols
    build/symbols sheet OUT.png 'trash*' folder.badge.plus     # a picture with their names
    build/symbols sheet OUT.png 900 fading @names.txt          # heavy, by levels, names from a file
    build/symbols twins 'arrow*'                               # which look the same
    build/symbols steps 'wifi*'                                # which show a value, in how many steps
    build/symbols count

`flat` is one color, `fading` hierarchical, `layers` a palette and `own` multicolor. Look at 100 and 900 as
well as 400. The tests check that each of the 1,848 names apps use most is drawn and measured, and that no
two symbols look the same unless they are the same thing.

What was measured, and is easy to break:

- Lines grow with the weight, but not into each other: `heavier` measures how far each is from its
  neighbours and from itself, and gives it as much as there is room. So a heavy bar code still has bars,
  the "!" in a badge its point and a hand its finger. Lines that meet get at least 40 % of the growth.
- What stands in a circle is as large as it is by what it is (`INNER_SIZES`): letters, signs and
  arrows differ. Its lines are thinner than those of the same symbol alone.
- Which level a part has is measured for each symbol; a filled one can have others than its outline
  (`@1` at the end of its size).
- A value from 0 to 1 lights the steps up to it: of three, the first at anything above 0, the second above
  a third. 258 names show one. What is crossed out shows none, nor does a badge but `wifi` and
  `waveform`.
- Colors of their own: `heart` and all that is made of it are red (`OWN`), but some are not, and those are
  there with `tint`. A badge has its color on whatever it is.
- UIKit's image of a symbol with something that hangs over is wider than SwiftUI's frame of it.

## 23. Right to left

A screen is read from the right if the environment says so, or everywhere if the app was started that way: in a
language such as Arabic, or with `-NSForceRightToLeftWritingDirection YES`, as Apple's own tests do.

Every view still arranges what is in it as if one read from the left. Only where something gets its place it is
moved to the other side of what it is in: views in `swiftui.layout.place`, layers in `swiftui.screen`, fingers in
`swiftui.touch`. So no stack, list or bar knows about it, and a screen read from the left pays with one look at a
word. `Into.aside` is how far the place in the mirror is from the one the view believes in.

What is drawn follows Apple's, which was measured with `RtlViews` and `RtlKit`:

| turns around | stays |
|---|---|
| paths and the app's shapes, unless `layoutDirectionBehavior` is `.fixed` | circles, rectangles, `Canvas`, gradients |
| angles, anchors and `transformEffect` | pictures, unless `flipsForRightToLeftLayoutDirection` |
| 802 symbols (`symbol_turns.blood`): `.forward`, lists, speakers | `chevron.right`, `arrow.left`, `text.alignleft` |
| charts, but not their letters | what a custom `Layout` does: it is told the direction |

In UIKit each view has its own direction (`flows_left`), which `semanticContentAttribute` can force. Its parts go
through `on_side`; collection layouts turn their finished plan around (`turn_plan`) if they say that they flip.

# Swift Charts

A `Chart` is a view like any other (see [SWIFTUI.md](SWIFTUI.md)): it has a node, an item, a size, and it
draws with the same paths, texts and layers. What is special is what is in its braces. That is not
views but *content*, and content is only a description until the chart knows how large it is.

Charts is three parts that wake when an app links the framework: `api.CHARTS` (marks, values, scales of
looks), `CHART_AXES` (the modifiers of views, axes, the proxy) and `CHART_PLOTS` (plots of whole columns
and functions). An app without charts has none of its types, tables or memory.

## From the app's words to a picture

```
Chart { BarMark(…).foregroundStyle(…) }.chartXAxis { … }
   records            settings in the environment
      |                         |
charts_content    goes through the content, runs the closures: a list of marks, a list of looks
charts_data       stacks bars and areas, finds which way they go, the domains of x and y
charts_looks      which color, symbol, line, size goes with which value
charts_axis       rounds the domains, chooses ticks, writes labels
charts_legend     entries
charts_layout     how much room labels, legend, titles take; the plot is what is left
charts_notes      annotations; if one would reach out of the plot, the domain grows, once
charts_drawing    every mark as an outline, those of one color in one path
charts_telling    what assistive tools and scripts find
charts_scene      all of that in the app's memory, for the views, the proxy, and the next time
```

- **Records** (`charts_records.blood`). Apple's structs for marks and modifiers keep to themselves what is
  in them, so ours are one word each, a reference to a record: what it is, a few words, and what it
  owns. `charts_marks.blood` has the slots of a mark, `charts_settings.blood` those of a setting.
- **Values** (`charts_values.blood`). Whatever the app plots comes down to a number, a moment or a word.
  A date with a unit is a *bin*, from the beginning of the unit to its end.
- **A look** is all that modifiers have said about a mark. Marks inside the same modifier share one.
- **The scene** (`charts_scene.blood`) is one block that a chart's item owns. Nothing about a chart is kept
  in Blood values, so a fork has it, too. A chart is laid out again only if its size, its content or a
  setting is another one.

### Views

The chart's node has its parts in slots (`charts_layout.blood`): the drawing of the axes, the plot with the
marks, a scroll view, the legend, titles, backgrounds, overlays, annotations. A tick label that is a
`Text` is no view: charts have hundreds of them, so they are written straight into the drawing. Only a
label that is something else gets a node.

The plot is a view of its own (`ChartPlotContent`) because an app may put its own around it
(`chartPlotStyle`), and so is an axis with a style (`chartXAxisStyle`) and a layer of marks with one
(`compositingLayer(style:)`). Each has the number of the drawing it shows.

### Scrolling, touching, selecting

A chart that scrolls has a real `ScrollView` over its plot (`charts_scrolling.blood`). In it is the *board*,
as large as the whole domain, with the marks and whatever moves with them. `charts_touch.blood` is a
gesture on a view over the plot; `charts_selection.blood` turns places into values for the bindings.

### Animation

A drawing remembers which of its commands belongs to what: this bar, that line, the label at 50
(`charts_pieces.blood`). When the data changes inside `withAnimation`, the drawings before and after are put
into the same order, and `swiftui.changes` draws what lies between. Marks are matched by their identity
in `ForEach`, bars by their category.

### What is told

`charts_telling.blood` makes the elements that VoiceOver finds on Apple's phone and scripts find here:
one for each category, or for each of about ten parts of a domain of numbers or dates, with a label
such as `0 to 2` and a value such as `3 to 5, 2 values`. So a script can `tap Mon`, and it can say
where Apple's phone finds something: `at 16,96.3 2 Mon`. Tick labels are not told, there or here.

## Rules that were measured

Apple says nowhere how a chart chooses its ticks or how wide things are. These come from probes, and the
tests in `charts_tests.blood` and `fixtures/swift/Cha*` keep them:

- The step of an axis is the one of 1, 2, 5 times a power of ten (and 25, 250, … ) whose number of ticks,
  after rounding the domain, is closest to 4; of two, the smaller. Whole numbers have no step below 1.
- Dates have a list of steps (`charts.dates.STEPS`). A label has the day or the year only if that is not
  the same for all ticks; the last tick does not count.
- A label the chart writes itself has the room up to the next tick; the last one ends with the plot. What
  does not fit is cut with "…", and if not even that fits the text is clipped. A label the app writes
  (`AxisValueLabel("…")`) may lie over its neighbour and is cut only at the end of the plot. Centered
  ones stay inside the plot by the same amount on both sides. With `.greedy` a label that would touch one
  with more priority is left out (`Axis.make_room` in `charts_axis.blood`).
- A legend is a grid: the first row takes as many entries as fit, the columns are as wide as their widest
  entry. Sizes, symbols and lines that go with a value have entries as colors do.
- A function is sampled about once for a point, more closely where it bends, and broken where it jumps or
  has a pole (`split` in `charts_plots.blood`).
- A bar takes 70 % of its band, a bar at a number is 8 points wide, a line 2. Symbols have the area of a
  circle that is as large as the app says. The end of a stack is round by 2 points, the rest is not.
- A `RuleMark`, a line and the numbers at an axis never take the style around the chart in the same way:
  marks without a style are blue or in that style, axes always gray.
- Where nobody says how much of the domain is seen, a chart that scrolls shows a third of it.

### What a chart sounds like

`accessibilityChartDescriptor(_:)` and the framework Accessibility behind it (`kit_accessibility.blood`:
`AXChartDescriptor`, its axes, series and points, `AXCustomContent`, `AccessibilityNotification`,
`AccessibilitySettings`, `AXNameFromColor`) are there as objects that keep what they are given. Nobody
asks for a descriptor, as on Apple's phone while VoiceOver is off: `makeChartDescriptor` is not called.
UIKit's own side of it (`UIAccessibility.isReduceMotionEnabled`, `post(notification:argument:)`, traits,
`UIAccessibilityElement`, custom actions and rotors) is `kit_spoken.blood`.

## Adding to it

- **A modifier of marks**: a row in `charts_names.blood` with a `.Change(…)`, how its arguments are read in
  `charts.marks.add`, a field in `charts.content.Look`, and then whoever draws or measures it.
- **A modifier of views**: a row in the second table (`VIEWS`), a kind in `charts_settings.blood`, and
  `s.first(kind, axis)` or `s.each(…)` where it matters. The closest setting counts.
- **A mark or an initialiser**: `charts.marks.make` with a string that has one letter for each argument.
- **Something at an axis**: `charts_axes.blood` makes parts from what an app's closure returned,
  `charts_axis.blood` places and draws them.
- An app's own symbols, content, plottable types and scroll behaviours work through the protocols that
  `charts.blood` declares; nothing has to be added for them.

`build/bloody missing APP.app` says which functions an app wants that are not there.

## How fast it is

A chart of a thousand marks is laid out and drawn in 0.5 to 4 ms on a fast core of this machine: about 0.5
for a function or a `PointPlot`, 1 to 2 for points or a line, 3 to 4 if color, symbol and size of each
point depend on data. Most of that is the app's own closure making marks. A chart whose data has not
changed costs nothing.

## What is not there

- Charts from right to left. Apple mirrors all of a chart in such an environment; SwiftUI here does not
  mirror anything yet.
- `Chart3D` and `SurfacePlot`, which came with iOS 26.
- `compositingLayer(style:)` inside another layer: it is drawn without the style (and reported).
- A label of an axis that is a view, not a text, does not take part in `chartXAxisStyle`.
- The elements that are told for functions (`LinePlot(x:y:) { x in … }`) have Apple's names and places, but
  other numbers of samples and other extremes: Apple's samples are not evenly spaced.
- Annotations widen a scale that has `plotDimension(padding:)` by up to a point less than Apple's.

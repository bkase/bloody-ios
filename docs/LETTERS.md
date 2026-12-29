# Letters and words

Every framework here measures and draws text with the same few files. This says how they work, how to
add to them, how to measure Apple's again, and what is not there.

## Two rules

1. **Widths are Apple's, letters are ours.** An app is laid out around the letters of an iPhone, which we do
   not have. So everything that layout asks for (how wide a letter is, how far it reaches up and down, how far
   lines are apart) is a table of numbers that probes printed on Apple's simulator. The renderer then puts
   letters of free fonts into the room Apple's would have had. Every line breaks where it does on an iPhone.
2. **A font is a number.** All that text knows of its font is a size and a `u32`. It travels in
   `draw.Op.Text`, in the `F_NUMBER` of a `UIFont`, in SwiftUI's `Font`. Who has a number needs nothing else.

## The number of a font

| Number | Letters | File |
|---|---|---|
| 1 … 999 | the system's in this weight | `draw/src/lettering.blood` |
| + 1000, + 2000 · design, + 8000, + 16000 · percent, + 16,000,000 · caps | slanted; serif, rounded, monospaced; digits of one width; `Font.Width`; small capitals | the same: `draw.lettering(n)` and `Lettering.number()` |
| `0x4000_0000` + … | one of the 88 families every iPhone has (Georgia, Menlo …) in one of their styles | `draw/src/families.blood` |
| bit 31 | a font the app brought, with the place of its axes and its features | `sim/src/faces.blood` |

`sim/src/typeset.blood` answers for all three: `width`, `heights`, `breaks`, `heaviness`, `advances`.
SwiftUI's fonts (`swiftui_fonts.blood`) and `UIFont` (`uikit_fonts.blood`, also `CTFont` and `CGFont`) only
decide which size and number something means.

## The system's letters

- `draw/src/measured.blood` has the widths of 1,465 characters in eight sheets (upright, slanted, rounded,
  serif, serif slanted, compressed, condensed, expanded), each at up to four sizes and three weights, and
  the pairs that stand closer. `draw.Pen` (`measures.blood`) mixes the corners around a size and a weight, and adds
  the spacing of the size. A width costs about 20 ns.
- `families_measured.blood` has the same for the named fonts: names, heights, widths and pairs.
- The drawn letters come from the files in `fonts/`, each beside its licence (OFL): Inter, Source Serif 4,
  Geist Mono, Noto Color Emoji. Only who draws opens them. Rounded letters are Inter with round ends
  (`cuts.blood`), named fonts are the most alike of these, wider or narrower.
- `strokes.blood` says how heavy ours are drawn, so that their strokes are as thick as Apple's.
- The text styles and the twelve sizes of Dynamic Type are in `swiftui_fonts.blood` (`size_of`, `line_of`).
  `typeset.text_size()` is the size the phone has; `nav.text_size("accessibility1")` in a test changes it while
  the app runs: views, traits and observers of UIKit hear of it, and SwiftUI begins with it.

## Fonts of the app

`faces.blood` finds the files that `UIAppFonts` names when text first asks for a font by name, and takes
what `CTFontManagerRegister…` and `CGFont` bring. A *face* is one style of a file (a variable font has one for each it names); a *setting* is a
face with axes, features and slant, and its number is what text gets. Settings are kept once and for all.

`draw/src/sfnt.blood` reads TrueType and OpenType, alone or in a collection, `cff.blood` outlines of
PostScript kind, `shaping.blood` applies `GSUB`, `GPOS` and `kern`. **No number in a file is trusted**: every read is checked,
loops end, nested rules and glyphs have limits. `broken_tests.blood` damages fonts in thousands of ways; a new table
needs its place there. An app without fonts pays nothing: none of this wakes before a name is not the system's.

## Other scripts

Fonts for Chinese or Hindi are larger than this whole program, so **none comes with it. We use the free ones
of the machine that draws** (Noto, DejaVu, Lohit, TLWG: `SCRIPTS` in `draw/src/scripts.blood`); without one, a
soft square stands for each letter. The layout does not depend on that: `foreign.blood` has Apple's widths for these letters by
size, weight and neighbours (Arabic letters are narrower where they join, marks have no room, letters of India lose their
stem before another). `rightward.blood` joins Arabic letters and orders text that runs to the left.

`syllables.blood` puts the letters of nine Indian scripts into the order in which fonts want them and lets the font's
own rules join them.

Whoever draws asks `Renderer.wanted()` after drawing, reads those files (`fonts.blood`) and draws again. The files stay
in the renderer, so this happens once for each script. The web page fetches them as `fonts/script-N` from the server.

## Setting text

| Who | File | |
|---|---|---|
| SwiftUI `Text` | `swiftui_typography`, `swiftui_lines`, `swiftui_written` | resolves a `Text` in its environment, breaks it, draws it |
| `TextRenderer`, `Text.Layout` | `swiftui_renderer` | lines, runs and slices as objects of the app |
| UIKit, TextKit, Core Text | `uikit_rich` | `rich_read`, `rich_set`, `rich_ops`: one engine for labels, text views, `NSAttributedString.draw`, `CTFrame`, `NSLayoutManager` |
| lines under and through | `underlines` | gaps around descenders, patterns, thickness |
| shapes to flow around | `holes` | exclusion paths |

A text is laid out again whenever somebody asks: nothing of a layout stays in memory but the string.

## Words

- **Tables**: `swift_localized`, `swift_words`, `fnd_table`: `Localizable.strings`, `.stringsdict`, compiled catalogs, their plural
  rules, the language of the phone, of `.locale` and of a resource. The first language of the app that the phone knows
  wins, then the development language.
- **Attributed strings**: `swift_attributed` (runs, scopes, indices), `swift_marked` (Markdown), `fnd_rich`
  (Objective-C's), `documents*` (HTML and RTF, both ways).
- **Formats**: `swift_formats`, `swift_moments` and what they stand on in Foundation: `fnd_figures`, `fnd_phrases`.
- **Texts that run**: `swiftui_timed` for `Text(date, style:)`, `Text(timerInterval:)` and `Text(.now, format:)`. A
  text says when it will be another (`swift_discrete` finds that out for any format), and nothing happens before.

## Measuring again

The probes are in `fixtures/swift/Let*.swift`; they print, and Apple's answers are their `.expected` files.

| To change | Probe | Goes to |
|---|---|---|
| widths, heights of the system's letters | `LetGalA` compares every design, weight, style and size | `draw/src/measured.blood`, `measures.blood` |
| strokes | `LetInkB`, a picture | `draw/src/strokes.blood` |
| named fonts | `LetNamedB` | `draw/src/families_measured.blood` |
| other scripts | `LetScript` | `draw/src/foreign.blood`, `foreign_measured.blood` |
| lines under text | `LetUnder`, a picture | `sim/src/underlines.blood` |
| fonts of strangers | `LetGuestA` | nothing: they are measured from the file |

To add a design: a sheet in `measured.blood`, a number in `lettering.blood`, a file or a way to draw it in `cuts.blood`,
strokes in `strokes.blood`. To add an attribute: a row in `rich_read` and in `RichLook`, and what it does in
`rich_set` or `rich_ops`; for SwiftUI in `swiftui_written`.

`build/draw letters OUT.png 28 "Text"` shows a text in every design and weight on a gray box as wide as Apple's.

## What is not there

- Letters differ from Apple's in shape everywhere, and in strokes most for New York's heaviest weights (a sixth
  thinner) and heavy compressed ones. Ligatures of named fonts are ignored; pairs with dashes are unmeasured there.
- Khmer, Burmese, Sinhala and Tibetan letters stand beside each other instead of joining, and the few signs of
  Bengali that lie under others stay beside them. Carets and selections in text that runs to the left are where they would be in Latin.
- Justified lines are widened, never squeezed. Hyphenation is accepted and does nothing.
- `CTFrame` in other paths than rectangles uses the box around them. Text around shapes can be 2.5 points off for ovals.
- HTML: no pictures, tables become lines. RTF: tables become lines, no pictures; RTFD is not read.
- Words of durations and relative times are English in every language, and digits are always 0 to 9.
- A string has at most four attributes of the app's own in one place.
- `typesettingLanguage`, the modifiers for spoken text, `UILabel.baselineAdjustment` and vibrancy are kept
  without effect.

# Changelog

## 1.12.0

Picks up the 1.12.0 fixes across the set: checked against Lexical 0.54,
compact JSON read, the table, code and quote fields Lexical web writes kept,
node state kept through edits, text typed where the caret is placed takes
its format, and CommonMark-conformant Markdown. See each package's
changelog.

In this package:

* A list nested the way Lexical web nests it — the nested list in an item of
  its own — is indented. It used to sit level with its parent list.
* Table header cells are shaded and their text is bold, as on Lexical web,
  and a cell's `backgroundColor` is painted.
* The example has a Samples menu with one document per package, an HTML
  tab, and two editors kept in step by `lexical_collab`.

## 1.11.2

Requires `lexical_flutter` 1.11.2, which stops keys typed outside the editor on
the web from landing in it, keeps a caption's paste in the caption, and ends the
editor's claim on parked keys as soon as focus moves on. Its changelog has the
details.

## 1.11.1

Requires `lexical_flutter` 1.11.1, which makes emoji from Raycast and other
launchers, from the browser's paste and from the web's fallback font arrive in
the editor. Its changelog has the details.

## 1.11.0

Requires `lexical_core`, `lexical_flutter`, `lexical_image` and
`lexical_layout` 1.11.0.

**Column layouts.** `lexicalNodes` includes `layoutNodes`, `registerLexical`
registers `registerLayout`, and `defaultLexicalTheme` draws a
`layout-container` as columns (`layoutBlockLayouts`): widths from its
`templateColumns`, no gap, columns stretched to the height of the row, and the
columns stacked when the width is below the sum of their fixed `px` tracks.
Enter, backspace, typing and the arrow keys work inside a column as they do in
a table cell.

A container whose block style carries `--stack-below:<N>px` also stacks
when the whole document is narrower than `N` pixels — a media query, so a
half-width row of icons in a 640-pixel canvas stays a row on a desktop; without it a row of percentage or fraction columns never
stacks, so a row of icons stays a row on a phone.

Together with the block and text styles of `lexical_flutter`, a mail rebuilt
as a document — a centred 600-pixel canvas, a coloured header, image and text
columns, a button — is drawn at its original geometry and stays editable.

## 1.10.0

**A check-list box can be found on the page.** The empty box was rimmed in
`LexicalPalette.border`, the divider colour, which is faint by design: about
1.3:1 on white with the stock palette, and less in most host themes. A box is
a control and owes 3:1 to the page (WCAG 1.4.11), so it is now rimmed in
`muted`, the colour the other list markers already use.

**The tick has a colour of its own.** It was drawn in `surface`, the fill
behind code, which in the stock palettes is nearly transparent. The new
`LexicalPalette.onAccent` is the ink drawn on an `accent` fill: white in the
light palette, near-black in the dark one. A host whose accent is pale sets
it to a dark ink.

## 1.9.2

Requires `lexical_core` 1.9.2 and `lexical_flutter` 1.9.2. Between them they
fix typing that stopped in Safari after a click into the text, an editor that
dropped every keystroke when it was focused without a caret, the iOS keyboard
trackpad that never moved the caret, and a failed update that threw away the
edit after it. Their changelogs have the details.

## 1.9.1

**List markers sit on the line, not above it.** A bullet, a number and a tick
box were each aligned by a different rule, so a document that mixed the three
stepped up and down as the reader went through it — and all three read as
floating over their text rather than level with it. They now share one column
and one target: the middle of the line box, which is what the caret spans and
therefore the height everything else is compared against.

The number is the exception that needed measuring rather than deriving. A
digit's ink does not fill its box, and no metric the framework exposes says
where inside the box it lands, so its centre is a calibrated fraction of the em
above the baseline — see `_digitInkAboveBaseline` for the measurement and why it
is not a formula.

Fixes the three marker kinds indenting their text differently, which left a
mixed list with a ragged left edge.

## 1.9.0

**Tick boxes tick.** The box in front of a check-list item was painted and never
wired to anything — `toggleChecked` existed on the node and no gesture reached
it, so a checklist could be written but never checked off. It now toggles on the
pointer rather than through a recognizer, so it answers immediately instead of
waiting out the editable's tap series.

**Tick boxes are visible.** An unticked box had no fill at all: a hairline
rectangle the reader had to hunt for on a light page. It now carries a tinted
fill and a fuller border, and announces itself through `Semantics` as a control
with a state rather than as decoration.

Fixes the tick itself being drawn in hard-coded white regardless of the palette,
which put an invisible mark on any palette with a pale accent.

**New:** `checkboxKey(NodeKey)` — the key of one item's tick box, so a host can
find one among many without depending on the private widget that draws it.

**New:** `LexicalEditorField.onContextMenu`, forwarded to the editable.

## 1.7.4

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.3

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.2

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.1

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_link` for what changed.

## 1.7.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` and
`lexical_flutter` for what changed.

## 1.6.1

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` for what changed.

## 1.6.0

**`lexicalDecoratorBuilders(imagePlaceholderBuilder:)`** forwards to the image
builder. A stand-in that cannot say *which* image failed, or offer to try
again, leaves a grey box and no way forward — and the bundle was the one path
that could not replace it.

## 1.5.0

**`lexicalDecoratorBuilders(imageStyle:)`** forwards a `LexicalImageStyle`, so
a bundled editor can draw the image's selection chrome in its own accent
instead of the built-in blue.

## 1.4.0

**`LexicalMentions.surfaceBuilder`** forwards to `MentionScope`, so a bundle
user can give the typeahead its own material rather than the box a
`Decoration` allows.

## 1.3.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.2.0

- `LexicalHorizontalRuleView` and `horizontalRuleDecoratorBuilders()`, for the
  `HorizontalRuleNode` new in `lexical_rich_text` 1.2.0. Included in
  `lexicalDecoratorBuilders`, so a bundled editor draws a rule rather than the
  text stand-in a decorator without a builder falls back to. Its colour comes
  from the surrounding text style, so it follows a light or dark document
  without being configured.

## 1.1.0

- `LexicalEditorField.mentions`: the `@` typeahead, given a source. Mentions
  are the one feature that cannot have a default — only the application knows
  who can be mentioned — which is why there is no `registerMention` beside
  `registerTable`.
- Selected table cells are tinted. Selecting cells and merging them are the
  same rectangle, and a user who cannot see it is guessing.

## 1.0.0

First stable release; semantic versioning applies from here.
The batteries-included editor: every node type, the default theme, history and
smart-link interaction in one widget. `registerLexical` now also registers link and
mark behaviour; `editableKey` hands over the selection geometry a floating
toolbar needs, and `contextMenuBuilder` can suppress the platform's own
selection menu for an application that draws its own.

The entries below record how it got here.

## 0.1.0-dev.2

Seeding an empty document waits for the end of the frame, so a listener that
rebuilds is not asked to rebuild during a build.

`LexicalEditorField.interaction` forwards hover and tap, and
`interactiveNodeTypes` names every type in the bundle that can point
somewhere — link, autolink, mention, hashtag.

## 0.1.0-dev.1

First development release.

### Added

- `createLexicalEditor` and `lexicalNodes`: every node type in this family,
  registered together.
- `registerLexical`: rich text, lists, code and history, in the order their
  command priorities require.
- `defaultLexicalTheme` and `LexicalPalette`, presenting every registered type
  — heading scale by level, quote bars, code backgrounds, bullets, numbers and
  checkboxes, table grids, link and mention styling.
- `LexicalEditorField`, the one-widget arrangement of all of it.

# Changelog

## 1.12.2

**Typing works on the web with semantics on.** Once a screen reader, or the
page's own accessibility switch, turns semantics on before a page's first text
input, the web engine edits only through the focused semantics node that is a
text field. The editor did not report itself as one, so it got no input
element and every key typed into it was lost. `LexicalEditable` is now a
multiline text field to assistive technology, read-only when the editor is,
as `EditableText` is.

**Letters typed there arrive.** On that path the engine listens to the field's
input events but not to `beforeinput`, where every delta starts, so each
keystroke came through as an empty non-text delta and was dropped. On the web
with semantics on the input connection now asks for whole values instead, and
turns each one into the single edit it differs by. Bold, links and mentions
around the caret are kept, and a letter typed next to the same letter lands
where it was typed.

## 1.12.1

* A tap on the right half of a token drawn by a `tokenBuilders` widget — a
  mention shown as a chip, say — reports the token to
  `LexicalInteraction.onTap` again. On Flutter 3.50 it reported the text after
  it, so the tap did nothing.

## 1.12.0

**Typing where you tap matches the text around it.** A tap, drag, arrow key
or input method move into bold text left the caret's format empty, so the
next letter came out plain. The selection now takes the format and style of
where it lands, as Lexical does on every browser `selectionchange`. A format
chosen at the caret is still kept for the next letter.

## 1.11.2

**Keys typed outside the editor stay outside it.** 1.11.1 took a key that
arrived while focus was parked on the root scope, whatever had parked it. On
the web the view loses focus whenever DOM focus moves to an element outside it —
an input in the host page, a password manager — and the engine still hears every
key typed there. The first one, Backspace and Enter included, went to the
editor, which then took focus, so the keys after it landed in the document.
Parked keys are now only taken when the application went inactive, and never on
the web.

**A caption keeps its own paste.** A field inside the document, such as an image
caption, no longer has a launcher's paste land in the body: only the editor's
own primary focus is parked for.

**The claim ends when focus moves on.** Focus landing on any other node while
the app is inactive, or a resume on which the framework does not hand focus
back, ends the editor's claim on parked keys; disposing the editor ends it too.
A parked key now only pulls focus in when the editor takes it — Escape or a bare
modifier no longer does.

`browserPastesNatively` becomes `debugBrowserPastesNativelyOverride`, honoured
in debug builds only.

## 1.11.1

**Emoji from Raycast and other launchers arrive.** A launcher's paste — Raycast's
emoji picker, Alfred, a clipboard manager — writes to the pasteboard and posts
⌘V straight into the front app. On macOS that key-down landed while the
framework still had focus parked from the launcher's panel, and it carried only
the side-less command flag, which the engine does not turn into a ⌘ key for
`HardwareKeyboard`. Either was enough to drop the paste. The editor now takes a
key that arrives before focus is back, and reads ⌘ off the event itself.

**⌘V on the web is the browser's paste.** Reading the clipboard from script
needs a permission prompt in Chrome and a "Paste" bubble per paste in Safari,
and a refused prompt pasted nothing. The key is now left to the browser, whose
paste needs neither and arrives as an insertion delta. A `pasteCommand` handler
still runs first; the context menu keeps reading the clipboard.

**Emoji are drawn once their font has loaded.** On the web the engine fetches a
fallback font for emoji on first use. A block never relaid its text when the
font arrived, so emoji stayed missing-glyph boxes.

**The input window keeps surrogate pairs whole.** In a block longer than twice
the window radius an edge of the slice handed to the platform could split an
emoji, and the platform's deltas were then dropped as stale.

## 1.11.0

Requires `lexical_core` 1.11.0.

**A block draws its own box.** Any element with a block style gets its fill,
border, corner radius and padding, its `width` or `max-width` (never wider
than the space it is given), centring through `auto` margins, and its top and
bottom margins, which replace the theme's spacing. A `width:fit-content` block
is as wide as its content — a mail's button — and is centred by `auto`
margins or by a `center` format, its own or its parent's. Its `color` becomes
the default text colour for everything inside it, nested blocks included. The
mapping is `blockCssDecoration` and `blockCssPadding`.

**The text properties mails use.** `defaultCssStyleResolver` adds
`line-height`, `letter-spacing`, `font-style` and `text-decoration-line`;
`text-transform` changes the drawn text through the same path as the case
format bits (`cssTextTransformFormat`). Generic font families map to faces the
platforms have (`resolveCssFontFamily`). Colours now include the CSS named
colours and `transparent` — `parseCssColor` reads through `lexical_core`. A
style string longer than 2048 characters is ignored.

**`LexicalGrid` takes column widths.** `columnWidths` answers the widths for
the space available, or `null` to stack the children one per row, which is
how a layout too narrow for its fixed columns reflows.

**A grid row grows when a cell does.** Cells were laid out with tight
constraints, which made each one a relayout boundary: an image that decoded
after the first layout, or any content that grew later, relaid its cell alone,
the row kept its old height, and the content ran out of the cell over the
blocks below — and off the end of the document. Cells now report their size
to the grid. Tables had the same fault.

**`LexicalViewport`** publishes the width of the whole document, for a block
deep in a layout whose decision is about the screen rather than its own
width — a mail's media query. `LexicalDocument` provides it.

**An empty block is one line of its caret style**, so an empty paragraph
whose text style says `font-size:1px` is a one-pixel line.

## 1.9.2

**Typing no longer stops in Safari after a click into the text.** The editor
never told the platform where it was. On the web the engine places its hidden
input element over the field it has been told about, and told nothing it left
the element in the corner of the page. A click on the text then reached the
page instead of the element, and the element lost focus. Chrome and Firefox
take focus back; Safari deliberately does not, and reports the whole view as
unfocused. The editor either lost focus or kept it with nothing left to receive
characters, and typing stopped until the page was reloaded, while backspace,
which the editor handles itself, went on working. The editable now reports its
size and position before the input is shown and after every frame in which it
moved, as `EditableText` does.

**A connection the platform closes is closed for the framework too.**
`connectionClosed` dropped the connection without telling the framework, which
went on treating the editor as attached, and the editor kept focus it could do
nothing with. It now reports the close and gives up focus, as `EditableText`
does, so the next tap opens a fresh connection. The web engine closes the
connection when the page loses focus to something outside it.

**Focus without a caret puts one at the end of the document.** An autofocused
editor, or one a host's own button handed focus back to, had no selection, so
every keystroke was dropped by an editor that looked ready for it. Upstream's
`editor.focus()` makes the same choice.

**The keyboard trackpad moves the caret.** Holding the space bar on iOS turns
the keyboard into a trackpad, and `updateFloatingCursor` was empty, so the
caret never moved. It now follows the drag along the line and across blocks,
stays lit while it is steered, and leaves a selection made with two fingers to
the platform, which extends it itself.

**The caret rectangle is reported in the editor's own coordinates.** It was
local to its block, which put the macOS accent menu and the candidate list of
an input method a block off once the editor's position was being reported.

New on `LexicalInput`: `editableGeometry`, `updateEditableGeometry`,
`onConnectionClosed` and `onFloatingCursor`.

## 1.9.0

**A tap puts the caret down on the frame it happened, not 300ms later.** A
`TapGestureRecognizer` does not win the gesture arena while a
`DoubleTapGestureRecognizer` is in it with them — the second tap might still be
coming — so every tap into a document waited out the double-tap deadline before
the caret moved. Measured on an empty document: nothing at 16ms, nothing at
200ms, the caret at 300ms. One `SerialTapGestureRecognizer` now answers both
questions: it reports every tap as it happens and passes the count along, so the
first tap places the caret immediately and the second still selects the word.

**Backspace no longer vanishes on an empty line.** An empty block has no
character to give, so the platform's deletion arrived as an empty range at the
caret — identical to the selection the editing window had just reported, which
is the shape it reads as "the selection you told me about" rather than as an
edit. The keystroke was dropped, and blank lines made with Enter could not be
taken back out. A deletion that names no range is now understood as the block
boundary itself, which is exactly what backspace performs.

**A long press raises the menu with nothing selected.** It was raised only when
there was a range, and an empty field has no word to select — so a long press
there produced nothing at all, and there was no way to paste into one. A long
press is the request for the menu, as a right-click already was; the menu itself
decides what it can offer.

**New:** `LexicalEditable.onContextMenu`, called whenever the selection toolbar
is raised. For a host that suppresses `contextMenuBuilder` and draws its own
actions: hiding the menu is easy, knowing *when* one was wanted was not
expressible before.

**New:** `BlockMarker.gap` — blank space between a marker's reserved box and the
block's content, defaulting to `6`. Markers align on the inner edge of their box
so that `9.` and `10.` line up on the dot, which also left every bullet flush
against the first character. **This shifts list content 6 logical pixels right
for existing consumers**; pass `gap: 0` to keep the old metrics.

## 1.7.6

**Selecting from right to left is possible again.** Dragging leftwards left
exactly one character selected — the one between the last two pointer
positions — and every further move dragged that sliver along instead of
growing it. Two things had to be true at once, and both are fixed here.

The drag extended from whatever the anchor happened to be by the time the next
pointer move arrived, rather than from where the drag began. It now spans from
its own origin: both ends are written on every move. A long press keeps the
word it picked out while the finger travels past either side of it, which is
the same fix — the base a touch drag extends from is a range, not a point.

And the anchor was moving underneath it. Half the platforms cannot express the
direction of a selection: iOS and macOS carry it as an `NSRange`, which has a
location and a length and nothing else, so a backwards selection came straight
back with its ends in document order and the model believed it. The model now
keeps the direction — a range it already holds is not news — and the platform
is told the range rather than argued with about the direction, which also ends
the push-and-echo loop that would otherwise never settle. Shift-left, which
stopped after one character for the same reason, works too.

## 1.7.4

**A repaint boundary per block when the document does not scroll.** The caret
blinks by marking one block needs-paint, twice a second, forever — and without
a boundary that repainted every block in the document, as did every keystroke.
The scrolling path has always had this from `ListView`; the embedded path, the
one an app uses when the editor sits inside its own scroll view, did not.

See `lexical_core` for the selection fix that a split now performs, which this
package's caret depends on.

## 1.7.3

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.2

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.1

**An inline prefix is not drawn for an element with nothing in it.** An empty
inline element renders nothing at all, which is what makes one easy to leave
behind — and three abandoned anchors in a paragraph lined up three icons in
front of the one link that still had its text.

## 1.7.0

**`LexicalTheme.inlinePrefixes`** — a widget drawn immediately before the
contents of an inline element, keyed by node type. What a `TextStyle` cannot
do is put a mark *beside* a run: colour and an underline are the whole
vocabulary text styling has for "this goes somewhere", and in a document where
headings and mentions are also coloured, that is not much. A link can carry a
link icon now.

The mark occupies one position in the laid-out text and **nothing at all in
the document** — nothing is inserted, nothing is serialized, and a Lexical web
client sees the link it wrote. The offset map is told about it, so the caret,
the IME and the selection all keep their footing: it is registered as the
*boundary* in front of the element rather than as a run with two sides, which
is what keeps a tap on a link's own icon from landing the caret past the whole
link.

## 1.6.1

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` for what changed.

## 1.6.0

**Space no longer scrolls the page instead of typing.**
`DefaultTextEditingShortcuts` — which `WidgetsApp` installs over the whole
application — binds space, and a handful of other keys, to text intents that
only `EditableText` supplies actions for. Unhandled, the binding fell through
and the key carried on up the widget tree; what sits above an editor is a
scrollable, so finishing a word threw the page a screen down and the character
never arrived. `LexicalEditable` now supplies
`DoNothingAndStopPropagationTextIntent` the same way `EditableText` does, with
`consumesKey: false`: the intent is handled so the key stops travelling, and
the key itself is left unconsumed so the input method still delivers it.

## 1.5.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` for what changed.

## 1.4.0

**The caret no longer shrinks and rides up when a space is typed at the end of
a line.** `getFullHeightForCaret` reports the height of the *glyph run* at the
position, and for trailing whitespace the engine reports that run without the
style's height multiplier — 16 logical pixels where the line is 27. The visible
result was a caret that jumped the moment a space was typed, which reads as the
space having broken something rather than as a measuring artefact.
`RenderLexicalBlock.caretRect` now never returns a caret shorter than the line
it sits on.

## 1.3.0

**Dragging a selection no longer stutters.** Four things ran on every pointer
move, and none of them had to:

* The caret was scrolled into view on every move. While a pointer is dragging,
  the user is looking at where they are pointing — and this was the most
  expensive thing on the path, because it walks to the enclosing scrollable and
  repaints everything in between.
* The block's flat text and offset map were rebuilt from the model on every
  move, to hand the platform an editing value whose text had not changed.
  `$buildEditingWindow` now takes `reuseOffsets`, and `LexicalInput.syncToModel`
  passes the previous map when the commit moved only the selection.
* The caret blink timer was cancelled and re-armed on every move, for a caret
  that is not drawn at all while a range is selected.
* Resolving the selection into per-block spans walked every leaf it covered
  rather than every block (fixed in `lexical_core` 1.3.0).

`parseCssDeclarations` now defers to `lexical_core`'s
`getStyleObjectFromCss`. Splitting the string on `;` and `:` — which is what it
did — truncates `background: url(a;b)` and mangles a quoted font stack, and it
was a second answer to a question the core already answers for the value that
has to round-trip through Lexical web.

## 1.2.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version.

## 1.1.0

- Fixed: a press that lands inside a block's padding — a cell's, or the empty
  area below the last block — now places the caret in the nearest block
  instead of being ignored. Ignoring it was not neutral: the selection kept
  the anchor it already had, so the next drag spanned from wherever the user
  had last clicked. In a table that showed up as a merge covering rows nobody
  selected.
- `LexicalEditorScope`: the editor drawing a document, reachable from anything
  drawn inside it — a decorator, a block layout, an overlay.

## 1.0.0

First stable release; semantic versioning applies from here.
The Flutter layer: per-block render objects, span and offset map built in one
walk, IME, selection handles, token widgets and pointer interaction.

The entries below record how it got here.

## 0.1.0-dev.2

- `LexicalInteraction`: hover and tap for links, mentions and hashtags, keyed
  on node **type string** so this package still imports none of them. Reports
  the interactive ancestor rather than the text node under the pointer,
  confirms the hit against the node's own line boxes, and hands callbacks a
  snapshot — key, type, text, serialized fields and global bounds — that stays
  valid outside the read it came from.
- `LexicalTheme.tokenBuilders`: render a token text node as a widget, so a
  mention can be a rounded chip. The node stays text in the model — same JSON,
  same atomic delete — and only token-mode nodes qualify, because the widget
  occupies one position while the node holds a whole label.
- Selection handles, the platform context menu and the magnifier, built on
  Flutter's own `TextSelectionControls` and `AdaptiveTextSelectionToolbar`.
- `RemoteSelection`: other people's carets and ranges, painted in their own
  colour.
- `LexicalBuilder`, for rebuilding a widget after every commit without
  tripping over a commit that lands during a build.
- Fixed: a text node's *type* is styled again, so a theme entry for `mention`
  or `hashtag` reaches the node it names.

## 0.1.0-dev.1

Milestone M2 — the read-only renderer.

### Added

- `LexicalDocument`, a widget rendering an editor's document, with rebuilds
  driven by each commit's dirty set rather than by rebuilding from the state.
  Untouched blocks are reused by reference.
- `RenderLexicalBlock`: one render object per block, with inline widget
  children for decorators, selection painting and a caret that repaints
  without relayout.
- `SpanBuilder`, producing an `InlineSpan` and a `BlockOffsetMap` in a single
  walk so the two cannot drift apart.
- `BlockOffsetMap`, the bidirectional map between a block's flat text offsets
  and `(NodeKey, offset, type)` model points, with explicit boundary rules.
- `LexicalTheme`: text-format styles, per-type block styles keyed on the
  **type string** so this package never imports the feature packages, marker
  builders for list bullets and checkboxes, and an injectable CSS resolver.
- `BlockRegistry`, tracking mounted blocks so the input layer can locate a
  block's geometry without keeping a key per document node.
- Viewport culling through a lazily built list.

### Known limitations

- Editing arrives in M3: no IME, no keyboard handling, no selection gestures.
- Semantics are not yet emitted per block.

### Added — editable

- `LexicalEditable`: focus, pointer, keyboard, caret, selection painting and
  the composing underline, with caret and selection pushed straight onto
  render objects so a blink never rebuilds a widget.
- `LexicalInput`, a `DeltaTextInputClient`. The platform is given a **bounded
  window** around the caret rather than the document, with newline sentinels
  standing in for the block boundaries — without them, backspace at the start
  of a paragraph produces no delta at all and blocks can never be merged from
  a soft keyboard.
- The model stays authoritative about the caret: after a text-changing delta
  the corrected value is pushed back, which is what lets an atomic token
  delete whole when the platform thinks one character went.
- A delta computed against a value we no longer hold is refused and our value
  re-stated, rather than corrupting the document over a transient race.
- `$resolveDocumentSelection` and `flatSelectionFor`, mapping the model's
  selection onto the blocks that paint it.
- `buildModelOffsets`: the model-side offset map, deliberately distinct from
  the renderer's — handing a presentational uppercase to an input method would
  have it autocorrect text that does not exist.
- `LexicalTheme.blockStyleResolver`, for types whose presentation depends on a
  field rather than only on their type string.

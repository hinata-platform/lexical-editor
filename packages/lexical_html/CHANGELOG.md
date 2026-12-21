# Changelog

## 1.12.0

- A `<br>` that ends a block is not imported, as browsers do not render it,
  and a trailing line break is exported with the extra `<br>` Lexical
  writes. An empty paragraph now survives a round trip.
- `<span>` and `<b>` styles give their text bold, italic, underline,
  strikethrough, subscript or superscript. Google Docs' wrapping
  `<b style="font-weight:normal">` no longer makes a paste bold.
- The content of a `<pre>` imports as text, line break and tab nodes, so a
  highlighted code block survives a round trip; `data-language` and
  `data-theme` are read.
- Lowercase, uppercase and capitalize go out as `text-transform` and come
  back in.

## 1.11.0

Requires `lexical_core` 1.11.0 and `lexical_layout` 1.11.0.

**A mail keeps its shape.** When the editor registers the layout nodes, a
table row of two or more cells becomes a `layout-container` whose columns come
from the cells' widths, a run of MJML `mj-column-per-NN` columns becomes one
too, and a styled table, cell or `div` becomes a block style on the block it
holds, or on a one-column layout around several. `bgcolor`, `align`, `width`,
`cellpadding`, `<center>` and `<font>` are read like their CSS. A table
without a width and a `display:inline-block` element become
`width:fit-content`, and a table of one cell merges into that cell, so a
mail's button arrives as one centred paragraph as wide as its label. Inline CSS on
text becomes the text's `style`, inherited the way CSS inherits; only the
properties a renderer draws are kept. Hidden elements, collapsed preheaders,
mobile variants and tracking pixels are dropped; a mobile variant is a class,
id or image file name with a `mob`, `mobile` or `phone` token (`hero-phone`,
`banner_mob`), by the server's rule, unless it also names the desktop. Data tables stay text.
Without the layout nodes registered the import is what it was.

MJML columns get `--stack-below:480px`, MJML's own breakpoint, so they stack
on a phone as the mail did; the columns of an `mj-group` do not.

**Images.** `HtmlImport.createImage` turns an `<img>` into a node with its
width and height; without it an image contributes its `alt` text.

**Export** writes layouts as the playground's
`data-lexical-layout-container` markup, which the importer reads back, and a
block's style — rewritten from the parsed style, never copied — on its tag.

## 1.7.4

**A block wrapper contributes its text once.** A `<div>` holding only inline
content becomes a paragraph — and that paragraph was built from the converted
children *and* filled again by converting the element a second time, so every
such `div` was pasted into the document twice. Its alignment survives as
before.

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

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` for what changed.

## 1.5.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_image` for what changed.

## 1.4.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_flutter` for what changed.

## 1.3.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.2.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version.

## 1.1.0

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. The bundled example is now in English.

## 1.0.0

First stable release; semantic versioning applies from here.
HTML import and export, with a sanitizer that runs at render time rather than
mangling the model.

The entries below record how it got here.

## 0.1.0-dev.1

First development release.

### Added

- `$generateHtmlFromNodes`: semantic HTML for headings, quotes, lists
  including check lists, code with its language, links, and the text formats.
- `$generateNodesFromHtml`: the tags a paste actually arrives as, with
  unrecognized elements contributing their text rather than nothing.
- `HtmlImportLimits`, bounding depth, node count and text length, because
  pasted markup is untrusted input.
- Escaping applied to every value that reaches the output, attributes
  included.

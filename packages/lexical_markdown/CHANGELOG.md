# Changelog

## 1.12.0

**Markdown reads and writes the way CommonMark and Lexical 0.54 do.**

- Fenced code round-trips, and a code block holds line break and tab nodes
  instead of text with newlines.
- Links: text outside a link keeps its format, URLs with parentheses, titles
  and `<…>` destinations read right, and a bracket is escaped only where it
  would start a link. A label formatted as a whole keeps its format.
- Emphasis follows CommonMark's flanking rules, so `snake_case_name` is no
  longer italic, and export keeps markers balanced and off whitespace.
  Emphasis beside CJK text reads as in Lexical 0.54; on export a letter
  beside a marker that could not open or close is written as a numeric
  reference, which every CommonMark reader decodes.
- Code spans use CommonMark's delimiters, including spans of spaces only.
- Hexadecimal character references are read.
- Nested lists of mixed types nest by content column; export indents four
  spaces per level, and two-space input still nests. An item holding only a
  nested list uses up no number, as in Lexical.
- Export is linear in the number of format runs, and a very long line no
  longer overflows the stack on import.

Markdown written by earlier versions keeps reading as it did: a line whose
`*` or `~` markers only pair under the old rules, such as `**Hallo **Welt`,
is read with them. `_` follows CommonMark strictly. New exports never rely on
this.

## 1.11.0

Released with the rest of the set on one version.

**An escaped character is that character.** `Hilfe \& FAQ` imported as the
text `Hilfe \& FAQ`, backslash included, where upstream Lexical and CommonMark
read `Hilfe & FAQ`. A run now resolves a backslash before ASCII punctuation and
a numeric reference such as `&#38;`, by upstream's rule; a link destination and
title do the same. A code span keeps its backslashes, as CommonMark has it.
Escapes and references are read in one pass, so `\&#38;` stays `&#38;`, and a
reference to NUL, a lone surrogate or no code point at all is U+FFFD.

**Export escapes what import would read as markup.** `*`, `_`, `` ` ``, `~` and
the backslash are written with a backslash outside code, as upstream does, and
so is the `&` of a numeric reference, so text that contains them comes back as
the same text instead of as formatting or as another character.

## 1.7.4

Two importer bugs, both of which changed what a document says.

**A code span is taken exactly as written.** `` `a **b**` `` is the characters
`a **b**` in markdown, so parsing emphasis inside it invented formatting the
author never wrote — and exported as `` `a `**`b`** ``, which is neither the
same document nor valid markdown. Inline parsing now stops inside a span
declared `literal`, which the backtick transformer is.

**A backslash-escaped delimiter is a character, not a delimiter.** `\*kein
Stern\*` came back as emphasis with the backslashes stranded in the text.
Both are what CommonMark and upstream do.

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

**Fixed: a nested list was built in the wrong shape.** The nested list was
appended to the item holding its parent's text, and every item stayed at
`indent: 0`. Lexical puts a nested list in an item of its own, next to the one
it sits under, and carries the nesting depth on the items. Both shapes hold the
same words, which is why this survived reading the output — but anything that
walks structure rather than text, including a Lexical web client opening the
same document, saw a different tree. Import now produces the canonical shape,
and numbering counts the holder items the way Lexical does.

**Fixed: a link label was taken as characters rather than as markdown.**
`[ein *kursiver* Link](url)` kept its asterisks, where CommonMark — and every
parser a document travels to — reads emphasis inside a label. The label is now
parsed with the same inline rules, and emphasis around the link is kept rather
than traded for the emphasis inside it.

- `horizontalRuleTransformer`, in `defaultMarkdownTransformers`: `---`, `***`
  and `___` on a line of their own become a `HorizontalRuleNode` (new in
  `lexical_rich_text` 1.2.0). All three spellings, because the inline rules
  claim the other two otherwise — by the time a `***` line reaches a block rule
  it has already become an empty emphasis run and a stray asterisk.
- `TextMatchTransformer.parsesInlineContent`, off by default: says that the
  text a rule puts inside its node is itself markdown. A link opts in; a rule
  whose content is deliberately literal does not, and keeps its characters.

## 1.1.0

- `$parseMarkdownInline`, for a rule whose text is not the last captured
  group — a table row, where every cell is its own inline run.
- `ElementTransformer.exportsSubtree`, for a block that renders its own
  children. Without it a table's cells are appended a second time under the
  table.

## 1.0.0

First stable release; semantic versioning applies from here.
Markdown import, export and shortcut transforms.

The entries below record how it got here.

## 0.1.0-dev.1

First development release.

### Added

- `$convertFromMarkdown` and `$convertToMarkdown`, driven by a
  `MarkdownTransformers` set that describes each construct in both directions.
- `defaultMarkdownTransformers`: headings, quotes, fenced code, bullet,
  ordered and check lists with nesting, links, and the four inline formats.
- Delimiter matching that gets `***both***` right, by requiring a closing
  delimiter to sit at the end of its run rather than taking the first one it
  finds.

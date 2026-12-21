# Changelog

## 1.12.0

- A list without `listType`, as Lexical's compact export writes a number
  list, reads as a number list; `ul` and `ol` read as their aliases.
- An item that only holds a nested list uses up no number, as in Lexical:
  `1. eins / 1. eins-a / 1. zwei` numbers the last item 2, not 3.
- `checked` is cleared on items outside a check list, and a list split by
  Enter or Backspace is a copy of the list it came from, keeping its
  direction, format, indent and node state.

## 1.7.4

No library changes. The packages version in lockstep — they are one library
split for pay-for-what-you-use, not a set of independent projects — so this
release keeps the set on one version. See `lexical_core` for what changed.

## 1.7.3

**Backspace at the start of the first item leaves the list.** It had nothing
before it to delete, so the key did nothing and a list at the top of a document
was a trap with no keyboard way out. The item becomes a paragraph and the items
below it stay a list of their own; a *nested* item steps out one level instead,
the same ladder Shift-Tab and Enter on an empty item walk. Upstream's rule,
through the new `ElementNode.collapseAtStart`.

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
Bullet, numbered and check lists, with Enter-to-leave and Tab-to-nest.

The entries below record how it got here.

## 0.1.0-dev.1

First development release. Node types verified as a fixed point against
fixtures generated from Lexical 0.48.0.

### Added

- `registerList`: Enter on an empty item leaves the list — without it there is
  no way out except the mouse — and Tab / Shift-Tab nest and un-nest.
- `ListItemNode.insertNewAfter`, continuing the list; a new check-list item
  starts unticked rather than inheriting the state above it.

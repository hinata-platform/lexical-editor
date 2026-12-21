# Changelog

## 1.12.0

**The fields Lexical web writes are kept.** `rowStriping`,
`frozenColumnCount` and `frozenRowCount` on tables, `verticalAlign` and
`width` on cells, and fractional column widths and row heights used to be
lost on the first read and write. They now round-trip with upstream's rules.

`columnWidths` and `TableRowNode.rowHeight` return the exact values. The old
`colWidths` and `height` keep their `int` types, round, and are deprecated.

**Fixes from Lexical 0.49 to 0.54:** aligning a cell selection formats every
cell it covers, from any corner; deleting the last row no longer throws a
RangeError; clearing cells keeps their paragraph format; unmerging gives the
split cells the merged cell's background and alignment; merging drops the
target cell's empty paragraph; structural commands pad a ragged table first
(`$padTableRows`).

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

- `tableTransformer`: GitHub-flavoured tables in both directions. Without it
  a table exported as its cells, one per line — which still reads like a
  document, so nobody notices the table is gone.

## 1.0.0

First stable release; semantic versioning applies from here.
Tables: a resolved grid, merged cells, cell-rectangle selection and every
structural command.

The entries below record how it got here.

## 0.1.0-dev.2

Table editing: the resolved grid (`TableGrid`), cell-range selection, and the
structural operations and commands — insert and delete rows and columns,
merge and split, header toggles, Tab between cells, and Delete over a block
of selected cells.

## 0.1.0-dev.1

First development release. Node types verified as a fixed point against
fixtures generated from Lexical 0.48.0.

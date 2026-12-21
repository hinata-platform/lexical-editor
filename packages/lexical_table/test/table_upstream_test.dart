// Behaviour fixed in Lexical 0.49–0.54, reproduced against this port's API.
// Each test names the upstream pull request it was translated from.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_table/lexical_table.dart';
import 'package:test/test.dart';

LexicalEditor _editor() {
  final editor = LexicalEditor(nodes: tableNodes);
  registerRichText(editor);
  registerTable(editor);
  return editor;
}

/// One cell of a table built by [_build]: its text, spans and header state.
typedef _Spec = ({String text, int rowSpan, int colSpan, int header});

_Spec _c(String text, {int rowSpan = 1, int colSpan = 1, int header = 0}) =>
    (text: text, rowSpan: rowSpan, colSpan: colSpan, header: header);

/// Builds exactly the rows given, ragged or not, followed by a paragraph.
void _build(LexicalEditor editor, List<List<_Spec>> rows) {
  editor.update(() {
    final table = $createTableNode();
    for (final cells in rows) {
      final row = $createTableRowNode();
      for (final spec in cells) {
        final paragraph = $createParagraphNode();
        if (spec.text.isNotEmpty) paragraph.append($createTextNode(spec.text));
        row.append(
          $createTableCellNode(
            headerState: spec.header,
            rowSpan: spec.rowSpan,
            colSpan: spec.colSpan,
          )..append(paragraph),
        );
      }
      table.append(row);
    }
    $getRoot()
      ..clear()
      ..append(table)
      ..append($createParagraphNode());
  }, discrete: true);
}

/// Builds a [rows] × [columns] table with empty cells.
void _grid(LexicalEditor editor, int rows, int columns) => _build(editor, [
  for (var r = 0; r < rows; r++) [for (var c = 0; c < columns; c++) _c('')],
]);

/// Inside a read or an update.
TableNode _table() => $getRoot().getFirstChild()! as TableNode;

/// The cell at child index [column] of row [row]. Inside a read or update.
TableCellNode _child(int row, int column) =>
    (_table().getChildAtIndex(row)! as TableRowNode).getChildAtIndex(column)!
        as TableCellNode;

/// The cell covering grid slot [row], [column]. Inside a read or update.
TableCellNode _at(int row, int column) =>
    $computeTableGrid(_table()).at(row, column)!.cell;

/// The grid as the text of the cell covering each slot; `·` is a hole.
List<List<String>> _gridTexts(LexicalEditor editor) => editor.read(() {
  final grid = $computeTableGrid(_table());
  return [
    for (var r = 0; r < grid.rowCount; r++)
      [
        for (var c = 0; c < grid.columnCount; c++)
          grid.at(r, c)?.cell.getTextContent() ?? '·',
      ],
  ];
});

/// How many grid columns each row covers, spans included, holes not.
List<int> _widths(LexicalEditor editor) => editor.read(() {
  final grid = $computeTableGrid(_table());
  return [
    for (var r = 0; r < grid.rowCount; r++)
      [
        for (var c = 0; c < grid.columnCount; c++) grid.at(r, c),
      ].nonNulls.length,
  ];
});

/// The text of each row's own cells, in document order.
List<List<String>> _rowTexts(LexicalEditor editor) => editor.read(
  () => [
    for (final row in _table().children.cast<TableRowNode>())
      [for (final cell in row.children) cell.getTextContent()],
  ],
);

/// Puts the caret at the end of the cell at child index [row], [column].
void _caretIn(LexicalEditor editor, int row, int column) => editor.update(
  () => (_child(row, column).getFirstChild()! as ElementNode).selectEnd(),
  discrete: true,
);

void main() {
  group('DELETE_LINE in a table cell', () {
    // Upstream: facebook/lexical#8851
    test('reaches the default handler in the first paragraph of a cell', () {
      final editor = _editor();
      _grid(editor, 2, 2);
      editor.update(() {
        final paragraph = _child(0, 0).getFirstChild()! as ElementNode;
        paragraph
          ..clear()
          ..append($createTextNode('hello world'));
        paragraph.selectEnd();
      }, discrete: true);

      // The table's handler sits above the default one; the line is only
      // deleted if the command gets past it.
      editor.dispatchCommand(deleteLineCommand, true);

      expect(editor.read(() => _child(0, 0).getTextContent()), '');
      expect(_widths(editor), [2, 2]);
    });
  });

  group('FORMAT_ELEMENT over a table selection', () {
    // Upstream: facebook/lexical#8883
    const directions = <(String, (int, int), (int, int))>[
      ('top-left -> bottom-right', (0, 0), (2, 2)),
      ('bottom-right -> top-left', (2, 2), (0, 0)),
      ('top-right -> bottom-left', (0, 2), (2, 0)),
      ('bottom-left -> top-right', (2, 0), (0, 2)),
    ];

    for (final (name, anchor, focus) in directions) {
      for (final asRange in [false, true]) {
        final shape = asRange ? 'a drag across cells' : 'a cell selection';
        test('aligns the table when selected $name, as $shape', () {
          final editor = _editor();
          _grid(editor, 3, 3);
          editor.update(() {
            final from = _child(anchor.$1, anchor.$2);
            final to = _child(focus.$1, focus.$2);
            if (asRange) {
              $setSelection(
                RangeSelection(
                  Point(from.getFirstChild()!.key, 0, PointType.element),
                  Point(to.getFirstChild()!.key, 0, PointType.element),
                ),
              );
            } else {
              $selectTableCells(from, to);
            }
          }, discrete: true);
          editor.dispatchCommand(formatElementCommand, ElementFormat.center);

          editor.read(() {
            expect(_table().getFormat(), ElementFormat.center);
            for (var r = 0; r < 3; r++) {
              for (var c = 0; c < 3; c++) {
                final paragraph = _child(r, c).getFirstChild()! as ElementNode;
                expect(paragraph.getFormat(), ElementFormat.none);
              }
            }
          });
        });
      }
    }

    test('aligns the table when a full selection made in reverse holds a '
        'merged cell', () {
      final editor = _editor();
      _grid(editor, 3, 3);
      editor.update(() {
        $mergeTableCells(
          $computeTableGrid(_table()),
          TableCellRange(0, 2, 1, 2),
        );
      }, discrete: true);
      editor.update(
        () => $selectTableCells(_at(2, 2), _at(0, 0)),
        discrete: true,
      );
      editor.dispatchCommand(formatElementCommand, ElementFormat.justify);
      expect(editor.read(() => _table().getFormat()), ElementFormat.justify);
    });

    test('aligns only the cells of a partial selection, even in reverse', () {
      final editor = _editor();
      _grid(editor, 3, 3);
      editor.update(
        () => $selectTableCells(_child(1, 1), _child(0, 0)),
        discrete: true,
      );
      editor.dispatchCommand(formatElementCommand, ElementFormat.right);

      editor.read(() {
        expect(_table().getFormat(), ElementFormat.none);
        for (var r = 0; r < 3; r++) {
          for (var c = 0; c < 3; c++) {
            final paragraph = _child(r, c).getFirstChild()! as ElementNode;
            expect(
              paragraph.getFormat(),
              r <= 1 && c <= 1 ? ElementFormat.right : ElementFormat.none,
              reason: 'cell $r,$c',
            );
          }
        }
      });
    });

    // Upstream: facebook/lexical#9043
    test('formats every cell the selection covers, including one a merge '
        'pulls in', () {
      final editor = _editor();
      _grid(editor, 3, 3);
      editor.update(() {
        // The merged cell straddles the left edge of the rect selected next,
        // so the rect has to grow to column 0 to contain it.
        $mergeTableCells(
          $computeTableGrid(_table()),
          TableCellRange(1, 0, 1, 1),
        );
      }, discrete: true);
      editor.update(
        () => $selectTableCells(_at(0, 1), _at(1, 2)),
        discrete: true,
      );
      editor.dispatchCommand(formatElementCommand, ElementFormat.center);

      editor.read(() {
        final selection = $tableSelectionOf()!;
        expect(selection.cells.length, 5);
        for (final cell in selection.cells) {
          expect(cell.getFormat(), ElementFormat.center);
          expect(
            (cell.getFirstChild()! as ElementNode).getFormat(),
            ElementFormat.center,
          );
        }
        expect(_table().getFormat(), ElementFormat.none);
      });
    });
  });

  group('inserting a column', () {
    // Upstream: facebook/lexical#8911
    test(
      'walks left by each visited cell\'s colSpan when a row is spanned',
      () {
        final editor = _editor();
        _build(editor, [
          [
            _c('A0'),
            _c('X', rowSpan: 2),
            _c('C', rowSpan: 2, colSpan: 2),
            _c('D0'),
          ],
          [_c('A1'), _c('D1')],
        ]);
        // C occupies grid columns 2-3 of row 0; insert a column after it.
        _caretIn(editor, 0, 2);
        editor.dispatchCommand(insertTableColumnCommand, true);
        expect(_gridTexts(editor), [
          ['A0', 'X', 'C', 'C', '', 'D0'],
          ['A1', 'X', 'C', 'C', '', 'D1'],
        ]);
      },
    );

    // Upstream: facebook/lexical#9054
    test('lines up in a row whose left columns a rowSpan covers', () {
      final editor = _editor();
      _build(editor, [
        [_c('A', rowSpan: 2), _c('B')],
        [_c('C')],
        [_c('D'), _c('E')],
      ]);
      _caretIn(editor, 0, 0);
      editor.dispatchCommand(insertTableColumnCommand, true);
      expect(_gridTexts(editor), [
        ['A', '', 'B'],
        ['A', '', 'C'],
        ['D', '', 'E'],
      ]);
    });

    test('goes after a cell a spanned row still owns left of a wide cell', () {
      final editor = _editor();
      _build(editor, [
        [_c('P'), _c('A', rowSpan: 2), _c('C', rowSpan: 2, colSpan: 2)],
        [_c('B')],
      ]);
      _caretIn(editor, 0, 2);
      editor.dispatchCommand(insertTableColumnCommand, true);
      expect(_gridTexts(editor), [
        ['P', 'A', 'C', 'C', ''],
        ['B', 'A', 'C', 'C', ''],
      ]);
    });

    test('goes after the last owned cell of a spanned row', () {
      final editor = _editor();
      _build(editor, [
        [
          _c('A'),
          _c('B'),
          _c('V', rowSpan: 2),
          _c('X', rowSpan: 2, colSpan: 2),
        ],
        [_c('C0'), _c('C1')],
      ]);
      _caretIn(editor, 0, 3);
      editor.dispatchCommand(insertTableColumnCommand, true);
      expect(_gridTexts(editor), [
        ['A', 'B', 'V', 'X', 'X', ''],
        ['C0', 'C1', 'V', 'X', 'X', ''],
      ]);
    });
  });

  group('header roles', () {
    // Upstream: facebook/lexical#9038. The port toggles one role at a time,
    // a row or a column band; those are the single-bit cases upstream checks.
    const none = TableCellHeaderState.none;
    const row = TableCellHeaderState.row;
    const column = TableCellHeaderState.column;
    const both = TableCellHeaderState.both;

    int toggled(int from, int bit) {
      final editor = _editor();
      _build(editor, [
        [_c('a', header: from)],
      ]);
      editor.update(() {
        final grid = $computeTableGrid(_table());
        if (bit == row) {
          $toggleTableRowHeader(grid, 0);
        } else {
          $toggleTableColumnHeader(grid, 0);
        }
      }, discrete: true);
      return editor.read(() => _child(0, 0).headerState);
    }

    test('single-bit toggles stay inside the header states', () {
      expect(toggled(none, row), row);
      expect(toggled(row, row), none);
      expect(toggled(column, row), both);
      expect(toggled(both, row), column);
      expect(toggled(none, column), column);
      expect(toggled(column, column), none);
      expect(toggled(row, column), both);
      expect(toggled(both, column), row);
    });
  });

  group('clearing a table selection', () {
    // Upstream: facebook/lexical#9054
    test('keeps the paragraph format and direction of each cell', () {
      final editor = _editor();
      _grid(editor, 2, 2);
      editor.update(() {
        for (var c = 0; c < 2; c++) {
          (_child(0, c).getFirstChild()! as ElementNode)
            ..setFormat(ElementFormat.center)
            ..setDirection(NodeDirection.rtl)
            ..setIndent(1)
            ..append($createTextNode('text'));
        }
        $selectTableCells(_child(0, 0), _child(0, 1));
      }, discrete: true);
      editor.dispatchCommand(deleteCharacterCommand, true);

      editor.read(() {
        for (var c = 0; c < 2; c++) {
          final paragraph = _child(0, c).getFirstChild()! as ElementNode;
          expect(paragraph.type, 'paragraph');
          expect(paragraph.getTextContent(), '');
          expect(paragraph.getFormat(), ElementFormat.center);
          expect(paragraph.getDirection(), NodeDirection.rtl);
          expect(paragraph.getIndent(), 1);
        }
      });
    });
  });

  group('unmerging a cell', () {
    // Upstream: facebook/lexical#9054
    test('the cells it splits into keep its background, vertical align, '
        'format and direction', () {
      final editor = _editor();
      _grid(editor, 2, 2);
      editor.update(() {
        $mergeTableCells(
            $computeTableGrid(_table()),
            TableCellRange(0, 0, 1, 1),
          )!
          ..setBackgroundColor('rgb(255, 0, 0)')
          ..setVerticalAlign('middle')
          ..setFormat(ElementFormat.center)
          ..setDirection(NodeDirection.rtl);
      }, discrete: true);
      editor.update(() {
        $unmergeTableCell($computeTableGrid(_table()), _child(0, 0));
      }, discrete: true);

      editor.read(() {
        final rows = _table().children.cast<TableRowNode>().toList();
        expect(rows.map((row) => row.childrenSize), [2, 2]);
        for (final row in rows) {
          for (final cell in row.children.cast<TableCellNode>()) {
            expect(cell.colSpan, 1);
            expect(cell.rowSpan, 1);
            expect(cell.backgroundColor, 'rgb(255, 0, 0)');
            expect(cell.verticalAlign, 'middle');
            expect(cell.getFormat(), ElementFormat.center);
            expect(cell.getDirection(), NodeDirection.rtl);
          }
        }
      });
    });

    test('the split cells take no width, which the merged cell measured', () {
      final editor = _editor();
      _grid(editor, 1, 2);
      editor.update(() {
        $mergeTableCells(
          $computeTableGrid(_table()),
          TableCellRange(0, 0, 0, 1),
        )!.setWidth(240);
      }, discrete: true);
      editor.update(() {
        $unmergeTableCell($computeTableGrid(_table()), _child(0, 0));
      }, discrete: true);
      expect(
        editor.read(
          () => _table().children
              .cast<TableRowNode>()
              .first
              .children
              .cast<TableCellNode>()
              .map((cell) => cell.width)
              .toList(),
        ),
        [240, null],
      );
    });

    test('an unstyled merged cell splits into unstyled cells', () {
      final editor = _editor();
      _grid(editor, 1, 2);
      editor.update(() {
        $mergeTableCells(
          $computeTableGrid(_table()),
          TableCellRange(0, 0, 0, 1),
        );
      }, discrete: true);
      editor.update(() {
        $unmergeTableCell($computeTableGrid(_table()), _child(0, 0));
      }, discrete: true);
      editor.read(() {
        for (final cell
            in _table().children
                .cast<TableRowNode>()
                .first
                .children
                .cast<TableCellNode>()) {
          expect(cell.backgroundColor, isNull);
          expect(cell.verticalAlign, isNull);
        }
      });
    });
  });

  group('deleting every row', () {
    // Upstream: facebook/lexical#9054 moves a TableSelection off the table
    // before deleting it. Here deleting every row is refused (removing the
    // table is deleteTableCommand's job), so the hazard is a selection left on
    // detached cells: it must not be.
    test('leaves the selection on nodes that exist', () {
      final editor = _editor();
      _grid(editor, 2, 2);
      editor.update(
        () => $selectTableCells(_child(0, 0), _child(1, 1)),
        discrete: true,
      );
      editor.dispatchCommand(deleteTableRowCommand, null);
      editor.read(() {
        final selection = $getSelection();
        expect(selection, isNotNull);
        expect(selection!.getNodes().every((node) => node.isAttached), isTrue);
      });
    });
  });

  group('merging cells', () {
    // Upstream: facebook/lexical#9122
    List<String> blockTexts(LexicalEditor editor) => editor.read(
      () => _child(0, 0).children.map((c) => c.getTextContent()).toList(),
    );

    void mergeAll(LexicalEditor editor) => editor.update(() {
      final grid = $computeTableGrid(_table());
      $mergeTableCells(
        grid,
        TableCellRange(0, 0, grid.rowCount - 1, grid.columnCount - 1),
      );
    }, discrete: true);

    test('drops the empty paragraph of the target cell', () {
      final editor = _editor();
      _build(editor, [
        [_c(''), _c('hello')],
      ]);
      mergeAll(editor);
      expect(blockTexts(editor), ['hello']);
      expect(editor.read(() => _child(0, 0).colSpan), 2);
      expect(editor.read(() => _child(0, 0).rowSpan), 1);
    });

    test('keeps every cell\'s content in order, and the spans', () {
      final editor = _editor();
      _build(editor, [
        [_c(''), _c('b')],
        [_c('c'), _c('d')],
      ]);
      mergeAll(editor);
      expect(blockTexts(editor), ['b', 'c', 'd']);
      expect(editor.read(() => _child(0, 0).colSpan), 2);
      expect(editor.read(() => _child(0, 0).rowSpan), 2);
    });

    test('keeps the same empty paragraph when every cell is empty', () {
      final editor = _editor();
      _build(editor, [
        [_c(''), _c(''), _c('')],
      ]);
      final before = editor.read(() => _child(0, 0).getFirstChild()!.key);
      mergeAll(editor);
      expect(editor.read(() => _child(0, 0).childrenSize), 1);
      expect(editor.read(() => _child(0, 0).getFirstChild()!.key), before);
    });

    test('leaves the target alone when only it has content', () {
      final editor = _editor();
      _build(editor, [
        [_c('keep'), _c(''), _c('')],
      ]);
      mergeAll(editor);
      expect(blockTexts(editor), ['keep']);
      expect(editor.read(() => _child(0, 0).colSpan), 3);
    });

    test('keeps the content of a non-empty target ahead of the rest', () {
      final editor = _editor();
      _build(editor, [
        [_c('one'), _c('two'), _c('three')],
      ]);
      mergeAll(editor);
      expect(blockTexts(editor), ['one', 'two', 'three']);
      expect(editor.read(() => _child(0, 0).colSpan), 3);
    });
  });

  group('table commands on a ragged table', () {
    // Upstream: facebook/lexical#9375. Rows of 3, 3 and 2 cells, the state
    // concurrent collaborative edits can leave behind.
    final ragged = [
      [_c('00'), _c('01'), _c('02')],
      [_c('10'), _c('11'), _c('12')],
      [_c('20'), _c('21')],
    ];

    test('insert column after the last column of a full row', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 0, 2);
      editor.dispatchCommand(insertTableColumnCommand, true);
      expect(_widths(editor), [4, 4, 4]);
      expect(_rowTexts(editor), [
        ['00', '01', '02', ''],
        ['10', '11', '12', ''],
        ['20', '21', '', ''],
      ]);
    });

    test('insert column after the last cell of the short row', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 2, 1);
      editor.dispatchCommand(insertTableColumnCommand, true);
      expect(_widths(editor), [4, 4, 4]);
      expect(_rowTexts(editor), [
        ['00', '01', '', '02'],
        ['10', '11', '', '12'],
        ['20', '21', '', ''],
      ]);
    });

    test('insert row after the short row', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 2, 0);
      editor.dispatchCommand(insertTableRowCommand, true);
      expect(_widths(editor), [3, 3, 3, 3]);
    });

    test('insert row before the first row', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 0, 0);
      editor.dispatchCommand(insertTableRowCommand, false);
      expect(_widths(editor), [3, 3, 3, 3]);
    });

    test('delete the last column', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 0, 2);
      editor.dispatchCommand(deleteTableColumnCommand, null);
      expect(_widths(editor), [2, 2, 2]);
      expect(_rowTexts(editor), [
        ['00', '01'],
        ['10', '11'],
        ['20', '21'],
      ]);
    });

    test('delete the short row', () {
      final editor = _editor();
      _build(editor, ragged);
      _caretIn(editor, 2, 0);
      editor.dispatchCommand(deleteTableRowCommand, null);
      expect(_widths(editor), [3, 3]);
      expect(_rowTexts(editor), [
        ['00', '01', '02'],
        ['10', '11', '12'],
      ]);
    });

    test('merge a block that reaches past the end of the short row', () {
      final editor = _editor();
      _build(editor, ragged);
      editor.update(() {
        // The rectangle of 1,1 .. 2,2: three cells and the hole at 2,2.
        $selectTableCells(_child(1, 1), _child(2, 1));
        final selection = $getSelection()! as NodeSelection;
        $setSelection(NodeSelection({...selection.keys, _child(1, 2).key}));
      }, discrete: true);
      editor.dispatchCommand(mergeTableCellsCommand, null);
      expect(_widths(editor), [3, 3, 3]);
      final texts = _rowTexts(editor);
      expect(texts[0], ['00', '01', '02']);
      expect(texts[1][0], '10');
      expect(texts[1][1], matches(RegExp(r'11[^]*12[^]*21')));
      expect(texts[2], ['20']);
    });

    test('merge cells in the last column', () {
      final editor = _editor();
      _build(editor, ragged);
      editor.update(
        () => $selectTableCells(_child(1, 1), _child(1, 2)),
        discrete: true,
      );
      editor.dispatchCommand(mergeTableCellsCommand, null);
      expect(_widths(editor), [3, 3, 3]);
    });

    test('unmerge a header-column cell when another row is short', () {
      final editor = _editor();
      _build(editor, [
        [
          _c('00'),
          _c('01'),
          _c('M', rowSpan: 2, header: TableCellHeaderState.column),
        ],
        [_c('10'), _c('11')],
        [_c('20')],
      ]);
      _caretIn(editor, 0, 2);
      editor.dispatchCommand(unmergeTableCellCommand, null);
      expect(_widths(editor), [3, 3, 3]);
      expect(_rowTexts(editor), [
        ['00', '01', 'M'],
        ['10', '11', ''],
        ['20', '', ''],
      ]);
    });
  });

  group('deleting the last row', () {
    // Found while translating facebook/lexical#9375's "delete the short row":
    // the same throw happens in a rectangular table.
    test('of a rectangular table does not throw', () {
      final editor = _editor();
      _grid(editor, 2, 2);
      _caretIn(editor, 1, 0);
      editor.dispatchCommand(deleteTableRowCommand, null);
      expect(_widths(editor), [2]);
    });
  });

  group('a table selection in a ragged table', () {
    // Upstream: facebook/lexical#9749
    test('does not throw, and Delete keeps the cells it does not hold', () {
      final editor = _editor();
      _build(editor, [
        [_c('00'), _c('01'), _c('02')],
        [_c('10'), _c('11'), _c('12')],
        [_c('20'), _c('21')],
      ]);
      editor.update(
        () => $selectTableCells(_child(1, 1), _child(2, 1)),
        discrete: true,
      );
      editor.dispatchCommand(deleteCharacterCommand, true);
      expect(_rowTexts(editor), [
        ['00', '01', '02'],
        ['10', '', '12'],
        ['20', ''],
      ]);
    });
  });

  group('a cell whose rowSpan reaches past the last row', () {
    // Upstream: facebook/lexical#9781
    void build(LexicalEditor editor) => _build(editor, [
      [_c('big', rowSpan: 5), _c('r0')],
      [_c('r1')],
      [_c('r2')],
      [_c('r3')],
    ]);

    test('can be selected, and Delete clears it', () {
      final editor = _editor();
      build(editor);
      editor.update(
        () => $selectTableCells(_child(0, 0), _child(3, 0)),
        discrete: true,
      );
      editor.read(() {
        final selection = $tableSelectionOf()!;
        expect(selection.range.endRow, 3);
        expect(selection.cells.map((cell) => cell.getTextContent()), [
          'big',
          'r0',
          'r1',
          'r2',
          'r3',
        ]);
      });
      editor.dispatchCommand(deleteCharacterCommand, true);
      expect(editor.read(() => _child(0, 0).getTextContent()), '');
    });

    for (final (name, command, payload)
        in <(String, LexicalCommand<Object?>, Object?)>[
          ('insert row below', insertTableRowCommand, true),
          ('insert row above', insertTableRowCommand, false),
          ('insert column', insertTableColumnCommand, true),
          ('delete row', deleteTableRowCommand, null),
          ('delete column', deleteTableColumnCommand, null),
          ('merge', mergeTableCellsCommand, null),
          ('unmerge', unmergeTableCellCommand, null),
        ]) {
      test('$name does not throw', () {
        final editor = _editor();
        build(editor);
        editor.update(
          () => $selectTableCells(_child(0, 0), _child(1, 0)),
          discrete: true,
        );
        expect(() => editor.dispatchCommand(command, payload), returnsNormally);
        expect(() => _gridTexts(editor), returnsNormally);
      });
    }
  });

  group('deleting a row after a merge in the same update', () {
    // Upstream: facebook/lexical#9851
    final cases = <(String, int, int, TableCellRange, int, int, List<String>)>[
      (
        'the top row of a 2-row merged cell',
        2,
        2,
        TableCellRange(0, 1, 1, 1),
        0,
        1,
        ['A2 | B1B2'],
      ),
      (
        'the top row of a 2x2 merged cell',
        3,
        3,
        TableCellRange(0, 1, 1, 2),
        0,
        1,
        ['A2 | B1C1B2C2 cs2', 'A3 | B3 | C3'],
      ),
      (
        'two middle rows of a 4-row merged cell',
        4,
        2,
        TableCellRange(0, 1, 3, 1),
        1,
        2,
        ['A1 | B1B2B3B4 rs2', 'A4'],
      ),
    ];

    for (final (name, rows, columns, merge, from, count, expected) in cases) {
      for (final sameUpdate in [true, false]) {
        test('$name${sameUpdate ? '' : ' (separate updates)'}', () {
          final editor = _editor();
          _build(editor, [
            for (var r = 0; r < rows; r++)
              [
                for (var c = 0; c < columns; c++)
                  _c('${String.fromCharCode(65 + c)}${r + 1}'),
              ],
          ]);
          void doMerge() =>
              $mergeTableCells($computeTableGrid(_table()), merge);
          void doDelete() =>
              $deleteTableRows($computeTableGrid(_table()), from, count);
          if (sameUpdate) {
            editor.update(() {
              doMerge();
              doDelete();
            }, discrete: true);
          } else {
            editor
              ..update(doMerge, discrete: true)
              ..update(doDelete, discrete: true);
          }
          final described = editor.read(
            () => [
              for (final row in _table().children.cast<TableRowNode>())
                row.children
                    .cast<TableCellNode>()
                    .map(
                      (cell) => [
                        cell.getTextContent().replaceAll('\n', ''),
                        if (cell.colSpan > 1) 'cs${cell.colSpan}',
                        if (cell.rowSpan > 1) 'rs${cell.rowSpan}',
                      ].join(' '),
                    )
                    .join(' | '),
            ],
          );
          expect(described, expected);
        });
      }
    }
  });
}

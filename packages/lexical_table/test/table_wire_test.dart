// The table fields a document written by Lexical web carries, read and
// written back unchanged. Every document below is the canonical output of
// real Lexical (0.48 and 0.54 write the same full JSON for each), and the
// compact form is what Lexical >= 0.51 writes with `toJSON(true)`: every
// property equal to its schema default is left out.
import 'dart:convert';

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_table/lexical_table.dart';
import 'package:test/test.dart';

Map<String, Object?> _roundTrip(Map<String, Object?> json) =>
    LexicalEditor(nodes: tableNodes).parseEditorState(json).toJson();

Map<String, Object?> _decode(String source) =>
    jsonDecode(source) as Map<String, Object?>;

const _text =
    '{"detail":0,"format":0,"mode":"normal","style":"","text":"x",'
    '"type":"text","version":1}';
const _paragraph =
    '{"children":[$_text],"direction":null,"format":"","indent":0,'
    '"textFormat":0,"textStyle":"","type":"paragraph","version":1}';
const _cell =
    '{"backgroundColor":null,"children":[$_paragraph],"colSpan":1,'
    '"direction":null,"format":"","headerState":0,"indent":0,"rowSpan":1,'
    '"type":"tablecell","version":1}';
const _compactCell =
    '{"children":[{"children":[{"text":"x","type":"text"}],'
    '"type":"paragraph"}],"type":"tablecell"}';

String _document(String table) =>
    '{"root":{"children":[$table],"direction":null,"format":"","indent":0,'
    '"type":"root","version":1}}';

String _compactDocument(String table) =>
    '{"root":{"children":[$table],"type":"root"}}';

void main() {
  group('table', () {
    test('keeps rowStriping, fractional colWidths and frozen counts', () {
      final full = _decode(
        _document(
          '{"children":[{"children":[$_cell],"direction":null,"format":"",'
          '"indent":0,"type":"tablerow","version":1}],'
          '"colWidths":[223.85,468,52,20,20,20,20,180.5],"direction":"rtl",'
          '"format":"end","frozenColumnCount":2,"frozenRowCount":3,'
          '"indent":5,"rowStriping":true,"type":"table","version":1}',
        ),
      );
      final compact = _decode(
        _compactDocument(
          '{"children":[{"children":[$_compactCell],"type":"tablerow"}],'
          '"colWidths":[223.85,468,52,20,20,20,20,180.5],"direction":"rtl",'
          '"format":"end","frozenColumnCount":2,"frozenRowCount":3,'
          '"indent":5,"rowStriping":true,"type":"table"}',
        ),
      );
      expect(_roundTrip(full), full);
      expect(_roundTrip(compact), full);
    });

    test('leaves out striping and frozen counts that are off', () {
      final full = _decode(
        _document(
          '{"children":[{"children":[$_cell],"direction":null,"format":"",'
          '"indent":0,"type":"tablerow","version":1}],"direction":null,'
          '"format":"","indent":0,"type":"table","version":1}',
        ),
      );
      // Written by hand, not by Lexical: the off values an older writer may
      // spell out. Upstream reads them as off and writes none of them.
      final explicit = _decode(
        _compactDocument(
          '{"children":[{"children":[$_compactCell],"type":"tablerow"}],'
          '"frozenColumnCount":0,"frozenRowCount":0,"rowStriping":false,'
          '"type":"table"}',
        ),
      );
      expect(_roundTrip(full), full);
      expect(_roundTrip(explicit), full);
    });
  });

  group('tablerow', () {
    test('keeps a fractional height', () {
      final full = _decode(
        _document(
          '{"children":[{"children":[$_cell],"direction":"rtl",'
          '"format":"justify","height":251.1,"indent":4,"type":"tablerow",'
          '"version":1}],"direction":null,"format":"","indent":0,'
          '"type":"table","version":1}',
        ),
      );
      final compact = _decode(
        _compactDocument(
          '{"children":[{"children":[$_compactCell],"direction":"rtl",'
          '"format":"justify","height":251.1,"indent":4,"type":"tablerow"}],'
          '"type":"table"}',
        ),
      );
      expect(_roundTrip(full), full);
      expect(_roundTrip(compact), full);
    });
  });

  group('tablecell', () {
    test('keeps verticalAlign and a fractional width', () {
      final full = _decode(
        _document(
          '{"children":[{"children":[{"backgroundColor":"8D>-}TS]",'
          '"children":[$_paragraph],"colSpan":1,"direction":"rtl",'
          '"format":"start","headerState":0,"indent":7,"rowSpan":2,'
          '"type":"tablecell","version":1,"verticalAlign":"middle",'
          '"width":136.54}],"direction":null,"format":"","indent":0,'
          '"type":"tablerow","version":1}],"direction":null,"format":"",'
          '"indent":0,"type":"table","version":1}',
        ),
      );
      final compact = _decode(
        _compactDocument(
          '{"children":[{"children":[{"backgroundColor":"8D>-}TS]",'
          '"children":[{"children":[{"text":"x","type":"text"}],'
          '"type":"paragraph"}],"direction":"rtl","format":"start",'
          '"indent":7,"rowSpan":2,"type":"tablecell",'
          '"verticalAlign":"middle","width":136.54}],"type":"tablerow"}],'
          '"type":"table"}',
        ),
      );
      expect(_roundTrip(full), full);
      expect(_roundTrip(compact), full);
    });

    test('keeps an integer width as an integer', () {
      final full = _decode(
        _document(
          '{"children":[{"children":[{"backgroundColor":null,'
          '"children":[$_paragraph],"colSpan":1,"direction":null,'
          '"format":"","headerState":0,"indent":0,"rowSpan":1,'
          '"type":"tablecell","version":1,"verticalAlign":"bottom",'
          '"width":20}],"direction":null,"format":"","indent":0,'
          '"type":"tablerow","version":1}],"direction":null,"format":"",'
          '"indent":0,"type":"table","version":1}',
        ),
      );
      final written = _roundTrip(full);
      expect(written, full);
      expect(
        jsonEncode(written),
        contains('"width":20}'),
        reason: 'an integer must not come back as 20.0',
      );
    });

    test('drops a verticalAlign outside middle/bottom and a zero width', () {
      // Upstream's schema: verticalAlign is one of undefined, middle, bottom;
      // a width of 0 is not a width. Neither is written back.
      final input = _decode(
        _compactDocument(
          '{"children":[{"children":[{"children":[{"children":'
          '[{"text":"x","type":"text"}],"type":"paragraph"}],'
          '"type":"tablecell","verticalAlign":"top","width":0}],'
          '"type":"tablerow"}],"type":"table"}',
        ),
      );
      final full = _decode(
        _document(
          '{"children":[{"children":[$_cell],"direction":null,"format":"",'
          '"indent":0,"type":"tablerow","version":1}],"direction":null,'
          '"format":"","indent":0,"type":"table","version":1}',
        ),
      );
      expect(_roundTrip(input), full);
    });
  });

  test('the new fields are settable and survive an edit', () {
    final editor = LexicalEditor(nodes: tableNodes);
    editor.update(() {
      final table = $createTableNodeWithDimensions(1, 2)
        ..setColWidths([120.5, 80])
        ..setRowStriping(true)
        ..setFrozenColumnCount(1)
        ..setFrozenRowCount(1);
      final row = table.getFirstChild()! as TableRowNode..setHeight(33.5);
      (row.getFirstChild()! as TableCellNode)
        ..setWidth(120.5)
        ..setVerticalAlign('middle');
      $getRoot()
        ..clear()
        ..append(table);
    }, discrete: true);
    editor.update(() {
      // An unrelated edit clones every node it touches.
      final table = $getRoot().getFirstChild()! as TableNode;
      table.setFormat(ElementFormat.center);
      (table.getFirstChild()! as TableRowNode).markDirty();
    }, discrete: true);
    final table =
        (editor.editorState.toJson()['root']!
                as Map<String, Object?>)['children']!
            as List<Object?>;
    final tableJson = table.first! as Map<String, Object?>;
    expect(tableJson['colWidths'], [120.5, 80]);
    expect(tableJson['rowStriping'], true);
    expect(tableJson['frozenColumnCount'], 1);
    expect(tableJson['frozenRowCount'], 1);
    final row =
        (tableJson['children']! as List<Object?>).first!
            as Map<String, Object?>;
    expect(row['height'], 33.5);
    final cell =
        (row['children']! as List<Object?>).first! as Map<String, Object?>;
    expect(cell['width'], 120.5);
    expect(cell['verticalAlign'], 'middle');
  });

  // The getters that existed before keep their types, so code written against
  // 1.x still compiles; the exact values are under new names.
  test('exact sizes are read through new getters, the old ones round', () {
    final editor = LexicalEditor(nodes: tableNodes);
    editor.update(() {
      final table = $createTableNodeWithDimensions(1, 1)
        ..setColWidths([120.5, 80]);
      (table.getFirstChild()! as TableRowNode).setHeight(33.5);
      $getRoot()
        ..clear()
        ..append(table);
    }, discrete: true);
    editor.read(() {
      final table = $getRoot().getFirstChild()! as TableNode;
      final row = table.getFirstChild()! as TableRowNode;
      expect(table.columnWidths, [120.5, 80]);
      expect(row.rowHeight, 33.5);
      // ignore: deprecated_member_use_from_same_package
      final rounded = table.colWidths;
      // ignore: deprecated_member_use_from_same_package
      final height = row.height;
      expect(rounded, isA<List<int>>());
      expect(rounded, [121, 80]);
      expect(height, isA<int>());
      expect(height, 34);
    });
  });
}

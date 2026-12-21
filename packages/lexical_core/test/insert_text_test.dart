// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

/// The first paragraph's runs as `text:format`.
List<String> _runs(LexicalEditor editor) => editor.read(
  () => [
    for (final node in ($getRoot().getFirstChild()! as ElementNode).children)
      if (node is TextNode) '${node.getTextContent()}:${node.getFormat()}',
  ],
);

void main() {
  // Upstream: facebook/lexical#8870
  group('typing over a range keeps the format of its first run', () {
    for (final backward in [false, true]) {
      test('across a bold and a plain run (backward: $backward)', () {
        final editor = selectionTestEditor();
        updateNow(editor, () {
          final bold = $createTextNode('hello')..setFormat(1);
          final plain = $createTextNode(' world');
          $getRoot()
            ..clear()
            ..append(
              $createParagraphNode()
                ..append(bold)
                ..append(plain),
            );
          final start = Point(bold.key, 0, PointType.text);
          final end = Point(plain.key, 6, PointType.text);
          $setSelection(
            backward ? RangeSelection(end, start) : RangeSelection(start, end),
          );
        });
        editor.dispatchCommand(insertTextCommand, 'X');
        expect(_runs(editor), ['X:1']);
      });
    }

    test('over a selected bold word in plain text', () {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final word = $createTextNode('word')..setFormat(1);
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..append($createTextNode('a '))
              ..append(word)
              ..append($createTextNode(' b')),
          );
        word.select(0, 4);
      });
      editor.dispatchCommand(insertTextCommand, 'x');
      expect(_runs(editor), ['a :0', 'x:1', ' b:0']);
    });

    test('a range that starts at the end of the run before takes the format '
        'of the run it covers', () {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final plain = $createTextNode('a ');
        final bold = $createTextNode('b')..setFormat(1);
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..append(plain)
              ..append(bold),
          );
        $setSelection(
          RangeSelection(
            Point(plain.key, 2, PointType.text),
            Point(bold.key, 1, PointType.text),
          ),
        );
      });
      editor.dispatchCommand(insertTextCommand, 'bc');
      expect(_runs(editor), ['a :0', 'bc:1']);
    });
  });
}

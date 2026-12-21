// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

void main() {
  // Upstream: facebook/lexical#9261
  group('equivalent element and text endpoints', () {
    for (final backward in [false, true]) {
      test('select the same text (backward: $backward)', () {
        final editor = selectionTestEditor();
        updateNow(editor, () {
          final first = $createTextNode('abcd');
          final second = $createTextNode('efgh')..setFormat(2);
          final paragraph = $createParagraphNode()
            ..append(first)
            ..append(second)
            ..append($createTextNode('ijkl')..setFormat(1));
          $getRoot()
            ..clear()
            ..append(paragraph);
          final selection = RangeSelection(
            Point(first.key, 0, PointType.text),
            Point(first.key, 0, PointType.text),
          );
          final (start, end) = backward
              ? (selection.focus, selection.anchor)
              : (selection.anchor, selection.focus);
          start.set(first.key, 1, PointType.text);
          end.set(second.key, 4, PointType.text);
          expect(selection.getTextContent(), 'bcdefgh');
          end.set(paragraph.key, 2, PointType.element);
          expect(selection.getTextContent(), 'bcdefgh');
          expect(paragraph.getTextContent(), 'abcdefghijkl');
        });
      });

      test('that name one position contain no text (backward: $backward)', () {
        final editor = selectionTestEditor();
        updateNow(editor, () {
          final first = $createTextNode('abcd');
          final paragraph = $createParagraphNode()
            ..append(first)
            ..append($createTextNode('efgh')..setFormat(2));
          $getRoot()
            ..clear()
            ..append(paragraph);
          final selection = RangeSelection(
            Point(first.key, 0, PointType.text),
            Point(first.key, 0, PointType.text),
          );
          final (start, end) = backward
              ? (selection.focus, selection.anchor)
              : (selection.anchor, selection.focus);
          start.set(first.key, 4, PointType.text);
          end.set(paragraph.key, 1, PointType.element);
          expect(selection.getTextContent(), '');
          expect(paragraph.getTextContent(), 'abcdefgh');
        });
      });
    }
  });
}

// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

void main() {
  // Upstream: facebook/lexical#9263
  for (final backward in [false, true]) {
    test('Enter over a range from an empty paragraph into styled text '
        '(backward: $backward)', () {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final empty = $createParagraphNode();
        final text = $createTextNode('ead')..setStyle('color: red');
        $getRoot()
          ..clear()
          ..append(empty)
          ..append(
            $createParagraphNode()
              ..append(text)
              ..append(
                TestSpanNode(acceptsEdgeText: false)
                  ..append($createTextNode('caa')),
              ),
          );
        final from = Point(empty.key, 0, PointType.element);
        final to = Point(text.key, 2, PointType.text);
        $setSelection(
          backward ? RangeSelection(to, from) : RangeSelection(from, to),
        );
      });
      editor.dispatchCommand(insertParagraphCommand, null);
      editor.read(() {
        final root = $getRoot();
        expect(root.childrenSize, 2);
        expect(root.getFirstChild()!.getTextContent(), '');
        final paragraph = root.getLastChild()! as ElementNode;
        expect(paragraph.childrenSize, 2);
        final remaining = paragraph.getFirstChild()! as TextNode;
        expect(remaining.getTextContent(), 'd');
        expect(remaining.getStyle(), 'color: red');
        final span = paragraph.getLastChild()!;
        expect(span, isA<TestSpanNode>());
        expect(span.getTextContent(), 'caa');
      });
    });
  }
}

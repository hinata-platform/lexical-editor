// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

import 'support/rich_text_harness.dart';

void main() {
  // Upstream: facebook/lexical#9099
  group('inserting a block at a paragraph', () {
    void insertAt(
      LexicalEditor editor,
      String text,
      int offset,
      LexicalNode Function() make,
    ) {
      buildDocument(editor, (root) {
        final run = $createTextNode(text);
        root.append($createParagraphNode()..append(run));
        run.select(offset, offset);
      });
      editor.update(() {
        ($getSelection()! as RangeSelection).insertNodes([make()]);
      }, discrete: true);
    }

    LexicalNode rule() => $createHorizontalRuleNode();
    LexicalNode box() =>
        TestBoxNode()
          ..append($createParagraphNode()..append($createTextNode('item')));

    for (final (name, make, type) in [
      ('a block decorator', rule, 'horizontalrule'),
      ('a box', box, 'test-box'),
    ]) {
      test('$name at the end leaves no empty paragraph', () {
        final editor = richTextTestEditor();
        insertAt(editor, 'hello', 5, make);
        expect(rootTypes(editor), ['paragraph', type]);
        expect(
          editor.read(() => $getRoot().getFirstChild()!.getTextContent()),
          'hello',
        );
      });

      test('$name in the middle keeps the trailing text', () {
        final editor = richTextTestEditor();
        insertAt(editor, 'helloworld', 5, make);
        expect(rootTypes(editor), ['paragraph', type, 'paragraph']);
        expect(
          editor.read(
            () => [
              $getRoot().getFirstChild()!.getTextContent(),
              $getRoot().getLastChild()!.getTextContent(),
            ],
          ),
          ['hello', 'world'],
        );
      });

      test('$name at the start keeps the paragraph after it', () {
        final editor = richTextTestEditor();
        insertAt(editor, 'hello', 0, make);
        expect(rootTypes(editor), [type, 'paragraph']);
        expect(
          editor.read(() => $getRoot().getLastChild()!.getTextContent()),
          'hello',
        );
      });
    }
  });
}

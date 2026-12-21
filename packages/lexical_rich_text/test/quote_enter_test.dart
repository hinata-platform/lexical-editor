// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

import 'support/rich_text_harness.dart';

void main() {
  // Upstream: facebook/lexical#9059 (QuoteNode.insertNewAfter)
  test('Enter at the end of a centred quote starts a centred paragraph', () {
    final editor = richTextTestEditor();
    buildDocument(editor, (root) {
      final quote = $createQuoteNode()
        ..setFormat(ElementFormat.center)
        ..append($createTextNode('hello'));
      root.append(quote);
      quote.selectEnd();
    });
    editor.dispatchCommand(insertParagraphCommand, null);
    expect(rootTypes(editor), ['quote', 'paragraph']);
    expect(
      editor.read(
        () => ($getRoot().getLastChild()! as ElementNode).getFormat(),
      ),
      ElementFormat.center,
    );
  });

  // Upstream ParagraphNode.insertNewAfter, 0.48 and 0.54: the new paragraph
  // takes the alignment and direction of the one Enter was pressed in.
  test('Enter in a centred right-to-left paragraph keeps both', () {
    final editor = richTextTestEditor();
    buildDocument(editor, (root) {
      final paragraph = $createParagraphNode()
        ..setFormat(ElementFormat.center)
        ..setDirection(NodeDirection.rtl)
        ..append($createTextNode('abc'));
      root.append(paragraph);
      paragraph.selectEnd();
    });
    editor.dispatchCommand(insertParagraphCommand, null);
    expect(rootTypes(editor), ['paragraph', 'paragraph']);
    expect(
      editor.read(() {
        final last = $getRoot().getLastChild()! as ElementNode;
        return (last.getFormat(), last.getDirection());
      }),
      (ElementFormat.center, NodeDirection.rtl),
    );
  });
}

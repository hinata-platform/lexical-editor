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
}

// Upstream fixes whose cases already hold on the port, kept as regression
// tests. Each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

import 'support/rich_text_harness.dart';

void main() {
  // Upstream: facebook/lexical#8890
  group('pasting blocks after two line breaks', () {
    for (final (where, tail) in [('at the end', ''), ('before text', 'P1')]) {
      test('keeps the pasted heading a heading ($where)', () {
        final editor = richTextTestEditor();
        buildDocument(editor, (root) {
          final paragraph = $createParagraphNode()
            ..append($createTextNode('Line of text'))
            ..append($createLineBreakNode())
            ..append($createLineBreakNode());
          if (tail.isNotEmpty) paragraph.append($createTextNode(tail));
          root.append(paragraph);
          paragraph.select(3, 3);
        });
        editor.update(() {
          ($getSelection()! as RangeSelection).insertNodes([
            $createHeadingNode(HeadingTag.h3)
              ..append($createTextNode('Heading 3')),
            $createParagraphNode()..append($createTextNode('Some paragraph')),
          ]);
        }, discrete: true);
        final blocks = describeBlocks(editor);
        expect(blocks[1], ['h3', 'Heading 3']);
        expect(blocks.where((block) => block.first == 'h3'), hasLength(1));
      });
    }
  });
}

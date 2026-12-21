// A long line imports without running out of stack.
//
// Each format or link on a line used to be parsed by a call of its own for
// the rest of the line, so a line with a few thousand of them overflowed the
// stack. The rest of the line is now parsed in a loop.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_markdown/lexical_markdown.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

void main() {
  test('a line with thousands of formats and links imports', () {
    final markdown = [
      for (var i = 0; i < 1000; i++) 'w$i **b** *i* ~~s~~ `c` [x](u) ',
    ].join();
    final editor = LexicalEditor(
      nodes: [...richTextNodes, ...listNodes, ...linkNodes, ...codeNodes],
    );
    editor.update(() {
      $convertFromMarkdown(markdown, transformers: defaultMarkdownTransformers);
    }, discrete: true);
    final counts = editor.read(() {
      final paragraph = $getRoot().getFirstChild()! as ElementNode;
      var bold = 0;
      var links = 0;
      for (final child in paragraph.children) {
        if (child is TextNode && child.hasFormat(TextFormat.bold)) bold++;
        if (child is LinkNode) links++;
      }
      return (bold: bold, links: links);
    });
    expect(counts, (bold: 1000, links: 1000));
  });
}

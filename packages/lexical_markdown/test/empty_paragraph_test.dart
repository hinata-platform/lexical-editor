// A paragraph that starts with whitespace stays a paragraph of its own.
//
// Upstream: meta/lexical#9926.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_markdown/lexical_markdown.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(
  nodes: [...richTextNodes, ...listNodes, ...linkNodes, ...codeNodes],
);

String _exportBlocks(List<LexicalNode> Function() blocks) {
  final editor = _editor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..appendAll(blocks());
  }, discrete: true);
  return editor.read(
    () => $convertToMarkdown(transformers: defaultMarkdownTransformers),
  );
}

int _importBlockCount(String markdown) {
  final editor = _editor();
  editor.update(() {
    $convertFromMarkdown(markdown, transformers: defaultMarkdownTransformers);
  }, discrete: true);
  return editor.read(() => $getRoot().children.length);
}

ParagraphNode _paragraph([List<String> texts = const []]) =>
    $createParagraphNode()
      ..appendAll([for (final t in texts) $createTextNode(t)]);

void main() {
  test('a paragraph of whitespace and formatted text stays apart', () {
    final markdown = _exportBlocks(
      () => [
        _paragraph(['a']),
        $createParagraphNode()..appendAll([
          $createTextNode(' '),
          $createTextNode('x')..setFormat(TextFormat.bold.bit),
        ]),
        _paragraph(['b']),
      ],
    );
    expect(_importBlockCount(markdown), 3);
  });
}

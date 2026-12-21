// Character references and backslash escapes in text.
//
// Every expectation was checked against @lexical/markdown 0.54.0 run
// headless on the same input.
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

LexicalEditor _from(String markdown) {
  final editor = _editor();
  editor.update(() {
    $convertFromMarkdown(markdown, transformers: defaultMarkdownTransformers);
  }, discrete: true);
  return editor;
}

String _to(LexicalEditor editor) => editor.read(
  () => $convertToMarkdown(transformers: defaultMarkdownTransformers),
);

String _text(String markdown) =>
    _from(markdown).read(() => $getRoot().getTextContent());

void main() {
  // Upstream: meta/lexical#9481 (decimal or hexadecimal references, read in
  // one pass) and meta/lexical#9388 (an out-of-range reference is U+FFFD).
  group('a hexadecimal reference', () {
    test('is the character it names', () {
      expect(_text('&#x41;&#X42;'), 'AB');
    });

    test('to no character is the replacement character', () {
      expect(
        _text('a &#x110000; b &#xD800; c &#x0; d'),
        'a \ufffd b \ufffd c \ufffd d',
      );
    });

    test('of more than six digits is text', () {
      expect(_text('&#x1234567;'), '&#x1234567;');
    });

    test('typed as text goes out so that it reads back as text', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append($createTextNode('&#x41;')));
      }, discrete: true);
      expect(_text(_to(editor)), '&#x41;');
    });

    test('in a link destination is decoded too', () {
      final url = _from('[a](https://x.de/&#x41;)').read(
        () =>
            (($getRoot().getFirstChild()! as ElementNode).getFirstChild()!
                    as LinkNode)
                .url,
      );
      expect(url, 'https://x.de/A');
    });
  });

  // Upstream: meta/lexical#9388
  group('a decimal reference that names no character', () {
    for (final (markdown, text) in [
      ('a&#1114112;b', 'a\ufffdb'),
      ('a&#9999999;b', 'a\ufffdb'),
      ('a&#0;b', 'a\ufffdb'),
      ('a&#55296;b', 'a\ufffdb'),
      ('a&#12345678;b', 'a&#12345678;b'),
      ('a&#1114111;b', 'a\u{10FFFF}b'),
      ('a&#35;b', 'a#b'),
    ]) {
      test('reads "$markdown"', () => expect(_text(markdown), text));
    }

    test('in a link destination and title', () {
      final link = _from('[x](https://example.com/&#9999999; "t&#1114112;")')
          .read(() {
            final node =
                ($getRoot().getFirstChild()! as ElementNode).getFirstChild()!
                    as LinkNode;
            return (node.url, node.title);
          });
      expect(link, ('https://example.com/\ufffd', 't\ufffd'));
    });
  });

  // Upstream: meta/lexical#9396
  group('backslashes', () {
    for (final (markdown, runs) in [
      (r'`C:\$MFT`', [(r'C:\$MFT', 16)]),
      (r'`C:\$MFT` and more', [(r'C:\$MFT', 16), (' and more', 0)]),
      (r'**a\\\*b**', [(r'a\*b', 1)]),
      (r'a\\\* **b**', [(r'a\* ', 0), ('b', 1)]),
    ]) {
      test('"$markdown" is unescaped once, and not in code', () {
        final editor = _from(markdown);
        expect(
          editor.read(
            () => ($getRoot().getFirstChild()! as ElementNode).children
                .cast<TextNode>()
                .map((node) => (node.getTextContent(), node.getFormat()))
                .toList(),
          ),
          runs,
        );
        expect(_to(editor), markdown);
      });
    }
  });
}

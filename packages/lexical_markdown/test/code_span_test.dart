// Inline code spans: their delimiters, and the one space CommonMark strips.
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

List<(String, int)> _runs(String markdown) => _from(markdown).read(
  () => ($getRoot().getFirstChild()! as ElementNode).children
      .cast<TextNode>()
      .map((node) => (node.getTextContent(), node.getFormat()))
      .toList(),
);

String _exportCode(String content) {
  final editor = _editor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..append(
        $createParagraphNode()
          ..append($createTextNode(content)..setFormat(TextFormat.code.bit)),
      );
  }, discrete: true);
  return _to(editor);
}

final int _code = TextFormat.code.bit;

void main() {
  // Upstream: meta/lexical#9488
  group('a code span made only of spaces', () {
    test('is not padded', () {
      expect(_exportCode(' '), '` `');
      expect(_exportCode('   '), '`   `');
      expect(_to(_from('a ` ` b')), 'a ` ` b');
      expect(_to(_from('a `   ` b')), 'a `   ` b');
    });

    test('but one with a space at each end around text is', () {
      // A reader strips one space from each end of such a span, so it needs
      // one more on each side to come back as typed.
      expect(_exportCode(' x '), '`  x  `');
      expect(_exportCode('\tx\t'), '` \tx\t `');
      expect(_exportCode(' \t '), '`  \t  `');
    });
  });

  group('a code span holding backticks', () {
    test('is fenced by a longer run', () {
      expect(_exportCode('a`b'), '`` a`b ``');
      expect(_exportCode('a``b'), '``` a``b ```');
      expect(_exportCode('`a`'), '`` `a` ``');
    });

    test('is read from a longer run', () {
      expect(_runs('``a`b``'), [('a`b', _code)]);
      expect(_runs('x `` ` `` y'), [('x ', 0), ('`', _code), (' y', 0)]);
      expect(_runs('`` `a` ``'), [('`a`', _code)]);
      expect(_runs('`a``b`'), [('a``b', _code)]);
    });

    test('round-trips', () {
      for (final content in ['a`b', 'a``b', '`a`', ' x ', '`']) {
        final markdown = _exportCode(content);
        expect(_runs(markdown), [(content, _code)], reason: markdown);
      }
    });
  });

  test('one space at each end is stripped on import', () {
    expect(_runs('` a `'), [('a', _code)]);
  });

  test('a run with no closer of its length is text', () {
    expect(_runs('a ``b` c'), [('a ``b` c', 0)]);
  });

  test('a delimiter inside a code span does not close emphasis', () {
    expect(_runs('*a `*` b*'), [
      ('a ', TextFormat.italic.bit),
      ('*', TextFormat.italic.bit | _code),
      (' b', TextFormat.italic.bit),
    ]);
  });
}

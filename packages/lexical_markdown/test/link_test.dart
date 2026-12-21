// Links: which text is a link, what its destination and title are, and how
// they go back out so that they read back the same.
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

/// The first block's inline content: `('text', text, format)` for text and
/// `('link', url|title, label)` for a link.
List<(String, String, Object?)> _inline(String markdown) =>
    _from(markdown).read(() {
      final block = $getRoot().getFirstChild()! as ElementNode;
      return [
        for (final child in block.children)
          if (child is LinkNode)
            (
              'link',
              child.title == null ? child.url : '${child.url}|${child.title}',
              child.getTextContent(),
            )
          else
            ('text', child.getTextContent(), (child as TextNode).getFormat()),
      ];
    });

/// Exports a paragraph built from [build], and reads the export back.
(String, LexicalEditor) _exportAndBack(List<LexicalNode> Function() build) {
  final editor = _editor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..append($createParagraphNode()..appendAll(build()));
  }, discrete: true);
  final markdown = _to(editor);
  return (markdown, _from(markdown));
}

/// The document's JSON without keys, for comparing two editors.
Object? _shape(LexicalEditor editor) => editor.toJson();

LinkNode _link(String url, String label, {String? title}) =>
    $createLinkNode(url, title: title)..append($createTextNode(label));

void main() {
  // Upstream: meta/lexical#9093
  group('a destination with parentheses', () {
    test('a balanced pair is part of the URL', () {
      expect(
        _inline(
          '[Ruby](https://en.wikipedia.org/wiki/Ruby_(programming_language))',
        ),
        [
          (
            'link',
            'https://en.wikipedia.org/wiki/Ruby_(programming_language)',
            'Ruby',
          ),
        ],
      );
    });

    test('a pair in the middle does not end the link', () {
      expect(
        _inline(
          '[a](https://example.com/a(b)c) and [d](https://example.com/d)',
        ),
        [
          ('link', 'https://example.com/a(b)c', 'a'),
          ('text', ' and ', 0),
          ('link', 'https://example.com/d', 'd'),
        ],
      );
    });

    test('an escaped parenthesis is a character of the URL', () {
      expect(_inline(r'[a](https://example.com/a\)b)'), [
        ('link', 'https://example.com/a)b', 'a'),
      ]);
    });

    test('a pointy destination may hold a space', () {
      expect(_inline('[a](<https://example.com/a b>)'), [
        ('link', 'https://example.com/a b', 'a'),
      ]);
      expect(_inline('[a](<https://example.com/a b> "t")'), [
        ('link', 'https://example.com/a b|t', 'a'),
      ]);
    });

    test('a pointy destination is read without its brackets', () {
      expect(_inline('[a](</uri>)'), [('link', '/uri', 'a')]);
    });

    test('an empty destination is a link to nothing', () {
      expect(_inline('[a]()'), [('link', '', 'a')]);
      expect(_inline('[a](<>)'), [('link', '', 'a')]);
    });

    test('a space in a raw destination is not a link', () {
      expect(_inline('[a](b c)'), [('text', '[a](b c)', 0)]);
    });

    test('whitespace around the destination is allowed', () {
      expect(_inline('[a]( u )'), [('link', 'u', 'a')]);
    });
  });

  // Upstream: meta/lexical#9464
  group('a title', () {
    test('in each of its three spellings', () {
      expect(_inline('[a](u "t")'), [('link', 'u|t', 'a')]);
      expect(_inline("[a](u 't')"), [('link', 'u|t', 'a')]);
      expect(_inline('[a](u (t))'), [('link', 'u|t', 'a')]);
      expect(_inline('[a](u "t" )'), [('link', 'u|t', 'a')]);
    });

    test('with escaped quotes', () {
      expect(_inline(r'[a](u "t \"q\"")'), [('link', 'u|t "q"', 'a')]);
    });
  });

  // Upstream: meta/lexical#9131
  group('brackets before a link', () {
    test('an unmatched opener stays text outside the link', () {
      expect(_inline('[h[ello](https://lexical.dev)'), [
        ('text', '[h', 0),
        ('link', 'https://lexical.dev', 'ello'),
      ]);
    });

    test('the text left outside keeps its format', () {
      expect(_inline('*[h[ello](https://lexical.dev)*'), [
        ('text', '[h', TextFormat.italic.bit),
        ('link', 'https://lexical.dev', 'ello'),
      ]);
    });

    test('a balanced pair inside the label is part of it', () {
      expect(_inline('[a [b] c](u)'), [('link', 'u', 'a [b] c')]);
    });

    test('an escaped bracket in the label is part of it', () {
      expect(_inline(r'[a\]b](u)'), [('link', 'u', 'a]b')]);
    });

    test('an escaped opener is no link at all', () {
      expect(_inline(r'\[x](y)'), [('text', '[x](y)', 0)]);
    });
  });

  // Upstream: meta/lexical#9464
  group('a destination and a title go out so that they read back', () {
    final cases = <(String, String?, String)>[
      (
        'https://en.wikipedia.org/wiki/Ruby_(programming_language)',
        null,
        r'[a](https://en.wikipedia.org/wiki/Ruby_\(programming_language\))',
      ),
      ('https://x.com/a b', null, '[a](<https://x.com/a b>)'),
      ('https://x.com/a)b', null, r'[a](https://x.com/a\)b)'),
      ('', null, '[a](<>)'),
      ('u', 'say "hi"', r'[a](u "say \"hi\"")'),
      ('https://x.com/?a=1&b=2', null, '[a](https://x.com/?a=1&b=2)'),
      (
        'https://x.com/?q=1&amp;r=2',
        null,
        '[a](https://x.com/?q=1&#38;amp;r=2)',
      ),
      (r'C:\temp', null, r'[a](C:\\temp)'),
      ('<x>', null, r'[a](\<x>)'),
    ];
    for (final (url, title, expected) in cases) {
      test('"$url"${title == null ? '' : ' "$title"'}', () {
        final (markdown, back) = _exportAndBack(
          () => [_link(url, 'a', title: title)],
        );
        expect(markdown, expected);
        final link = back.read(
          () =>
              ($getRoot().getFirstChild()! as ElementNode).getFirstChild()
                  as LinkNode?,
        );
        expect(back.read(() => (link?.url, link?.title)), (url, title));
      });
    }
  });

  // Upstream: meta/lexical#9481, meta/lexical#9600
  group('a literal bracket', () {
    final cases = <(String, String)>[
      ('[x](y)', '[x&#93;(y)'),
      ('![alt](src)', '![alt&#93;(src)'),
      ('see [1]', 'see [1]'),
      ('a [b] c', 'a [b] c'),
      ('array[0]', 'array[0]'),
      // A link reference definition to a CommonMark reader.
      ('[label]: x', '[label&#93;: x'),
      ('a [x]: b', 'a [x]: b'),
    ];
    for (final (text, expected) in cases) {
      test('"$text" is escaped only where it would start a link', () {
        final (markdown, back) = _exportAndBack(() => [$createTextNode(text)]);
        expect(markdown, expected);
        expect(back.read(() => $getRoot().getTextContent()), text);
        expect(
          back.read(
            () => ($getRoot().getFirstChild()! as ElementNode).children
                .whereType<LinkNode>()
                .length,
          ),
          0,
        );
      });
    }

    test('a bullet item that starts with a box stays a bullet item', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append(
            $createListNode(ListType.bullet)..append(
              $createListItemNode()..append($createTextNode('[ ] kein Haken')),
            ),
          );
      }, discrete: true);
      final markdown = _to(editor);
      expect(markdown, '- [ &#93; kein Haken');
      expect(_shape(_from(markdown)), _shape(editor));
    });

    test('a label with a pair that would read as a link keeps it text', () {
      final (markdown, back) = _exportAndBack(() => [_link('u', 'a [b](c) d')]);
      expect(markdown, '[a &#91;b&#93;(c) d](u)');
      expect(
        back.read(
          () =>
              (($getRoot().getFirstChild()! as ElementNode).getFirstChild()!
                      as LinkNode)
                  .getTextContent(),
        ),
        'a [b](c) d',
      );
    });

    test('an unmatched bracket in a label is escaped', () {
      final (markdown, back) = _exportAndBack(() => [_link('u', 'a]b')]);
      expect(markdown, '[a&#93;b](u)');
      expect(
        back.read(
          () =>
              (($getRoot().getFirstChild()! as ElementNode).getFirstChild()
                      as LinkNode?)
                  ?.getTextContent(),
        ),
        'a]b',
      );
    });
  });
}

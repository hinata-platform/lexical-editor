// Format markers on export: where they open, where they close, and what
// happens to the whitespace beside them.
//
// Upstream: meta/lexical#9420. The expected strings are upstream's own test
// table, and each was checked against @lexical/markdown 0.54.0 run headless
// on the same document.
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

/// Exports a paragraph built from [build].
String _export(List<LexicalNode> Function() build) {
  final editor = _editor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..append($createParagraphNode()..appendAll(build()));
  }, discrete: true);
  return _to(editor);
}

TextNode _t(String text, int format) =>
    $createTextNode(text)..setFormat(format);

/// Every non-whitespace character with its format and link URL. Whitespace
/// is left out: a marker cannot wrap it (CommonMark flanking), so a formatted
/// space legitimately comes back plain.
List<(String, int, String?)> _chars(LexicalEditor editor) => editor.read(() {
  final chars = <(String, int, String?)>[];
  void walk(LexicalNode node, String? url) {
    if (node is TextNode) {
      for (final char in node.getTextContent().split('')) {
        if (char.trim().isNotEmpty) chars.add((char, node.getFormat(), url));
      }
    } else if (node is ElementNode) {
      final inner = node is LinkNode ? node.url : url;
      for (final child in node.children) {
        walk(child, inner);
      }
    }
  }

  walk($getRoot(), null);
  return chars;
});

final int _bold = TextFormat.bold.bit;
final int _italic = TextFormat.italic.bit;
final int _strike = TextFormat.strikethrough.bit;
final int _code = TextFormat.code.bit;

void main() {
  group('formatted whitespace-only text', () {
    for (final original in [
      '**_a_ [b](u)**',
      '**_a_ [b](u) c**',
      '**a [b](u)**',
    ]) {
      test('"$original" round-trips with a stable export', () {
        final first = _from(original);
        final chars = _chars(first);
        // Not vacuous: every delimiter was consumed and the link was parsed.
        expect(chars.any((c) => c.$1 == '*' || c.$1 == '_'), isFalse);
        expect(chars.any((c) => c.$3 != null), isTrue);

        final exported = _to(first);
        final second = _from(exported);
        expect(_chars(second), chars);
        expect(_to(second), exported);
      });
    }

    final cases = <(String, List<LexicalNode> Function(), String)>[
      (
        'closes before unformatted text',
        () => [_t('a', _bold | _italic), _t(' ', _bold), _t('b', 0)],
        '***a*** b',
      ),
      (
        'closes at the end of a link',
        () => [
          $createLinkNode('u')
            ..append(_t('a', _bold | _italic))
            ..append(_t(' ', _bold)),
          _t('c', 0),
        ],
        '[***a*** ](u)c',
      ),
      (
        'closes before consecutive formatted spaces',
        () => [
          _t('a', _bold),
          _t(' ', _bold | _italic),
          _t(' ', _bold | _strike),
          _t('c', 0),
        ],
        '**a**  c',
      ),
      (
        'closes before the trailing space of the text it formats',
        () => [_t('a ', _bold), _t(' ', _bold | _italic), _t('c', 0)],
        '**a**  c',
      ),
      (
        'does not reopen a tag it kept open',
        () => [_t('a', _bold), _t(' ', _bold | _italic), _t('c', _bold)],
        '**a c**',
      ),
      (
        'keeps a tag open across consecutive formatted spaces',
        () => [
          _t('a', _bold),
          _t(' ', _bold | _italic),
          _t(' ', _bold | _strike),
          _t('c', _bold),
        ],
        '**a  c**',
      ),
      (
        'leaves the formats of inline code that holds only a space off',
        () => [_t('a', 0), _t(' ', _bold | _code), _t('b', 0)],
        'a` `b',
      ),
      (
        'keeps an outer format open around an inner one',
        () => [_t('x', _bold), _t('y', _bold | _italic), _t('z', _bold)],
        '**x*y*z**',
      ),
      (
        'closes the inner format first when both end',
        () => [_t('a', _bold), _t('x', _bold | _italic), _t('y', _italic)],
        '**a*x****y*',
      ),
      (
        'keeps the outer one open when only the inner one ends',
        () => [_t('a', _bold | _italic), _t(' b', _bold)],
        '***a* b**',
      ),
      (
        'moves the space beside a format outside its markers',
        () => [_t('bold ', _bold), _t('plain', 0)],
        '**bold** plain',
      ),
      (
        'moves a leading space outside too',
        () => [_t(' lead', _bold)],
        ' **lead**',
      ),
      (
        'writes formatted spaces between plain text as spaces',
        () => [_t('a', 0), _t('  ', _bold), _t('b', 0)],
        'a  b',
      ),
      (
        'closes before a link and opens again inside it',
        () => [
          _t('a ', _bold),
          $createLinkNode('u')..append(_t('b', _bold)),
          _t(' c', _bold),
        ],
        '**a** [**b**](u) **c**',
      ),
    ];
    for (final (name, build, expected) in cases) {
      test(name, () => expect(_export(build), expected));
    }

    // Upstream: meta/lexical#9420 keeps this linear.
    test('a long stretch of formatted whitespace exports in linear time', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()..appendAll([
              _t('x', _bold),
              for (var i = 0; i < 20000; i++)
                _t(' ', i.isEven ? _bold : _bold | _italic),
              _t('y', _bold),
            ]),
          );
      }, discrete: true);
      final stopwatch = Stopwatch()..start();
      final markdown = _to(editor);
      stopwatch.stop();
      expect(markdown, '**x${' ' * 20000}y**');
      // Walked again from every run, this took seconds; remembered, it takes
      // milliseconds.
      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
    });

    test('an italic space alone does not become a list item', () {
      // `*  *` on its own line is a bullet holding an asterisk.
      final markdown = _export(() => [_t('  ', _italic)]);
      expect(markdown.contains('*'), isFalse);
    });
  });
}

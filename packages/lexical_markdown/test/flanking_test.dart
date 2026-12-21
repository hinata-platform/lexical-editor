// Which delimiter runs open and close emphasis: CommonMark's flanking rules,
// with Unicode punctuation and whitespace.
//
// Upstream: meta/lexical#9430. The cases are upstream's own (each matches
// what micromark produces), and each was checked against
// @lexical/markdown 0.54.0 run headless on the same input.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_markdown/lexical_markdown.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

LexicalEditor _from(String markdown) {
  final editor = LexicalEditor(
    nodes: [...richTextNodes, ...listNodes, ...linkNodes, ...codeNodes],
  );
  editor.update(() {
    $convertFromMarkdown(markdown, transformers: defaultMarkdownTransformers);
  }, discrete: true);
  return editor;
}

String _to(LexicalEditor editor) => editor.read(
  () => $convertToMarkdown(transformers: defaultMarkdownTransformers),
);

/// Every text node in document order, with `bold`, `italic`, both or `plain`.
List<(String, String)> _runs(String markdown) => _from(markdown).read(() {
  final runs = <(String, String)>[];
  void walk(LexicalNode node) {
    if (node is TextNode) {
      final formats = [
        if (node.hasFormat(TextFormat.bold)) 'bold',
        if (node.hasFormat(TextFormat.italic)) 'italic',
      ];
      runs.add((
        node.getTextContent(),
        formats.isEmpty ? 'plain' : formats.join(' '),
      ));
    } else if (node is ElementNode) {
      node.children.forEach(walk);
    }
  }

  walk($getRoot());
  return runs;
});

const String _enDash = '\u2013'; // Pd
const String _leftQuote = '\u201C'; // Pi
const String _rightQuote = '\u201D'; // Pf
const String _lowQuote = '\u201E'; // Ps
const String _euro = '\u20AC'; // Sc
const String _eAcute = '\u00E9'; // Ll, a letter
const String _cyrillicBe = '\u0431'; // Ll, a letter
const String _grinning = '\u{1F600}'; // So, outside the BMP
const String _here = '[here](https://example.com)';

void main() {
  group('Unicode punctuation beside a delimiter run', () {
    final cases = <(String, List<(String, String)>)>[
      (
        'See $_enDash**$_here** now.',
        [('See $_enDash', 'plain'), ('here', 'bold'), (' now.', 'plain')],
      ),
      (
        'See $_leftQuote**$_here**$_rightQuote now.',
        [
          ('See $_leftQuote', 'plain'),
          ('here', 'bold'),
          ('$_rightQuote now.', 'plain'),
        ],
      ),
      (
        'See $_lowQuote**$_here**$_leftQuote now.',
        [
          ('See $_lowQuote', 'plain'),
          ('here', 'bold'),
          ('$_leftQuote now.', 'plain'),
        ],
      ),
      (
        'See $_euro**$_here** now.',
        [('See $_euro', 'plain'), ('here', 'bold'), (' now.', 'plain')],
      ),
      (
        'See **$_here**${_enDash}now.',
        [('See ', 'plain'), ('here', 'bold'), ('${_enDash}now.', 'plain')],
      ),
      (
        'See $_enDash*$_here* now.',
        [('See $_enDash', 'plain'), ('here', 'italic'), (' now.', 'plain')],
      ),
      (
        'See ${_enDash}_${_here}_ now.',
        [('See $_enDash', 'plain'), ('here', 'italic'), (' now.', 'plain')],
      ),
      (
        'See ${_enDash}__${_here}__ now.',
        [('See $_enDash', 'plain'), ('here', 'bold'), (' now.', 'plain')],
      ),
      (
        'See -**$_here** now.',
        [('See -', 'plain'), ('here', 'bold'), (' now.', 'plain')],
      ),
      (
        'See **$_here** now.',
        [('See ', 'plain'), ('here', 'bold'), (' now.', 'plain')],
      ),
      ('a**b**', [('a', 'plain'), ('b', 'bold')]),
      ('**a**b', [('a', 'bold'), ('b', 'plain')]),
      ('snake_case_word', [('snake_case_word', 'plain')]),
    ];
    for (final (markdown, runs) in cases) {
      test('imports "$markdown"', () => expect(_runs(markdown), runs));
    }

    test('a bold link exports without escaped asterisks', () {
      expect(
        _to(_from('See $_enDash**$_here** now.')),
        'See $_enDash[**here**](https://example.com) now.',
      );
      expect(
        _to(_from('See $_leftQuote**$_here**$_rightQuote now.')),
        'See $_leftQuote[**here**](https://example.com)$_rightQuote now.',
      );
    });
  });

  group('whitespace and words beside a delimiter run', () {
    final cases = <(String, List<(String, String)>)>[
      // An underscore inside a word is a character: identifiers and file
      // names are written that way.
      ('snake_case_name', [('snake_case_name', 'plain')]),
      ('foo_bar_', [('foo_bar_', 'plain')]),
      ('_foo_bar', [('_foo_bar', 'plain')]),
      ('foo__bar__', [('foo__bar__', 'plain')]),
      // An asterisk may open and close inside a word.
      ('foo*bar*', [('foo', 'plain'), ('bar', 'italic')]),
      ('2*3*4', [('2', 'plain'), ('3', 'italic'), ('4', 'plain')]),
      // A run of the same delimiter nests rather than closing early.
      (
        '*a **b** c*',
        [('a ', 'italic'), ('b', 'bold italic'), (' c', 'italic')],
      ),
      ('__init__', [('init', 'bold')]),
    ];
    for (final (markdown, runs) in cases) {
      test('imports "$markdown"', () => expect(_runs(markdown), runs));
    }
  });

  // CommonMark, and Lexical 0.54, read the `*` runs of these lines as text:
  // each one sits between a letter and punctuation, or beside whitespace.
  // Earlier versions of this package wrote exactly such lines for formatted
  // text, `**Hallo **Welt` for bold `Hallo ` before `Welt`, and read them as
  // formatted. Documents stored that way keep their formatting: a line whose
  // `*` and `~` runs stay unpaired under CommonMark's rules is read as those
  // versions read it when that pairs more of them. Markdown written now never
  // needs it (see punctuation_test.dart).
  group('lines written by earlier versions read as they did', () {
    final cases = <(String, List<(String, String)>)>[
      ('**Hallo **Welt', [('Hallo ', 'bold'), ('Welt', 'plain')]),
      ('Hallo** Welt**', [('Hallo', 'plain'), (' Welt', 'bold')]),
      (
        'x* kursiv *y',
        [('x', 'plain'), (' kursiv ', 'italic'), ('y', 'plain')],
      ),
      ('**Ende.**Weiter', [('Ende.', 'bold'), ('Weiter', 'plain')]),
      ('$_eAcute**$_here**', [(_eAcute, 'plain'), ('here', 'bold')]),
      ('$_cyrillicBe**$_here**', [(_cyrillicBe, 'plain'), ('here', 'bold')]),
      ('a**$_grinning**', [('a', 'plain'), (_grinning, 'bold')]),
      ('**$_grinning**a', [(_grinning, 'bold'), ('a', 'plain')]),
      ('a * b * c', [('a ', 'plain'), (' b ', 'italic'), (' c', 'plain')]),
      ('**[a](u)**x', [('a', 'bold'), ('x', 'plain')]),
      ('a**“b”**c', [('a', 'plain'), ('“b”', 'bold'), ('c', 'plain')]),
      ('**y“\ufe00**b', [('y“\ufe00', 'bold'), ('b', 'plain')]),
      (
        'x **(b)**\u{e0100}',
        [('x ', 'plain'), ('(b)', 'bold'), ('\u{e0100}', 'plain')],
      ),
      // `_` was never written for a format, and stays as CommonMark reads it.
      ('snake_case_name', [('snake_case_name', 'plain')]),
    ];
    for (final (markdown, runs) in cases) {
      test('imports "$markdown"', () => expect(_runs(markdown), runs));
    }
  });

  // Upstream: meta/lexical#9420, which this case needs flanking for.
  test('"*a **b** [c](u)*" round-trips with a stable export', () {
    final first = _from('*a **b** [c](u)*');
    final exported = _to(first);
    // A marker cannot wrap a lone space, so it comes back plain; every other
    // character keeps its format.
    List<(String, String)> visible(String markdown) =>
        _runs(markdown).where((run) => run.$1.trim().isNotEmpty).toList();
    expect(visible(exported), visible('*a **b** [c](u)*'));
    expect(_to(_from(exported)), exported);
  });
}

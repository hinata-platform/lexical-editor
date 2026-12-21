// Emphasis beside CJK text and variation selectors, and the character
// references export writes so that a marker beside punctuation still opens
// and closes.
//
// Upstream: meta/lexical#9735 (and the export side of meta/lexical#9430).
// Lexical 0.54 imports with the CommonMark CJK-friendly amendment by default
// and exports for strict CommonMark readers; the cases are upstream's own
// (`MarkdownPunctuation.test.ts`), with the default modes' columns.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_markdown/lexical_markdown.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

const int _bold = 1;
const int _italic = 2;
const int _strike = 4;

typedef _Runs = List<(String, int)>;

LexicalEditor _editor() => LexicalEditor(
  nodes: [...richTextNodes, ...listNodes, ...linkNodes, ...codeNodes],
);

_Runs _importRuns(String markdown) {
  final editor = _editor();
  editor.update(() {
    $convertFromMarkdown(markdown, transformers: defaultMarkdownTransformers);
  }, discrete: true);
  return editor.read(() {
    final runs = <(String, int)>[];
    void walk(LexicalNode node) {
      if (node is TextNode) {
        runs.add((node.getTextContent(), node.getFormat()));
      } else if (node is ElementNode) {
        node.children.forEach(walk);
      }
    }

    walk($getRoot());
    return runs;
  });
}

String _exportRuns(_Runs runs) => _exportFrom(_editorWith(runs));

String _exportFrom(LexicalEditor editor) => editor.read(
  () => $convertToMarkdown(transformers: defaultMarkdownTransformers),
);

LexicalEditor _editorWith(_Runs runs) {
  final editor = _editor();
  editor.update(() {
    final paragraph = $createParagraphNode();
    for (final (text, format) in runs) {
      paragraph.append($createTextNode(text)..setFormat(format));
    }
    $getRoot()
      ..clear()
      ..append(paragraph);
  }, discrete: true);
  return editor;
}

void main() {
  group('import reads emphasis beside CJK text as its writer meant', () {
    final cases = <(String, _Runs)>[
      ('**你好。**世界', [('你好。', _bold), ('世界', 0)]),
      ('中文**「强调」**', [('中文', 0), ('「强调」', _bold)]),
      ('~~你好。~~세계', [('你好。', _strike), ('세계', 0)]),
      // An ideographic variation selector before a marker counts as CJK.
      ('葛\u{e0100}**(a)**', [('葛\u{e0100}', 0), ('(a)', _bold)]),
      // Before a marker, a variation selector reads as what it varies.
      ('a“\ufe00**(b)**', [('a“\ufe00', 0), ('(b)', _bold)]),
      // U+FE01 asks a quotation mark to show full width, as CJK punctuation;
      // another selector leaves it punctuation that is not CJK.
      ('**y“\ufe01**b', [('y“\ufe01', _bold), ('b', 0)]),
      // A selector after a character outside the Basic Multilingual Plane
      // varies all of it.
      ('\u{20000}\ufe0e**(y**', [('\u{20000}\ufe0e', 0), ('(y', _bold)]),
      // A selector that starts the line varies nothing.
      ('\ufe0e**y**', [('\ufe0e', 0), ('y', _bold)]),
      (
        'x ~~Done \u2714\ufe0e~~ y',
        [('x ', 0), ('Done \u2714\ufe0e', _strike), (' y', 0)],
      ),
      ('~~a.\ufe00~~', [('a.\ufe00', _strike)]),
      ('__「a」__世', [('__「a」__世', 0)]),
      // U+1100, the first Hangul jamo, is CJK.
      ('x **(b)**\u1100', [('x ', 0), ('(b)', _bold), ('\u1100', 0)]),
    ];
    for (final (markdown, runs) in cases) {
      test('imports ${_show(markdown)}', () {
        expect(_importRuns(markdown), runs);
      });
    }
  });

  group('export writes a reference where a marker needs one', () {
    final cases = <(_Runs, String)>[
      ([('你好。', _bold), ('世界', 0)], '**你好。**&#19990;界'),
      ([('中文', 0), ('「强调」', _bold)], '中&#25991;**「强调」**'),
      ([('你好。', _strike), ('세계', 0)], '~~你好。~~&#49464;계'),
      ([('a', 0), ('“b”', _bold)], '&#97;**“b”**'),
      // A variation selector that starts a piece varies what the piece
      // before it ends with, here a marker.
      ([('x', 0), ('\ufe0e', _italic), ('b', 0)], 'x*\ufe0e*&#98;'),
      ([('\u00a9\ufe0e', _bold), ('2024', 0)], '**\u00a9\ufe0e**&#50;024'),
      ([('\ufe00', _bold), ('b?계', _italic)], '**&#65024;***&#98;?계*'),
      // A selector after a character written as a reference varies its `;`.
      (
        [('\u3002', _bold | _strike), ('0\ufe0e', _bold), ('\ufe00x', 0)],
        '**~~\u3002~~&#48;\ufe0e**&#65024;x',
      ),
      (
        [('\u3002', _strike), ('a\ufe0eb\ufe0e', 0), ('“y”', _bold)],
        '~~\u3002~~&#97;\ufe0eb&#65038;**“y”**',
      ),
      // Every common reader takes a vertical tab as whitespace.
      ([('p\v', 0), ('.', _bold), ('\vq', 0)], 'p\v**.**\vq'),
      // A selector before a closing `~~` goes out as a reference.
      (
        [('x ', 0), ('Done \u2714\ufe0e', _strike), ('next', 0)],
        'x ~~Done \u2714&#65038;~~&#110;ext',
      ),
      // micromark without the CJK-friendly extension reads a character
      // outside the Basic Multilingual Plane as two letters.
      ([('x\u{1F600}', 0), ('。y', _bold), ('z', 0)], 'x&#128512;**。y**z'),
      // U+0000 reads as the U+FFFD that readers replace it with.
      ([('a\x00', _bold), ('b', 0)], '**a\x00**&#98;'),
      (
        [('a\x00\ufe0e', 0), ('“x”', _bold), (' b', 0)],
        'a\x00&#65038;**“x”** b',
      ),
      ([('x\x00\ufe0e', _bold), ('b', 0)], '**x\x00\ufe0e**&#98;'),
    ];
    for (final (runs, markdown) in cases) {
      test('exports $runs as ${_show(markdown)} and reads it back', () {
        expect(_exportRuns(runs), markdown);
        expect(_importRuns(markdown), runs);
      });
    }
  });

  // Upstream: meta/lexical#9414. The backslash is ASCII punctuation too.
  group('a backslash beside a marker', () {
    final imports = <(String, _Runs)>[
      ('**a.**\\x', [('a.', _bold), ('\\x', 0)]),
      ('\\\\_a_', [('\\', 0), ('a', _italic)]),
      ('snake_case\\_x', [('snake_case_x', 0)]),
      ('a_b_\\c', [('a_b_\\c', 0)]),
      ('\\_a_', [('_a_', 0)]),
      ('_a\\_', [('_a_', 0)]),
    ];
    for (final (markdown, runs) in imports) {
      test('imports ${_show(markdown)}', () {
        expect(_importRuns(markdown), runs);
      });
    }

    test('**a.**\\x round-trips', () {
      expect(_exportRuns(_importRuns('**a.**\\x')), '**a.**\\\\x');
    });

    // Escaping the first formatted character puts a backslash next to the
    // opening marker, so the letter before it needs a character reference.
    final exports = <(_Runs, String)>[
      ([('a', 0), ('_x', _bold)], '&#97;**\\_x**'),
      ([('a', 0), ('*x', _italic)], '&#97;*\\*x*'),
      ([('a', 0), ('~x', _strike)], '&#97;~~\\~x~~'),
      ([('a', 0), ('\\x', _bold)], '&#97;**\\\\x**'),
    ];
    for (final (runs, markdown) in exports) {
      test('exports $runs as ${_show(markdown)} and reads it back', () {
        expect(_exportRuns(runs), markdown);
        expect(_importRuns(markdown), runs);
      });
    }
  });

  // Upstream: meta/lexical#9420, meta/lexical#9988 — export stays linear.
  test('exports a long paragraph of one-character pieces', () {
    final runs = <(String, int)>[
      for (var i = 0; i < 4000; i++) ('${i % 10}', i.isOdd ? _bold : _italic),
    ];
    expect(_exportRuns(runs), startsWith('*0***1***2*'));
  });
}

String _show(String text) => text.runes
    .map(
      (rune) => rune < 0x20 || (rune >= 0xfe00 && rune <= 0xfe0f)
          ? '\\u{${rune.toRadixString(16)}}'
          : String.fromCharCode(rune),
    )
    .join();

// HTML import and export fixes upstream Lexical made between 0.49 and 0.54,
// translated from its own tests. Where an expectation is a document, it is
// the one real Lexical 0.48 and 0.54 produce for the same HTML.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_html/lexical_html.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(
  nodes: [...richTextNodes, ...listNodes, ...linkNodes, ...codeNodes],
);

LexicalEditor _parse(
  String html, {
  HtmlImportLimits limits = HtmlImportLimits.defaults,
}) {
  final editor = _editor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..appendAll($generateNodesFromHtml(html, limits: limits));
  }, discrete: true);
  return editor;
}

String _export(LexicalEditor editor) => editor.read($generateHtmlFromNodes);

/// Each block as its children's types, a text node as its text.
List<List<String>> _blocks(LexicalEditor editor) => editor.read(
  () => [
    for (final block in $getRoot().children.cast<ElementNode>())
      [
        for (final child in block.children)
          child is TextNode && child.type == 'text'
              ? child.getTextContent()
              : child.type,
      ],
  ],
);

List<(String, bool)> _texts(LexicalEditor editor, TextFormat format) =>
    editor.read(
      () => [
        for (final node in $getRoot().getAllTextNodes().cast<TextNode>())
          (node.getTextContent(), node.hasFormat(format)),
      ],
    );

void main() {
  // Upstream: facebook/lexical#8765
  group('a trailing line break', () {
    test('is exported with a terminating break, so it renders', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..appendAll([$createTextNode('a'), $createLineBreakNode()]),
          );
      }, discrete: true);
      expect(
        _export(editor),
        '<p>a<br><br data-lexical-managed-linebreak="true"></p>',
      );
    });

    test('survives an HTML round trip', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..appendAll([$createTextNode('a'), $createLineBreakNode()]),
          );
      }, discrete: true);
      expect(_blocks(_parse(_export(editor))), [
        ['a', 'linebreak'],
      ]);
    });

    test(
      'a break that ends a block is not rendered, so it is not imported',
      () {
        // Lexical 0.48 and 0.54: <p>a<br></p> is a paragraph holding "a".
        expect(_blocks(_parse('<p>a<br></p>')), [
          ['a'],
        ]);
        expect(_blocks(_parse('<p>a<br><br></p>')), [
          ['a', 'linebreak'],
        ]);
      },
    );

    test('a break alone in a block is an empty block', () {
      // Lexical 0.48 and 0.54: <p><br></p> is an empty paragraph.
      expect(_blocks(_parse('<p><br></p>')), [<String>[]]);
    });

    test('an empty paragraph survives an HTML round trip', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..appendAll([
            $createParagraphNode()..append($createTextNode('a')),
            $createParagraphNode(),
            $createParagraphNode()..append($createTextNode('b')),
          ]);
      }, discrete: true);
      expect(_blocks(_parse(_export(editor))), [
        ['a'],
        <String>[],
        ['b'],
      ]);
    });

    test('HTML Lexical 0.54 exports reads back as it wrote it', () {
      expect(
        _blocks(
          _parse('<p>a<br><br data-lexical-managed-linebreak="true"></p>'),
        ),
        [
          ['a', 'linebreak'],
        ],
      );
    });
  });

  // Upstream: facebook/lexical#9744
  group('the spaces around an inline tag stay', () {
    for (final tag in const [
      'bdi',
      'bdo',
      'big',
      'data',
      'dfn',
      'font',
      'nobr',
      'small',
      'strike',
    ]) {
      test('<$tag>', () {
        expect(
          _parse(
            '<p>is <$tag>old</$tag> now</p>',
          ).read(() => $getRoot().getTextContent()),
          'is old now',
        );
      });
    }

    test('<font> is read as <span> is, between blocks too', () {
      // Upstream's fix makes <font> an inline tag like <span>. Lexical breaks
      // the line at the empty <div> in both (a linebreak node); this port
      // drops an empty <div>, for both alike. That difference predates 0.49.
      expect(
        _blocks(_parse('<div><font>a</font><div></div><font>b</font></div>')),
        _blocks(_parse('<div><span>a</span><div></div><span>b</span></div>')),
      );
    });
  });

  // Upstream: facebook/lexical#9919. Word for the web writes each run as a
  // styled <span> around another <span> holding the text.
  group('a <span> around another <span> keeps its formats', () {
    for (final (style, format) in const [
      ('font-weight: bold', TextFormat.bold),
      ('font-style: italic', TextFormat.italic),
      ('text-decoration: underline', TextFormat.underline),
      ('text-decoration: line-through', TextFormat.strikethrough),
    ]) {
      test(style, () {
        final editor = _parse(
          '<p>a <span style="$style"><span class="run">b</span></span> c</p>',
        );
        expect(_texts(editor, format), [
          ('a ', false),
          ('b', true),
          (' c', false),
        ]);
      });
    }

    test('nested <span>s combine their formats', () {
      final editor = _parse(
        '<p><span style="font-style: italic">'
        '<span style="font-weight: bold">b</span></span></p>',
      );
      expect(_texts(editor, TextFormat.italic), [('b', true)]);
      expect(_texts(editor, TextFormat.bold), [('b', true)]);
    });

    test('an inner font-weight: normal keeps the outer bold', () {
      final editor = _parse(
        '<p><span style="font-weight: bold">'
        '<span style="font-weight: normal">x</span></span></p>',
      );
      expect(_texts(editor, TextFormat.bold), [('x', true)]);
    });

    test('the next span does not take the bold', () {
      final editor = _parse(
        '<p><span style="font-weight: bold"><span>a</span></span>'
        '<span><span>b</span></span></p>',
      );
      expect(_texts(editor, TextFormat.bold), [('a', true), ('b', false)]);
    });
  });

  // Upstream: facebook/lexical#9957. Upstream overflowed the call stack once
  // a block held more nodes than a call takes as arguments (about 131,072 on
  // Node). This port's limits bound an import by default; raised, the same
  // HTML has to import whole.
  group('a block with more nodes than a call takes as arguments', () {
    const lines = 70000;
    const limits = HtmlImportLimits(maxNodes: 1000000);

    test('a Google Docs paragraph of $lines lines imports as one paragraph', () {
      final text = [for (var i = 0; i < lines; i++) 'line $i'];
      final editor = _parse(
        '<b style="font-weight:normal;" id="docs-internal-guid-1"><p dir="ltr">'
        '${text.map((line) => '<span style="white-space:pre-wrap;">$line</span>').join('<span style="white-space:pre-wrap;"><br /></span>')}'
        '</p></b>',
        limits: limits,
      );
      editor.read(() {
        expect($getRoot().childrenSize, 1);
        final block = $getRoot().getFirstChild()! as ParagraphNode;
        expect(block.childrenSize, lines * 2 - 1);
        expect(block.getTextContent(), text.join('\n'));
        // The wrapper's normal font weight keeps the lines from turning bold.
        expect(
          (block.getFirstChild()! as TextNode).hasFormat(TextFormat.bold),
          isFalse,
        );
      });
    });

    test('a <pre> of $lines lines imports as one code block', () {
      final text = [for (var i = 0; i < lines; i++) 'line $i'].join('\n');
      final editor = _parse('<pre>$text</pre>', limits: limits);
      editor.read(() {
        expect($getRoot().childrenSize, 1);
        expect($getRoot().getFirstChild()!.getTextContent(), text);
      });
    });
  });

  // Upstream: facebook/lexical#9272
  test('the content of a <pre> becomes code lines: text, line breaks and '
      'tabs', () {
    // Lexical 0.48 and 0.54 alike: [text "a", linebreak, tab, text "b"].
    expect(_blocks(_parse('<pre>a\n\tb</pre>')), [
      ['a', 'linebreak', 'tab', 'b'],
    ]);
    expect(_blocks(_parse('<pre><code>x\ny</code></pre>')), [
      ['x', 'linebreak', 'y'],
    ]);
  });

  // Upstream: facebook/lexical#9272
  test("a code block's line breaks and tabs survive an HTML round trip", () {
    final editor = _editor();
    editor.update(() {
      $getRoot()
        ..clear()
        ..append(
          $createCodeNode('dart')..appendAll([
            $createCodeHighlightNode('a', 'keyword'),
            $createLineBreakNode(),
            $createTabNode(),
            $createCodeHighlightNode('b'),
            $createLineBreakNode(),
          ]),
        );
    }, discrete: true);
    final again = _parse(_export(editor));
    expect(_blocks(again), [
      ['a', 'linebreak', 'tab', 'b', 'linebreak'],
    ]);
  });

  // Upstream: facebook/lexical#9052 (issue #8915)
  group('the capitalization formats survive HTML', () {
    for (final format in const [
      TextFormat.lowercase,
      TextFormat.uppercase,
      TextFormat.capitalize,
    ]) {
      LexicalEditor seeded() {
        final editor = _editor();
        editor.update(() {
          $getRoot()
            ..clear()
            ..append(
              $createParagraphNode()
                ..append($createTextNode('Hello')..setFormat(format.bit)),
            );
        }, discrete: true);
        return editor;
      }

      test('the export writes text-transform for ${format.name}', () {
        expect(_export(seeded()), contains('text-transform: ${format.name}'));
      });

      test('the import restores ${format.name}', () {
        expect(_texts(_parse(_export(seeded())), format), [('Hello', true)]);
      });
    }

    test('text-transform: none clears an inherited capitalization format', () {
      final editor = _parse(
        '<p><span style="text-transform: uppercase">'
        '<span style="text-transform: none">Hello</span></span></p>',
      );
      expect(_texts(editor, TextFormat.uppercase), [('Hello', false)]);
    });

    test('an unrelated text-transform: none does not clear other formats', () {
      final editor = _parse(
        '<p><span style="font-weight: bold; text-transform: none;">'
        'Hello</span></p>',
      );
      expect(_texts(editor, TextFormat.bold), [('Hello', true)]);
      expect(_texts(editor, TextFormat.uppercase), [('Hello', false)]);
    });
  });

  // Upstream: facebook/lexical#9056
  group('a code block keeps its own attributes through HTML', () {
    test('data-language and data-theme are read, as Lexical writes them', () {
      final editor = _parse(
        '<pre data-language="javascript" data-theme="dark">x</pre>',
      );
      editor.read(() {
        final code = $getRoot().getFirstChild()! as CodeNode;
        expect(code.language, 'javascript');
        expect(code.theme, 'dark');
      });
    });

    test('the theme survives an HTML round trip', () {
      final editor = _editor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append(
            $createCodeNode('dart')
              ..setTheme('dark')
              ..append($createTextNode('x')),
          );
      }, discrete: true);
      _parse(_export(editor)).read(() {
        final code = $getRoot().getFirstChild()! as CodeNode;
        expect(code.language, 'dart');
        expect(code.theme, 'dark');
      });
    });
  });
}

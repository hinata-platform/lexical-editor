// Fenced code blocks: what lands in the block, and what goes back out.
//
// The expectations are upstream's own tests, translated, and were checked
// against @lexical/markdown 0.54.0 run headless on the same input.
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

String _roundTrip(String markdown) => _to(_from(markdown));

/// The first block's language and text, or `null` when it is not code.
({String? language, String text})? _code(String markdown) =>
    _from(markdown).read(() {
      final first = $getRoot().getFirstChild();
      if (first is! CodeNode) return null;
      return (language: first.language, text: first.getTextContent());
    });

/// The first block's children as `(type, text)`.
List<(String, String)> _children(String markdown) => _from(markdown).read(
  () => ($getRoot().getFirstChild()! as ElementNode).children
      .map((child) => (child.type, child.getTextContent()))
      .toList(),
);

void main() {
  // Upstream: meta/lexical#9911
  group('a code block holds line breaks and tabs as nodes', () {
    test('a line feed is a LineBreakNode, not text', () {
      expect(_children('```js\nconst a = 1;\n\nconst b = 2;\n```'), [
        ('text', 'const a = 1;'),
        ('linebreak', '\n'),
        ('linebreak', '\n'),
        ('text', 'const b = 2;'),
      ]);
    });

    test('a tab is a TabNode', () {
      expect(_children('```\nif (a) {\n\treturn;\n}\n```'), [
        ('text', 'if (a) {'),
        ('linebreak', '\n'),
        ('tab', '\t'),
        ('text', 'return;'),
        ('linebreak', '\n'),
        ('text', '}'),
      ]);
    });

    test('an unclosed fence is read the same way', () {
      expect(_children('```js\na\nb'), [
        ('text', 'a'),
        ('linebreak', '\n'),
        ('text', 'b'),
      ]);
    });

    test('a single line stays one text node', () {
      expect(_children('```js\ncode\n```'), [('text', 'code')]);
    });

    test('an empty block has no children', () {
      expect(_children('```js\n```'), isEmpty);
    });

    test('no text node in the block holds a line feed', () {
      final editor = _from('```\na\n\tb\n\nc\n```');
      final texts = editor.read(
        () => ($getRoot().getFirstChild()! as ElementNode).children
            .whereType<TextNode>()
            .where((node) => node.type == 'text')
            .map((node) => node.getTextContent())
            .toList(),
      );
      expect(texts.where((text) => text.contains('\n')), isEmpty);
    });

    test('exports the same markdown as before', () {
      for (final markdown in [
        '```js\nconst a = 1;\n\nconst b = 2;\n```',
        '```\nif (a) {\n\treturn;\n}\n```',
        '```js\n\ncode\n```',
      ]) {
        expect(_roundTrip(markdown), markdown);
      }
    });
  });

  // Upstream: meta/lexical#9055
  group('the info string of a fence', () {
    test('a title attribute does not go into the code', () {
      expect(_code('```js title="x"\ncode\n```'), (
        language: 'js',
        text: 'code',
      ));
    });

    test('a line-highlight range does not go into the code', () {
      expect(_code('```ts {1,3}\ncode\n```'), (language: 'ts', text: 'code'));
    });

    test('a bare word after the language does not go into the code', () {
      expect(_code('```js showLineNumbers\na\nb\n```'), (
        language: 'js',
        text: 'a\nb',
      ));
    });

    test('text after a fence with no language is content', () {
      expect(_code('``` code\nmore\n```'), (
        language: null,
        text: 'code\nmore',
      ));
    });

    test('a plain language fence is unchanged', () {
      expect(_code('```javascript\nCode\n```'), (
        language: 'javascript',
        text: 'Code',
      ));
    });

    test('the info string of a closed fence round-trips', () {
      expect(
        _roundTrip('```js title="x"\ncode\n```'),
        '```js title="x"\ncode\n```',
      );
      expect(_roundTrip('```ts {1,3}\ncode\n```'), '```ts {1,3}\ncode\n```');
      expect(
        _roundTrip('```js showLineNumbers\na\nb\n```'),
        '```js showLineNumbers\na\nb\n```',
      );
    });

    test('the tail is kept where Lexical keeps it', () {
      final json = _from('```js title="x"\ncode\n```').toJson();
      final code =
          ((json['root']! as Map<String, Object?>)['children']! as List).first
              as Map<String, Object?>;
      expect(code[r'$'], {'mdCodeMeta': 'title="x"'});
    });

    test('a fence with no tail gets none', () {
      expect(_roundTrip('```js\ncode\n```'), '```js\ncode\n```');
      expect(_roundTrip('```\ncode\n```'), '```\ncode\n```');
    });

    test('an unterminated fence keeps what follows its language', () {
      expect(_code('```javascript Incomplete tag'), (
        language: 'javascript',
        text: 'Incomplete tag',
      ));
    });

    test('the lines after the fence stay in the block', () {
      // Before, a fence with anything after its language was not a fence: the
      // line became a paragraph and the closing fence opened a block that
      // swallowed the rest of the document.
      final editor = _from('```js title="x"\ncode\n```\n\nnach dem Block');
      expect(
        editor.read(
          () => $getRoot().children.map((node) => node.type).toList(),
        ),
        ['code', 'paragraph'],
      );
    });
  });

  // Upstream: meta/lexical#9055
  group('an indented fence', () {
    test('its indentation is removed from the content', () {
      expect(_code('  ```js\n  code\n  ```')?.text, 'code');
    });

    test('indentation relative to the fence is kept', () {
      expect(_code('   ```\n   a\n     b\n   ```')?.text, 'a\n  b');
    });

    test('at most the fence indentation is removed', () {
      expect(_code('  ```\ncode\n  ```')?.text, 'code');
      expect(_code('  ```\n a\n  b\n  ```')?.text, 'a\nb');
    });

    test('a tab-indented fence', () {
      expect(_code('\t```\n\tcode\n\t```')?.text, 'code');
    });

    test('content indentation is kept when the fence is not indented', () {
      expect(_code('```js\n  code\n```')?.text, '  code');
    });
  });

  // Upstream: meta/lexical#9055
  group('blank lines at the start of a block', () {
    test('a blank first line is kept', () {
      expect(_code('```js\n\ncode\n```')?.text, '\ncode');
    });

    test('several blank first lines are kept', () {
      expect(_code('```js\n\n\na\nb\n```')?.text, '\n\na\nb');
    });
  });

  group('a fence longer than three backticks', () {
    // A block that shows a fence has to be fenced by a longer one, and both
    // @lexical/markdown 0.48 and 0.54 read and write it that way.
    test('holds a shorter fence as content', () {
      expect(_code('````\n```\nx\n```\n````')?.text, '```\nx\n```');
    });

    test('is written when the code holds a fence', () {
      final editor = _from('````\n```\nx\n```\n````');
      expect(_to(editor), '````\n```\nx\n```\n````');
    });
  });

  test('a code span at the start of a line is not a fence', () {
    // CommonMark: a backtick fence's info string holds no backtick. Reading
    // the line as a fence would swallow everything after it into code.
    final editor = _from('```a``` und weiter\n\nzweiter Absatz');
    expect(
      editor.read(() => $getRoot().children.map((node) => node.type).toList()),
      ['paragraph', 'paragraph'],
    );
  });

  test('a longer fence is kept where Lexical keeps it', () {
    final json = _from('````\ncode\n````').toJson();
    final code =
        ((json['root']! as Map<String, Object?>)['children']! as List).first
            as Map<String, Object?>;
    expect(code[r'$'], {'mdCodeFence': '````'});
    expect(_roundTrip('````\ncode\n````'), '````\ncode\n````');
  });

  test('an empty block exports without a blank line', () {
    expect(_roundTrip('```js\n```'), '```js\n```');
  });
}

// Nested lists: which level a line lands on, a sublist of another type, and
// the indentation export writes.
//
// Upstream: meta/lexical#8283. The cases are upstream's own, and each tree
// and export was checked against @lexical/markdown 0.54.0 run headless on
// the same input.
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

/// The document as nested lists: `bullet[a, number[b]]`.
String _shape(String markdown) => _from(markdown).read(() {
  String block(LexicalNode node) {
    if (node is ListNode) {
      final items = <String>[];
      for (final item in node.children.cast<ListItemNode>()) {
        final nested = item.getFirstChild();
        items.add(nested is ListNode ? block(nested) : item.getTextContent());
      }
      return '${node.listType.name}[${items.join(', ')}]';
    }
    return node.getTextContent();
  }

  return $getRoot().children.map(block).join(' | ');
});

void main() {
  group('a sublist of another type nests', () {
    final cases = <(String, String, String)>[
      (
        '1. item one\n2. item two\n    - sublist\n    1. sublist\n'
            '    - [ ] checklist',
        'number[item one, item two, bullet[sublist], number[sublist], '
            'check[checklist]]',
        '1. item one\n2. item two\n    - sublist\n    1. sublist\n'
            '    - [ ] checklist',
      ),
      ('1. a\n   - b', 'number[a, bullet[b]]', '1. a\n    - b'),
      (
        '1. item one\n2. item two\n   - sublist\n   1. sublist',
        'number[item one, item two, bullet[sublist], number[sublist]]',
        '1. item one\n2. item two\n    - sublist\n    1. sublist',
      ),
      ('100. a\n    - b', 'number[a, bullet[b]]', '100. a\n    - b'),
      ('10. a\n    - b', 'number[a, bullet[b]]', '10. a\n    - b'),
      (
        '- a\n\ntext\n\n1. c\n   - d',
        'bullet[a] | text | number[c, bullet[d]]',
        '- a\n\ntext\n\n1. c\n    - d',
      ),
      (
        '1. First\n\n   - detail',
        'number[First, bullet[detail]]',
        '1. First\n    - detail',
      ),
      (
        '- bullet1\n    1. ordered1\n    2. ordered2\n- bullet2',
        'bullet[bullet1, number[ordered1, ordered2], bullet2]',
        '- bullet1\n    1. ordered1\n    2. ordered2\n- bullet2',
      ),
      (
        '1. ordered1\n    - bullet1\n    - bullet2\n2. ordered2',
        'number[ordered1, bullet[bullet1, bullet2], ordered2]',
        '1. ordered1\n    - bullet1\n    - bullet2\n2. ordered2',
      ),
      (
        '- a\n    1. b\n        - c\n        - d\n    2. e\n- f',
        'bullet[a, number[b, bullet[c, d], e], f]',
        '- a\n    1. b\n        - c\n        - d\n    2. e\n- f',
      ),
    ];
    for (final (markdown, shape, exported) in cases) {
      test(markdown.replaceAll('\n', r'\n'), () {
        expect(_shape(markdown), shape);
        expect(_to(_from(markdown)), exported);
      });
    }
  });

  group('the level of a line is measured against the item above', () {
    final cases = <(String, String, String)>[
      // Two items written at the same column are siblings.
      (
        '- a\n    * b\n    * c',
        'bullet[a, bullet[b, c]]',
        '- a\n    - b\n    - c',
      ),
      (
        '- a\n    - b\n    - c',
        'bullet[a, bullet[b, c]]',
        '- a\n    - b\n    - c',
      ),
      ('- a\n  - b', 'bullet[a, bullet[b]]', '- a\n    - b'),
      (
        '- a\n  - b\n    - c\n      - d',
        'bullet[a, bullet[b, bullet[c, bullet[d]]]]',
        '- a\n    - b\n        - c\n            - d',
      ),
      (
        '1. a\n   1. b\n      1. c',
        'number[a, number[b, number[c]]]',
        '1. a\n    1. b\n        1. c',
      ),
      ('- a\n\n  - b', 'bullet[a, bullet[b]]', '- a\n    - b'),
      (
        '- a\n\ntext\n\n  - b',
        'bullet[a] | text | bullet[b]',
        '- a\n\ntext\n\n- b',
      ),
    ];
    for (final (markdown, shape, exported) in cases) {
      test(markdown.replaceAll('\n', r'\n'), () {
        expect(_shape(markdown), shape);
        expect(_to(_from(markdown)), exported);
      });
    }
  });

  group('what this package wrote before still reads the same', () {
    // Two spaces per level was the export until now. Lexical 0.54 reads an
    // ordered sublist indented that way as flat, so export moved to four
    // spaces, but a document saved with two must keep its levels.
    for (final (markdown, shape) in [
      ('1. eins\n  1. eins-a\n3. zwei', 'number[eins, number[eins-a], zwei]'),
      ('- a\n  - b\n    - c', 'bullet[a, bullet[b, bullet[c]]]'),
      ('1. a\n  1. b\n    1. c', 'number[a, number[b, number[c]]]'),
    ]) {
      test(markdown.replaceAll('\n', r'\n'), () {
        expect(_shape(markdown), shape);
      });
    }
  });

  test('a bullet item that starts like an ordered one stays text', () {
    // Upstream escapes the dot, or a CommonMark reader sees a nested list.
    final editor = _from(r'- 1\. Platz');
    expect(_shape(r'- 1\. Platz'), 'bullet[1. Platz]');
    expect(_to(editor), r'- 1\. Platz');
  });
}

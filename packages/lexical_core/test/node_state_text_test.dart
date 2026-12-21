import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

// Upstream TextNode.splitText calls $cloneNodeState for every part, and
// $canSimpleTextNodesBeMerged compares state, in 0.48 and 0.54 alike.
/// The nested node state `note` as written to the wire, read without
/// allocating a state container on a frozen node.
Object? _note(LexicalNode node) =>
    (node.exportJson()[r'$'] as Map<String, Object?>?)?['note'];

void main() {
  test('splitText gives every part the node state of the split node', () {
    final editor = LexicalEditor();
    editor.update(() {
      final text = $createTextNode('see #tag')..nodeState['note'] = 'c1';
      $getRoot().append($createParagraphNode()..append(text));
    }, discrete: true);
    editor.update(() {
      final parts = ($getRoot().getAllTextNodes().single as TextNode).splitText(
        [4],
      );
      expect(
        [for (final n in parts) (n.getTextContent(), _note(n))],
        [('see ', 'c1'), ('#tag', 'c1')],
      );
    }, discrete: true);
  });

  test('text runs with different node state do not merge', () {
    final editor = LexicalEditor();
    editor.update(() {
      $getRoot().append(
        $createParagraphNode()
          ..append($createTextNode('hello')..nodeState['note'] = 'c1')
          ..append($createTextNode(' world')),
      );
    }, discrete: true);
    editor.read(() {
      expect(
        [
          for (final n in $getRoot().getAllTextNodes())
            (n.getTextContent(), _note(n)),
        ],
        [('hello', 'c1'), (' world', null)],
      );
    });
  });

  test('text runs with equal node state still merge', () {
    final editor = LexicalEditor();
    editor.update(() {
      $getRoot().append(
        $createParagraphNode()
          ..append($createTextNode('a')..nodeState['note'] = 'c1')
          ..append($createTextNode('b')..nodeState['note'] = 'c1'),
      );
    }, discrete: true);
    editor.read(() {
      expect($getRoot().getAllTextNodes().map((n) => n.getTextContent()), [
        'ab',
      ]);
    });
  });
}

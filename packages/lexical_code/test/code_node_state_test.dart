// Tests read node state and element style through the core's internal
// fields, which have no public read-only accessor.
// ignore_for_file: invalid_use_of_internal_member
// Text inside a code block can carry NodeState of its own: comment ids, a
// suggestion's members — collaboration stores them on the text. Highlighting
// a block again must not drop it, or a document opened here loses what a web
// client put there on the next save.
import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(nodes: codeNodes);

/// The first block's children: text, then `[note=…]` when it has one.
List<String> _show(LexicalEditor editor) => editor.read(() {
  final block = $getRoot().getFirstChild()! as ElementNode;
  return [
    for (final node in block.children)
      node.getTextContent() +
          (node.state?['note'] == null ? '' : '[note=${node.state!['note']}]'),
  ];
});

bool _allTokens(LexicalEditor editor) => editor.read(
  () => ($getRoot().getFirstChild()! as ElementNode).children.every(
    (node) => node is CodeHighlightNode,
  ),
);

/// Inserts a paragraph after the first block, which makes the highlighter
/// tokenize the block again.
void _editNextToTheBlock(LexicalEditor editor) => editor.update(() {
  $getRoot().getFirstChild()!.insertAfter(
    $createParagraphNode()..append($createTextNode('x')),
  );
}, discrete: true);

void main() {
  // Upstream: facebook/lexical#9832
  test('a text node with NodeState inside a code block keeps it when the '
      'block is tokenized again', () {
    final editor = _editor();
    // Built before the highlighter is registered, as a document loaded from
    // elsewhere is: the text node is one node of its own inside the block.
    editor.update(() {
      final word = $createTextNode('t78z');
      word.nodeState['note'] = 'kept';
      $getRoot().appendAll([
        $createCodeNode('javascript')..appendAll([
          $createCodeHighlightNode('fetch( '),
          word,
          $createCodeHighlightNode(' t51z'),
        ]),
        $createParagraphNode()..append($createTextNode('after')),
      ]);
    }, discrete: true);
    registerCodeHighlighting(editor);
    _editNextToTheBlock(editor);

    final nodes = _show(editor);
    expect(nodes.join(), 'fetch( t78z[note=kept] t51z');
    expect(nodes, contains('t78z[note=kept]'));
    expect(_allTokens(editor), isTrue);
  });

  // Upstream: facebook/lexical#9832
  // Upstream merges a quote; a paragraph is the block this package has.
  test('a block merged into a code block keeps the NodeState of its text', () {
    final editor = _editor();
    registerCodeHighlighting(editor);
    editor.update(() {
      final word = $createTextNode('t50z');
      word.nodeState['note'] = 's1';
      $getRoot().appendAll([
        $createCodeNode('javascript')
          ..append($createCodeHighlightNode('const a = 1;')),
        $createParagraphNode()..append(word),
      ]);
    }, discrete: true);
    editor.update(() {
      final [code as ElementNode, other as ElementNode] = $getRoot().children
          .toList();
      code.appendAll(other.children.toList());
      other.remove();
    }, discrete: true);

    expect(_show(editor).join(), 'const a = 1;t50z[note=s1]');
    expect(_allTokens(editor), isTrue);
  });

  // Upstream: facebook/lexical#9855
  test('a tab and a line break with NodeState inside a code block keep it, '
      'as the text around them does', () {
    final editor = _editor();
    editor.update(() {
      final nodes = <LexicalNode>[
        $createTextNode('foo'),
        $createTabNode(),
        $createTextNode('bar'),
        $createLineBreakNode(),
        $createTextNode('baz'),
      ];
      for (final node in nodes) {
        node.nodeState['note'] = 'kept';
      }
      $getRoot().appendAll([
        $createCodeNode('javascript')..appendAll(nodes),
        $createParagraphNode()..append($createTextNode('after')),
      ]);
    }, discrete: true);
    registerCodeHighlighting(editor);
    _editNextToTheBlock(editor);

    expect(
      editor.read(
        () => [
          for (final node
              in ($getRoot().getFirstChild()! as ElementNode).children)
            (node.type, node.state?['note']),
        ],
      ),
      [
        ('code-highlight', 'kept'),
        ('tab', 'kept'),
        ('code-highlight', 'kept'),
        ('linebreak', 'kept'),
        ('code-highlight', 'kept'),
      ],
    );
  });

  // Upstream: facebook/lexical#9832
  test('without NodeState, the block is tokenized as before', () {
    final withState = _editor();
    final without = _editor();
    for (final (editor, note) in [(withState, 'kept'), (without, null)]) {
      editor.update(() {
        final word = $createTextNode('t78z');
        if (note != null) word.nodeState['note'] = note;
        $getRoot().append(
          $createCodeNode('javascript')..appendAll([
            $createCodeHighlightNode('fetch( '),
            word,
            $createCodeHighlightNode(' t51z'),
          ]),
        );
      }, discrete: true);
      registerCodeHighlighting(editor);
      _editNextToTheBlock(editor);
    }
    // The block without state is split only where the tokenizer splits it;
    // the one with state is split there and at the edges of the noted text.
    expect(_show(without).join(), 'fetch( t78z t51z');
    expect(_show(without).where((t) => t.contains('[note')), isEmpty);
    expect(
      _show(withState).map((t) => t.replaceAll('[note=kept]', '')).join(),
      _show(without).join(),
    );
  });

  // Upstream: facebook/lexical#9503
  test('code highlight nodes turned back into text when they leave a code '
      'block keep their NodeState', () {
    final editor = _editor();
    registerCodeHighlighting(editor);
    editor.update(() {
      final token = $createCodeHighlightNode('note');
      token.nodeState['note'] = 'kept';
      $getRoot().append($createCodeNode()..append(token));
    }, discrete: true);
    editor.update(() {
      $getRoot().getFirstChild()!.replace(
        $createParagraphNode(),
        includeChildren: true,
      );
    }, discrete: true);

    expect(
      editor.read(
        () => [
          for (final node in $getRoot().getAllTextNodes())
            (
              node is TextNode && node is! CodeHighlightNode,
              node.getTextContent(),
              node.state?['note'],
            ),
        ],
      ),
      [(true, 'note', 'kept')],
    );
  });
}

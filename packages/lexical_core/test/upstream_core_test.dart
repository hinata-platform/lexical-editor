// Behaviour carried over from Lexical 0.49–0.54. Each group names the
// upstream pull request it translates; the test bodies follow upstream's own
// test cases, adapted to this port's API.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

/// A paragraph holding three text runs, "Foo", "Bar" and "Baz".
({ParagraphNode block, List<TextNode> texts}) _fooBarBaz() {
  final block = $createParagraphNode();
  final texts = [
    for (final text in ['Foo', 'Bar', 'Baz']) $createTextNode(text),
  ];
  // Unmergeable, so nothing normalizes the three runs into one.
  for (final text in texts) {
    text.setDetail(TextDetail.unmergeable.bit);
  }
  $getRoot().append(block..appendAll(texts));
  return (block: block, texts: texts);
}

List<NodeKey> _childKeys(ElementNode element) => [
  for (final child in element.children) child.key,
];

void main() {
  group('ElementNode.splice', () {
    // Upstream: facebook/lexical#8916
    test('re-inserting the node after the range does not create a cycle', () {
      final editor = LexicalEditor();
      editor.update(() {
        final (:block, :texts) = _fooBarBaz();
        final [first, second, third] = texts;

        // A no-op splice: the node already sits at this position.
        block.splice(1, 0, [second]);

        expect(second.getNextSibling()!.key, third.key);
        expect(block.childrenSize, 3);
        expect(_childKeys(block), [first.key, second.key, third.key]);
        expect(block.getLastChild()!.key, third.key);
        expect(block.getTextContent(), 'FooBarBaz');
      }, discrete: true);
    });

    // Upstream: facebook/lexical#8916
    test('replacing a node with a later sibling does not create a cycle', () {
      final editor = LexicalEditor();
      editor.update(() {
        final (:block, :texts) = _fooBarBaz();
        final [first, _, third] = texts;

        // Delete "Bar" and move "Baz" into its place.
        block.splice(1, 1, [third]);

        expect(third.getNextSibling(), isNull);
        expect(block.childrenSize, 2);
        expect(_childKeys(block), [first.key, third.key]);
        expect(block.getLastChild()!.key, third.key);
        expect(block.getTextContent(), 'FooBaz');
      }, discrete: true);
    });
  });

  group('LexicalNode.replace', () {
    // Upstream: facebook/lexical#8917
    test('with a later sibling in the same parent', () {
      final editor = LexicalEditor();
      editor.update(() {
        final paragraph = $createParagraphNode();
        final text = $createTextNode('foo')
          ..setDetail(TextDetail.unmergeable.bit);
        $getRoot().append(paragraph..append(text));
        final bar = $createTextNode('bar');
        paragraph.append(bar);

        // Replacing a node with one of its own siblings must not leave the
        // parent's size counting the sibling twice.
        text.replace(bar);

        expect(paragraph.childrenSize, 1);
        expect(paragraph.children.toList(), hasLength(1));
        expect(paragraph.getFirstChild()!.getTextContent(), 'bar');
        expect(assertTreeIntegrity($getRoot()), isTrue);
      }, discrete: true);
    });

    // Upstream: facebook/lexical#8917 — the mirror case: the replacement is
    // the node's previous sibling.
    test('with an earlier sibling in the same parent', () {
      final editor = LexicalEditor();
      editor.update(() {
        final paragraph = $createParagraphNode();
        final bar = $createTextNode('bar')
          ..setDetail(TextDetail.unmergeable.bit);
        final text = $createTextNode('foo');
        $getRoot().append(paragraph..appendAll([bar, text]));

        text.replace(bar);

        expect(paragraph.childrenSize, 1);
        expect(paragraph.children.toList(), hasLength(1));
        expect(paragraph.getFirstChild()!.getTextContent(), 'bar');
        expect(assertTreeIntegrity($getRoot()), isTrue);
      }, discrete: true);
    });
  });
}

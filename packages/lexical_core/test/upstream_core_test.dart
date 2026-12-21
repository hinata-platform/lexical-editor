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

/// A text node reference captured in the seeding update. From the next
/// update on it is the previous version of the node — the reference a
/// listener or a plugin holds across updates.
TextNode _seedStaleTextNode(LexicalEditor editor) {
  late TextNode text;
  editor.update(() {
    text = $createTextNode('a');
    $getRoot()
      ..clear()
      ..append($createParagraphNode()..append(text));
  }, discrete: true);
  return text;
}

class _CustomParagraphNode extends ParagraphNode {
  @override
  String get type => 'custom-paragraph';

  @override
  _CustomParagraphNode clone() => _CustomParagraphNode();
}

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

  // Upstream: facebook/lexical#9162
  group('TextNode stale state readers', () {
    test('setTextContent can restore the original text through a stale '
        'reference', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() {
        text
          ..setTextContent('b')
          ..setTextContent('a');
      }, discrete: true);
      expect(editor.read(text.getTextContent), 'a');
    });

    test('setMode can restore the original mode through a stale reference', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() {
        text
          ..setMode(TextMode.token)
          ..setMode(TextMode.normal);
      }, discrete: true);
      expect(editor.read(text.getMode), TextMode.normal);
    });

    test('isSimpleText reflects the latest mode', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() => text.setMode(TextMode.token), discrete: true);
      editor.read(() {
        expect(text.isToken, isTrue);
        expect(text.isSimpleText, isFalse);
      });
    });
  });

  // Upstream: facebook/lexical#9061, facebook/lexical#9090
  group('importing JSON applies node replacements', () {
    LexicalEditor replacingEditor() => LexicalEditor(
      nodes: [
        NodeSpec<_CustomParagraphNode>(
          type: 'custom-paragraph',
          create: _CustomParagraphNode.new,
        ),
      ],
      replacements: [
        NodeReplacement(
          replacedType: 'paragraph',
          replaceWith: (_) => _CustomParagraphNode(),
        ),
      ],
    );

    // A document whose paragraph uses the default type, as an older
    // persisted document (or one produced without the replacement) would.
    const json = {
      'root': {
        'children': [
          {
            'children': <Object?>[],
            'direction': null,
            'format': '',
            'indent': 2,
            'type': 'paragraph',
            'version': 1,
          },
        ],
        'direction': null,
        'format': '',
        'indent': 0,
        'type': 'root',
        'version': 1,
      },
    };

    test('the replaced base type is built as its replacement', () {
      final editor = replacingEditor();
      editor.setEditorState(editor.parseEditorState(json));
      editor.read(() {
        final paragraph = $getRoot().getFirstChild();
        expect(paragraph, isA<_CustomParagraphNode>());
        expect(paragraph!.type, 'custom-paragraph');
        // The replacement still receives the serialized fields.
        expect((paragraph as ElementNode).getIndent(), 2);
      });
    });

    test('the node the replacement discarded is not left in the state', () {
      final editor = replacingEditor();
      final state = editor.parseEditorState(json);
      // The root and the one paragraph; nothing orphaned besides.
      expect(state.nodeMap, hasLength(2));
      editor.setEditorState(state);
      editor.read(() => expect(assertTreeIntegrity($getRoot()), isTrue));
    });
  });
}

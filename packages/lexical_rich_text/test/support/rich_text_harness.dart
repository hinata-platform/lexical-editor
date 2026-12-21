// Nodes and helpers shared by the rich-text selection tests.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';

/// An inline decorator, the shape of a mention chip or an inline image.
class TestChipNode extends DecoratorNode {
  @override
  String get type => 'test-chip';

  @override
  bool get isInline => true;

  @override
  TestChipNode clone() => TestChipNode();
}

/// A container whose children are blocks, the shape of a list or a table.
class TestBoxNode extends ElementNode {
  TestBoxNode({this.mayBeEmpty = false});

  final bool mayBeEmpty;

  @override
  String get type => 'test-box';

  @override
  bool get canBeEmpty => mayBeEmpty;

  @override
  TestBoxNode clone() => TestBoxNode(mayBeEmpty: mayBeEmpty);
}

LexicalEditor richTextTestEditor() {
  final editor = LexicalEditor(
    nodes: [
      ...richTextNodes,
      NodeSpec<TestChipNode>(type: 'test-chip', create: TestChipNode.new),
      NodeSpec<TestBoxNode>(type: 'test-box', create: TestBoxNode.new),
    ],
  );
  registerRichText(editor);
  return editor;
}

void buildDocument(LexicalEditor editor, void Function(RootNode root) build) {
  editor.update(() => build($getRoot()..clear()), discrete: true);
}

List<String> rootTypes(LexicalEditor editor) =>
    editor.read(() => $getRoot().children.map((node) => node.type).toList());

/// Each block as `[type-or-tag, child, child…]`, text children by content.
List<List<String>> describeBlocks(LexicalEditor editor) => editor.read(
  () => $getRoot().children.map((block) {
    final head = block is HeadingNode ? block.tag.wire : block.type;
    if (block is! ElementNode) return [head];
    return [
      head,
      for (final child in block.children)
        child is TextNode ? child.getTextContent() : child.type,
    ];
  }).toList(),
);

void selectAllAnd(
  LexicalEditor editor,
  void Function(RangeSelection selection) gesture,
) {
  editor.update(() {
    $selectAll();
    gesture($getSelection()! as RangeSelection);
  }, discrete: true);
}

typedef Gesture = void Function(RangeSelection selection, bool backwards);

final Map<String, Gesture> wipeGestures = {
  'deleteCharacter': (s, b) => s.deleteCharacter(backwards: b),
  'deleteWord': (s, b) => s.deleteWord(backwards: b),
};

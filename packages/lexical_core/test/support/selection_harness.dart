// Nodes and helpers shared by the selection-editing tests.
import 'package:lexical_core/lexical_core.dart';

/// An inline element that keeps the default `canInsertTextBefore/After`.
class TestSpanNode extends ElementNode {
  TestSpanNode({this.mayBeEmpty = true, this.acceptsEdgeText = true});

  final bool mayBeEmpty;
  final bool acceptsEdgeText;

  @override
  String get type => 'test-span';

  @override
  bool get isInline => true;

  @override
  bool get canBeEmpty => mayBeEmpty;

  @override
  bool get canInsertTextBefore => acceptsEdgeText;

  @override
  bool get canInsertTextAfter => acceptsEdgeText;

  @override
  TestSpanNode clone() =>
      TestSpanNode(mayBeEmpty: mayBeEmpty, acceptsEdgeText: acceptsEdgeText);
}

/// An inline decorator, the shape of a mention chip or an inline image.
class TestChipNode extends DecoratorNode {
  @override
  String get type => 'test-chip';

  @override
  bool get isInline => true;

  @override
  TestChipNode clone() => TestChipNode();
}

/// A block decorator, the shape of a divider or a block image.
class TestRuleNode extends DecoratorNode {
  @override
  String get type => 'test-rule';

  @override
  bool get isInline => false;

  @override
  TestRuleNode clone() => TestRuleNode();
}

/// A rich-text editor that knows the test nodes.
LexicalEditor selectionTestEditor() {
  final editor = LexicalEditor(
    nodes: [
      NodeSpec<TestSpanNode>(type: 'test-span', create: TestSpanNode.new),
      NodeSpec<TestChipNode>(type: 'test-chip', create: TestChipNode.new),
      NodeSpec<TestRuleNode>(type: 'test-rule', create: TestRuleNode.new),
    ],
  );
  registerRichText(editor);
  return editor;
}

/// Runs [fn] in a discrete update.
void updateNow(LexicalEditor editor, void Function() fn) =>
    editor.update(fn, discrete: true);

/// The active selection, which these tests expect to be a range.
RangeSelection currentRange() => $getSelection()! as RangeSelection;

/// The first paragraph's children: text by content, everything else by type.
List<String> firstBlockChildren(LexicalEditor editor) => editor.read(
  () => [
    for (final child in ($getRoot().getFirstChild()! as ElementNode).children)
      child is TextNode ? child.getTextContent() : child.type,
  ],
);

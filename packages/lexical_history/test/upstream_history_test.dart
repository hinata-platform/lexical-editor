// Behaviour carried over from Lexical 0.49–0.54. Each group names the
// upstream pull request it translates.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_history/lexical_history.dart';
import 'package:test/test.dart';

/// An empty inline element: inserting one changes the neighbouring text
/// node's sibling pointer without changing its serialized value.
class _InlineEmptyElementNode extends ElementNode {
  @override
  String get type => 'inline-empty';

  @override
  bool get isInline => true;

  @override
  _InlineEmptyElementNode clone() => _InlineEmptyElementNode();
}

ParagraphNode _paragraph() => $getRoot().getFirstChild()! as ParagraphNode;

List<List<String>> _children(LexicalEditor editor) => editor.read(
  () => [
    for (final node in _paragraph().children)
      [node.type, node.getTextContent()],
  ],
);

LexicalEditor _createEditor(HistoryState history) {
  final editor = LexicalEditor(
    nodes: [
      NodeSpec<_InlineEmptyElementNode>(
        type: 'inline-empty',
        create: _InlineEmptyElementNode.new,
      ),
    ],
  );
  registerHistory(editor, state: history);
  editor
    ..update(() => $getRoot().append($createParagraphNode()), discrete: true)
    ..update(() {
      _paragraph()
        ..append($createTextNode('ab'))
        ..selectEnd();
    }, discrete: true);
  return editor;
}

const _textChildren = [
  ['text', 'ab'],
];
const _insertedChildren = [
  ..._textChildren,
  ['inline-empty', ''],
];

void main() {
  // Upstream: facebook/lexical#9218
  group('the push tag with an unchanged dirty text node', () {
    for (final tags in [
      {historyPushTag},
      {historyPushTag, historyMergeTag},
      {historyMergeTag, historyPushTag},
    ]) {
      test('isolates an element insertion with tags $tags', () {
        final editor = _createEditor(HistoryState());
        final updates = <EditorUpdate>[];
        final unregister = editor.registerUpdateListener(updates.add);
        editor.update(
          () => $getRoot().getAllTextNodes().first.insertAfter(
            _InlineEmptyElementNode(),
          ),
          discrete: true,
          tags: tags,
        );
        unregister();

        // The regression's dirty-leaf shape, so the fixture cannot silently
        // turn into a different insertion that already worked.
        expect(updates, hasLength(1));
        final update = updates.single;
        expect(
          update.dirtyLeaves,
          editor.read(() => {$getRoot().getAllTextNodes().first.key}),
        );
        expect(
          update.editorState.read(
            () => $getRoot().getAllTextNodes().first.exportJson(),
          ),
          update.previousEditorState.read(
            () => $getRoot().getAllTextNodes().first.exportJson(),
          ),
        );
        expect(_children(editor), _insertedChildren);

        // Undo the insertion and the earlier text separately, then redo both.
        editor.dispatchCommand(undoCommand, null);
        expect(_children(editor), _textChildren);
        editor.dispatchCommand(undoCommand, null);
        expect(_children(editor), isEmpty);
        editor.dispatchCommand(redoCommand, null);
        expect(_children(editor), _textChildren);
        editor.dispatchCommand(redoCommand, null);
        expect(_children(editor), _insertedChildren);
      });
    }

    test(
      'still merges an untagged text node marked dirty without a change',
      () {
        final history = HistoryState();
        final editor = _createEditor(history);
        editor.update(
          () => $getRoot().getAllTextNodes().first.markDirty(),
          discrete: true,
        );
        expect(history.undoDepth, 2);
        editor.dispatchCommand(undoCommand, null);
        expect(_children(editor), isEmpty);
      },
    );
  });

  // Upstream: facebook/lexical#9044. A nested editor shares its parent's
  // history by sharing the HistoryState, which carries the cap.
  group('a shared history', () {
    test('a nested editor pushing onto it keeps the configured maxDepth', () {
      final shared = HistoryState(maxDepth: 2);
      final parent = LexicalEditor();
      final child = LexicalEditor();
      registerHistory(parent, state: shared);
      registerHistory(child, state: shared);
      for (var i = 1; i <= 5; i++) {
        child.update(
          () => $getRoot().append($createParagraphNode()),
          discrete: true,
          tags: {historyPushTag},
        );
        expect(shared.undoDepth, lessThanOrEqualTo(2));
      }
      expect(shared.undoDepth, 2);
    });
  });
}

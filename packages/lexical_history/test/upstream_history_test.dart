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

  // Upstream: facebook/lexical#9053
  group('a history shared across editors', () {
    void setParagraphText(String text) {
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..append($createTextNode(text)));
    }

    String textOf(LexicalEditor editor) =>
        editor.read(() => $getRoot().getTextContent());

    test('the merge tag does not fold a change into another editor\'s '
        'entry', () {
      final parent = LexicalEditor();
      final nested = LexicalEditor();
      for (final editor in [parent, nested]) {
        editor.update(() => setParagraphText('initial'), discrete: true);
      }
      final shared = HistoryState();
      registerHistory(parent, state: shared);
      registerHistory(nested, state: shared);

      parent.update(() => setParagraphText('parent 1'), discrete: true);
      nested.update(
        () => setParagraphText('nested 1'),
        discrete: true,
        tags: {historyMergeTag},
      );

      nested.dispatchCommand(undoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'parent 1');
      nested.dispatchCommand(undoCommand, null);
      expect(textOf(parent), 'initial');
    });

    test('undo and redo apply to the editor that changed', () {
      final parent = LexicalEditor();
      final nested = LexicalEditor();
      // Content before registering, so the edits below are changes rather
      // than initialization.
      for (final editor in [parent, nested]) {
        editor.update(() => setParagraphText('initial'), discrete: true);
      }
      final shared = HistoryState();
      registerHistory(parent, state: shared);
      registerHistory(nested, state: shared);

      parent
        ..update(() => setParagraphText('parent 1'), discrete: true)
        ..update(() => setParagraphText('parent 2'), discrete: true);
      nested.update(() => setParagraphText('nested 1'), discrete: true);
      expect(shared.undoDepth, 3);

      // The most recent change was made in the nested editor, so that is the
      // editor the undo has to apply to.
      nested.dispatchCommand(undoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'parent 2');

      // The next entries belong to the parent editor.
      nested.dispatchCommand(undoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'parent 1');
      nested.dispatchCommand(undoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'initial');
      expect(shared.undoDepth, 0);

      nested.dispatchCommand(redoCommand, null);
      expect(textOf(parent), 'parent 1');
      nested.dispatchCommand(redoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'parent 2');
      nested.dispatchCommand(redoCommand, null);
      expect(textOf(nested), 'nested 1');
      expect(textOf(parent), 'parent 2');
      expect(shared.redoDepth, 0);

      // Undoing the redo, from the editor that ran it, goes back again.
      nested.dispatchCommand(undoCommand, null);
      expect(textOf(nested), 'initial');
      expect(textOf(parent), 'parent 2');
    });
  });
}

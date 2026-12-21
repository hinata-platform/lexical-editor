import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

Object? _note(EditorState state, NodeKey key) => state.read(
  () =>
      (state.nodeMap[key]!.exportJson()[r'$']
          as Map<String, Object?>?)?['note'],
);

// Committed states are frozen: an update writes into a clone, so a state that
// was committed earlier — an undo entry, for one — never changes. Upstream
// clones the state container on the first write to a cloned node.
void main() {
  test('writing node state leaves earlier committed states alone', () {
    final editor = LexicalEditor();
    late NodeKey key;
    editor.update(() {
      final text = $createTextNode('a')..nodeState['note'] = 'old';
      key = text.key;
      $getRoot().append($createParagraphNode()..append(text));
    }, discrete: true);
    final before = editor.editorState;

    editor.update(() {
      $getNodeByKey(key)!.getWritable<LexicalNode>().nodeState['note'] = 'new';
    }, discrete: true);

    expect(_note(editor.editorState, key), 'new');
    expect(_note(before, key), 'old');
  });
}

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_mention/lexical_mention.dart';
import 'package:test/test.dart';

void main() {
  test('setData leaves the state committed before it alone', () {
    final editor = LexicalEditor(nodes: mentionNodes);
    late MentionNode mention;
    editor.update(() {
      mention = $createMentionNode(
        text: '@a',
        mentionType: 'user',
        mentionId: '1',
      );
      $getRoot().append($createParagraphNode()..append(mention));
      mention.setData('avatar', 'old');
    }, discrete: true);
    final before = editor.editorState;

    editor.update(() => mention.setData('avatar', 'new'), discrete: true);

    Object? avatar(EditorState state) => state.read(
      () => (state.nodeMap[mention.key]! as MentionNode).data['avatar'],
    );
    expect(avatar(editor.editorState), 'new');
    expect(avatar(before), 'old');
  });
}

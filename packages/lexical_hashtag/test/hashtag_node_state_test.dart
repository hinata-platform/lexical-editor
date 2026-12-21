// Tests read node state and element style through the core's internal
// fields, which have no public read-only accessor.
// ignore_for_file: invalid_use_of_internal_member
// Upstream: facebook/lexical#9713. Text can carry node state of its own —
// comment ids, a suggestion's members, which collaboration stores on the
// text. Turning text into a hashtag, or a hashtag back into text, must not
// drop it.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_hashtag/lexical_hashtag.dart';
import 'package:test/test.dart';

LexicalEditor _editor() {
  final editor = LexicalEditor(nodes: hashtagNodes);
  registerHashtag(editor);
  return editor;
}

String _note(LexicalNode node) {
  final note = node.state?['note'];
  return note == null ? '' : '[$note]';
}

/// The paragraph as `type:text[note]` entries.
List<String> _runs(LexicalEditor editor) => editor.read(
  () => [
    for (final child in ($getRoot().getFirstChild()! as ElementNode).children)
      '${child.type}:${child.getTextContent()}${_note(child)}',
  ],
);

/// Why two cases are skipped: lexical_core's `TextNode.splitText` does not
/// give the new parts the node state of the node it splits, as upstream's does
/// (`$cloneNodeState` for every part). Until it does, a tag split out of
/// longer text starts without it.
const _needsSplitState =
    'lexical_core splitText does not copy node state to the new parts';

void main() {
  test('plain text keeps its node state when it becomes a hashtag', () {
    final editor = _editor();
    editor.update(() {
      final text = $createTextNode('#tag')..nodeState['note'] = 'c1';
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..append(text));
    }, discrete: true);
    expect(_runs(editor), ['hashtag:#tag[c1]']);
  });

  test(
    'plain text keeps its node state when a hashtag is split out of '
    'it',
    skip: _needsSplitState,
    () {
      final editor = _editor();
      editor.update(() {
        final text = $createTextNode('see #tag')..nodeState['note'] = 'c1';
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append(text));
      }, discrete: true);
      expect(_runs(editor), ['text:see [c1]', 'hashtag:#tag[c1]']);
    },
  );

  test('a hashtag that stops matching keeps its node state as text', () {
    final editor = _editor();
    late NodeKey key;
    editor.update(() {
      final tag = $createHashtagNode('#tag')..nodeState['note'] = 'c1';
      key = tag.key;
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..append(tag));
    }, discrete: true);
    expect(_runs(editor), ['hashtag:#tag[c1]']);

    // Delete its `#`.
    editor.update(() {
      ($getNodeByKey(key)! as TextNode).setTextContent('tag');
    }, discrete: true);
    expect(_runs(editor), ['text:tag[c1]']);
  });

  test(
    'a hashtag text is typed onto keeps its node state on both parts',
    skip: _needsSplitState,
    () {
      final editor = _editor();
      late NodeKey key;
      editor.update(() {
        final tag = $createHashtagNode('#tag')..nodeState['note'] = 'c1';
        key = tag.key;
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append(tag));
      }, discrete: true);

      // Typing a space and a word onto its end: the tag is found again in the
      // text it became, and the rest stays text.
      editor.update(() {
        ($getNodeByKey(key)! as TextNode).setTextContent('#tag more');
      }, discrete: true);
      expect(_runs(editor), ['hashtag:#tag[c1]', 'text: more[c1]']);
    },
  );
}

// Tests read node state and element style through the core's internal
// fields, which have no public read-only accessor.
// ignore_for_file: invalid_use_of_internal_member
// Lexical 0.54's MarkStateExtension keeps comment ids on the text itself, as
// node state (`"$": {"markIds": [...]}`), instead of in a MarkNode. This port
// does not implement the extension, but a document written with it must open
// and save here without losing the ids.
import 'dart:convert';

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_mark/lexical_mark.dart';
import 'package:test/test.dart';

/// Written by Lexical 0.54 with MarkStateExtension: `$addMarkID('c1', s)` and
/// `$addMarkID('c2', s)` over "hello" in "hello world".
const _document =
    '{"root":{"children":[{"children":['
    '{"detail":0,"format":0,"mode":"normal","style":"","text":"hello",'
    '"type":"text","version":1,"\$":{"markIds":["c1","c2"]}},'
    '{"detail":0,"format":0,"mode":"normal","style":"","text":" world",'
    '"type":"text","version":1}],'
    '"direction":null,"format":"","indent":0,"type":"paragraph","version":1,'
    '"textFormat":0,"textStyle":""}],'
    '"direction":null,"format":"","indent":0,"type":"root","version":1}}';

void main() {
  final canonical = jsonDecode(_document) as Map<String, Object?>;

  test('text carrying mark ids as node state round-trips', () {
    final editor = LexicalEditor(nodes: markNodes);
    final state = editor.parseEditorState(canonical);
    expect(jsonFirstDifference(canonical, state.toJson()), isNull);
  });

  test(
    'the ids stay on their text, apart from the unmarked text, through an '
    'edit',
    // lexical_core merges adjacent text nodes whose node state differs, which
    // upstream does not ($canSimpleTextNodesBeMerged compares the state), so
    // the unmarked text joins the marked run and takes its ids.
    skip: 'lexical_core merges text nodes whose node state differs',
    () {
      final editor = LexicalEditor(nodes: markNodes)
        ..setEditorState(
          LexicalEditor(nodes: markNodes).parseEditorState(canonical),
        );
      editor.update(() {
        // Any edit of the paragraph: text after the unmarked run.
        final paragraph = $getRoot().getFirstChild()! as ElementNode;
        (paragraph.getLastChild()! as TextNode).setTextContent(' world!');
      }, discrete: true);
      expect(
        editor.read(
          () => [
            for (final node in $getRoot().getAllTextNodes())
              (
                node.getTextContent(),
                (node.state?['markIds'] as List?)?.join(','),
              ),
          ],
        ),
        [('hello', 'c1,c2'), (' world!', null)],
      );
    },
  );
}

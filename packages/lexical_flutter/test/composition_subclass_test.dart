// Composing into a TextNode subclass through the platform input path.
// Upstream: facebook/lexical#9291
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_flutter/lexical_flutter.dart';

/// A TextNode subclass in normal mode, the shape of a highlight.
class _HighlightNode extends TextNode {
  _HighlightNode([super.text, super.mode]);

  @override
  String get type => 'highlight';

  @override
  _HighlightNode clone() => _HighlightNode(getTextContent(), getMode());
}

LexicalEditor _editor() {
  final editor = LexicalEditor(
    nodes: [
      NodeSpec<_HighlightNode>(type: 'highlight', create: _HighlightNode.new),
    ],
  );
  registerRichText(editor);
  return editor;
}

/// `hello ` followed by a highlight holding `world`, caret [offset] into it.
NodeKey _seed(
  LexicalEditor editor,
  int offset, {
  TextMode mode = TextMode.normal,
}) {
  late NodeKey key;
  editor.update(() {
    final highlight = _HighlightNode('world', mode);
    highlight.getWritable<TextNode>().nodeState['id'] = 'h1';
    $getRoot()
      ..clear()
      ..append(
        $createParagraphNode()
          ..append($createTextNode('hello '))
          ..append(highlight),
      );
    highlight.select(offset, offset);
    key = highlight.key;
  }, discrete: true);
  return key;
}

/// Composes [text] at flat [at], then commits it, as an input method does.
void _compose(LexicalInput input, String text, int at) {
  input.applyDeltasForTesting([
    TextEditingDeltaInsertion(
      oldText: input.lastKnownValue.text,
      textInserted: text,
      insertionOffset: at,
      selection: TextSelection.collapsed(offset: at + text.length),
      composing: TextRange(start: at, end: at + text.length),
    ),
  ]);
  input.applyDeltasForTesting([
    TextEditingDeltaNonTextUpdate(
      oldText: input.lastKnownValue.text,
      selection: TextSelection.collapsed(offset: at + text.length),
      composing: TextRange.empty,
    ),
  ]);
}

List<String> _runs(LexicalEditor editor) => editor.read(
  () => [
    for (final node in $getRoot().getAllTextNodes().cast<TextNode>())
      '${node.type}:${node.getTextContent()}',
  ],
);

void main() {
  for (final (where, offset, expected) in [
    ('in the middle', 3, 'wor仮名ld'),
    ('at the end', 5, 'world仮名'),
  ]) {
    test('composing $where keeps its type, key and node state', () {
      final editor = _editor();
      final key = _seed(editor, offset);
      final input = LexicalInput(editor: editor)..primeForTesting();
      _compose(input, '仮名', 6 + offset);

      expect(_runs(editor), ['text:hello ', 'highlight:$expected']);
      editor.read(() {
        final node = $getNodeByKey(key);
        expect(node, isA<_HighlightNode>());
        expect(node!.nodeState['id'], 'h1');
      });
    });
  }

  test('composing in the middle of a segmented subclass still ends as plain '
      'text', () {
    final editor = _editor();
    _seed(editor, 3, mode: TextMode.segmented);
    final input = LexicalInput(editor: editor)..primeForTesting();
    _compose(input, '仮名', 9);
    expect(
      editor.read(
        () => [
          for (final node in $getRoot().getAllTextNodes().cast<TextNode>())
            '${node.type}:${node.getMode().name}',
        ],
      ),
      ['text:normal'],
    );
    expect(editor.read(() => $getRoot().getTextContent()), 'hello wor仮名ld');
  });
}

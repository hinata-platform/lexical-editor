// Return from a software keyboard, as the platform input path delivers it.
// These upstream fixes live in browser event handling; the cases check that
// the same keystrokes, arriving as text editing deltas, end where they should.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_flutter/lexical_flutter.dart';

LexicalEditor _editor(List<String> paragraphs, int caret) {
  final editor = LexicalEditor();
  registerRichText(editor);
  editor.update(() {
    final root = $getRoot()..clear();
    for (final text in paragraphs) {
      root.append($createParagraphNode()..append($createTextNode(text)));
    }
    final first = $getRoot().getFirstChild()! as ElementNode;
    (first.getFirstChild()! as TextNode).select(caret, caret);
  }, discrete: true);
  return editor;
}

List<String> _blocks(LexicalEditor editor) => editor.read(
  () => $getRoot().children.map((node) => node.getTextContent()).toList(),
);

int _caretBlock(LexicalEditor editor) => editor.read(() {
  final selection = $getSelection()! as RangeSelection;
  return $getNearestBlock(selection.focus.getNode()!).indexWithinParent;
});

TextEditingDeltaInsertion _insert(LexicalInput input, String text, int at) =>
    TextEditingDeltaInsertion(
      oldText: input.lastKnownValue.text,
      textInserted: text,
      insertionOffset: at,
      selection: TextSelection.collapsed(offset: at + text.length),
      composing: TextRange.empty,
    );

void main() {
  // Upstream: facebook/lexical#8941
  test('Return that accepts an autocorrection moves one block, not two', () {
    final editor = _editor(['abc', 'next'], 3);
    final input = LexicalInput(editor: editor)..primeForTesting();
    final replacement = TextEditingDeltaReplacement(
      oldText: input.lastKnownValue.text,
      replacementText: 'ABC',
      replacedRange: const TextRange(start: 0, end: 3),
      selection: const TextSelection.collapsed(offset: 3),
      composing: TextRange.empty,
    );
    input.applyDeltasForTesting([
      replacement,
      TextEditingDeltaInsertion(
        oldText: replacement.apply(input.lastKnownValue).text,
        textInserted: '\n',
        insertionOffset: 3,
        selection: const TextSelection.collapsed(offset: 4),
        composing: TextRange.empty,
      ),
    ]);
    expect(_blocks(editor), ['ABC', '', 'next']);
    expect(_caretBlock(editor), 1);
  });

  // Upstream: facebook/lexical#9745
  test('Return after a symbol starts a new paragraph', () {
    final editor = _editor(['10'], 2);
    final input = LexicalInput(editor: editor)..primeForTesting();
    input.applyDeltasForTesting([_insert(input, '%', 2)]);
    input.applyDeltasForTesting([_insert(input, '\n', 3)]);
    expect(_blocks(editor), ['10%', '']);
    // A paragraph break, not a line break inside the first block.
    expect(
      editor.read(
        () => ($getRoot().getFirstChild()! as ElementNode).children
            .map((node) => node.type)
            .toList(),
      ),
      ['text'],
    );
    expect(_caretBlock(editor), 1);
  });
}

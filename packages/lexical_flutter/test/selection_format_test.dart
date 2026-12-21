import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_flutter/lexical_flutter.dart';

// Lexical gives the selection the format of where the user put it on every
// browser selectionchange (onSelectionChange, 0.48 and 0.54), so a letter
// typed into bold text is bold. Before, the port typed it plain:
// [Hal:1, x:0, lo:1].

LexicalEditor _editor() {
  final editor = LexicalEditor();
  registerRichText(editor);
  editor.update(() {
    $getRoot()
      ..clear()
      ..append(
        $createParagraphNode()
          ..append($createTextNode('Hallo')..setFormat(TextFormat.bold.bit))
          ..append($createTextNode(' Welt')),
      );
  }, discrete: true);
  return editor;
}

List<String> _runs(LexicalEditor editor) => editor.read(
  () => [
    for (final node in $getRoot().getAllTextNodes())
      '${node.getTextContent()}:${(node as TextNode).getFormat()}',
  ],
);

void _caretIn(LexicalEditor editor, int run, int offset) => editor.update(
  () => ($getRoot().getAllTextNodes()[run] as TextNode).select(offset, offset),
  discrete: true,
);

TextEditingDeltaInsertion _insert(LexicalInput input, String text, int at) =>
    TextEditingDeltaInsertion(
      oldText: input.lastKnownValue.text,
      textInserted: text,
      insertionOffset: at,
      selection: TextSelection.collapsed(offset: at + text.length),
      composing: TextRange.empty,
    );

void main() {
  test('a caret the input method moves into bold text types bold', () {
    final editor = _editor();
    _caretIn(editor, 1, 3);
    final input = LexicalInput(editor: editor)..primeForTesting();
    input.applyDeltasForTesting([
      TextEditingDeltaNonTextUpdate(
        oldText: input.lastKnownValue.text,
        selection: const TextSelection.collapsed(offset: 3),
        composing: TextRange.empty,
      ),
    ]);
    input.applyDeltasForTesting([_insert(input, 'x', 3)]);
    expect(_runs(editor), ['Halxlo:1', ' Welt:0']);
  });

  test('a format chosen at the caret is kept for the next letter', () {
    final editor = _editor();
    _caretIn(editor, 1, 5);
    editor.dispatchCommand(formatTextCommand, TextFormat.italic);
    final input = LexicalInput(editor: editor)..primeForTesting();
    final end = input.lastKnownValue.selection.baseOffset;
    input.applyDeltasForTesting([_insert(input, 'x', end)]);
    expect(_runs(editor), ['Hallo:1', ' Welt:0', 'x:2']);
  });

  testWidgets('a tap into bold text makes the caret bold', (tester) async {
    final editor = _editor();
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Padding(
            padding: const EdgeInsets.only(left: 40, top: 60),
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 300,
                height: 120,
                child: LexicalEditable(
                  editor: editor,
                  focusNode: focusNode,
                  scrollable: false,
                  cursorBlinkInterval: Duration.zero,
                  theme: const LexicalTheme(
                    baseTextStyle: TextStyle(fontSize: 14, height: 1.4),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Into "Hallo", the first run.
    await tester.tapAt(const Offset(52, 70));
    await tester.pump();
    await tester.pump(kDoubleTapTimeout);
    expect(
      editor.read(() {
        final selection = $getSelection()! as RangeSelection;
        return (selection.anchor.getNode()!.getTextContent(), selection.format);
      }),
      ('Hallo', TextFormat.bold.bit),
    );
  });
}

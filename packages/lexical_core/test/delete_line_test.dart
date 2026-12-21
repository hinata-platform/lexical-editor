// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

void main() {
  // Upstream: facebook/lexical#9301
  group('deleting a line that starts with an inline decorator', () {
    const lineText = ' tu vw xy';

    LexicalEditor seed(void Function(ElementNode p, TextNode text) select) {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final text = $createTextNode(lineText);
        final paragraph = $createParagraphNode()
          ..append($createTextNode('pq rs'))
          ..append($createLineBreakNode())
          ..append(TestChipNode())
          ..append(text);
        $getRoot()
          ..clear()
          ..append(paragraph);
        select(paragraph, text);
      });
      return editor;
    }

    for (final offset in [0, 1, 4, 9]) {
      test('backwards from offset $offset stops at the line break', () {
        final editor = seed((_, text) => text.select(offset, offset));
        editor.dispatchCommand(deleteLineCommand, true);
        expect(firstBlockChildren(editor), [
          'pq rs',
          'linebreak',
          if (offset < lineText.length) lineText.substring(offset),
        ]);
      });
    }

    test('backwards from the start of that line deletes the line break', () {
      final editor = seed((paragraph, _) => paragraph.select(2, 2));
      editor.dispatchCommand(deleteLineCommand, true);
      expect(firstBlockChildren(editor), ['pq rs', 'test-chip', lineText]);
    });

    test('forwards from the first line stops at the line break', () {
      final editor = seed((paragraph, _) {
        (paragraph.getFirstChild()! as TextNode).select(2, 2);
      });
      editor.dispatchCommand(deleteLineCommand, false);
      expect(firstBlockChildren(editor), [
        'pq',
        'linebreak',
        'test-chip',
        lineText,
      ]);
    });
  });

  test('backwards from the start of a block joins it to the one before', () {
    final editor = selectionTestEditor();
    updateNow(editor, () {
      final second = $createTextNode('cd');
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..append($createTextNode('ab')))
        ..append($createParagraphNode()..append(second));
      second.select(0, 0);
    });
    editor.dispatchCommand(deleteLineCommand, true);
    expect(
      editor.read(
        () => $getRoot().children.map((n) => n.getTextContent()).toList(),
      ),
      ['abcd'],
    );
  });
}

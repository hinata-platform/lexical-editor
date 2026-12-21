// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

void main() {
  // Upstream: facebook/lexical#8912
  test('a derived style patch applies once to an empty block', () {
    final editor = selectionTestEditor();
    var calls = 0;
    updateNow(editor, () {
      final paragraph = $createParagraphNode();
      $getRoot()
        ..clear()
        ..append(paragraph);
      paragraph.selectStart();
    });
    updateNow(editor, () {
      $patchStyleText($getSelection(), {
        'font-size': StyleValue.derived((current) {
          calls++;
          final size = int.parse((current ?? '16px').replaceAll('px', ''));
          return '${size + 2}px';
        }),
      });
    });
    editor.read(() {
      final paragraph = $getRoot().getFirstChild()! as ElementNode;
      expect(getStyleObjectFromCss(currentRange().style)['font-size'], '18px');
      expect(
        getStyleObjectFromCss(paragraph.getTextStyle())['font-size'],
        '18px',
      );
    });
    expect(calls, 2, reason: 'once for the caret, once for the block');
  });
}

import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

LexicalEditor _editor() {
  final editor = LexicalEditor(nodes: codeNodes);
  registerRichText(editor);
  registerCode(editor);
  registerCodeHighlighting(editor);
  return editor;
}

void main() {
  // Upstream: facebook/lexical#9056
  group('highlighting keeps the caret where it was', () {
    for (final (source, expected) in [
      ('\nfoo', 'X\nfoo'),
      ('\n\nfoo', 'X\n\nfoo'),
      ('foo\nbar', 'Xfoo\nbar'),
    ]) {
      test('at the start of ${source.replaceAll('\n', r'\n')}', () {
        final editor = _editor();
        editor.update(() {
          final code = $createCodeNode('javascript');
          $getRoot()
            ..clear()
            ..append(code);
          code.append($createTextNode(source));
          // The caret at the very start of the block, while its content is
          // still one text node, so highlighting has to put it back.
          $setSelection(
            RangeSelection(
              Point(code.key, 0, PointType.element),
              Point(code.key, 0, PointType.element),
            ),
          );
        }, discrete: true);

        editor.read(() {
          final selection = $getSelection()! as RangeSelection;
          for (final point in [selection.anchor, selection.focus]) {
            expect(point.offset, greaterThanOrEqualTo(0));
            if (point.type == PointType.text) {
              expect(
                point.offset,
                lessThanOrEqualTo(point.getNode()!.getTextContentSize()),
              );
            }
          }
        });

        editor.update(
          () => ($getSelection()! as RangeSelection).insertText('X'),
          discrete: true,
        );
        expect(
          editor.read(() => $getRoot().getFirstChild()!.getTextContent()),
          expected,
        );
      });
    }

    test('a caret outside the block is not dragged into it', () {
      final editor = _editor();
      editor.update(() {
        final after = $createTextNode('after');
        $getRoot()
          ..clear()
          ..appendAll([
            $createCodeNode('javascript')..append($createTextNode('let a')),
            $createParagraphNode()..append(after),
          ]);
        $setSelection(RangeSelection.collapsedText(after.key, 2));
      }, discrete: true);
      editor.read(() {
        final selection = $getSelection()! as RangeSelection;
        expect(selection.anchor.getNode()!.getTextContent(), 'after');
        expect(selection.anchor.offset, 2);
      });
    });
  });
}

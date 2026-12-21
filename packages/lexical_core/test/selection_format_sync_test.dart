import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

// Lexical's onSelectionChange (LexicalEvents.ts, 0.48 and 0.54) gives a
// selection the user moved the format and style of where it landed. The port
// has no selectionchange event; its widgets call this after every move.
LexicalEditor _editor() {
  final editor = LexicalEditor();
  editor.update(() {
    $getRoot()
      ..clear()
      ..append(
        $createParagraphNode()
          ..append(
            $createTextNode('fett')
              ..setFormat(TextFormat.bold.bit)
              ..setStyle('color: red'),
          )
          ..append($createTextNode(' normal'))
          ..append(
            $createTextNode('kursiv')
              ..setFormat(TextFormat.bold.bit | TextFormat.italic.bit),
          ),
      );
  }, discrete: true);
  return editor;
}

TextNode _run(int i) => $getRoot().getAllTextNodes()[i] as TextNode;

(int, String) _syncAfter(LexicalEditor editor, void Function() place) {
  late (int, String) result;
  editor.update(() {
    place();
    final selection = $getSelection()! as RangeSelection;
    $updateSelectionFormatFromContent(selection);
    result = (selection.format, selection.style);
  }, discrete: true);
  return result;
}

void main() {
  test('a caret in bold text takes its format and style', () {
    final editor = _editor();
    expect(_syncAfter(editor, () => _run(0).select(2, 2)), (
      TextFormat.bold.bit,
      'color: red',
    ));
  });

  test('a caret in plain text drops a format it had', () {
    final editor = _editor();
    _syncAfter(editor, () => _run(0).select(2, 2));
    expect(_syncAfter(editor, () => _run(1).select(3, 3)), (0, ''));
  });

  test('typing after a tap into bold text stays bold', () {
    final editor = _editor();
    _syncAfter(editor, () => _run(0).select(2, 2));
    editor.update(() {
      ($getSelection()! as RangeSelection).insertText('x');
    }, discrete: true);
    editor.read(() {
      expect(_run(0).getTextContent(), 'fextt');
      expect(_run(0).getFormat(), TextFormat.bold.bit);
    });
  });

  test('a range takes the format every covered run shares', () {
    final editor = _editor();
    expect(
      _syncAfter(editor, () {
        final selection = $getSelection();
        final first = _run(0);
        final last = _run(2);
        if (selection is RangeSelection) {
          selection.anchor.set(first.key, 1, PointType.text);
          selection.focus.set(last.key, 3, PointType.text);
        } else {
          $setSelection(
            RangeSelection(
              Point(first.key, 1, PointType.text),
              Point(last.key, 3, PointType.text),
            ),
          );
        }
      }).$1,
      0,
    );
    expect(
      _syncAfter(editor, () {
        final selection = $getSelection()! as RangeSelection;
        selection.anchor.set(_run(0).key, 0, PointType.text);
        selection.focus.set(_run(0).key, 4, PointType.text);
      }).$1,
      TextFormat.bold.bit,
    );
  });

  test('a caret in an empty paragraph takes the paragraph text format', () {
    final editor = LexicalEditor();
    editor.update(() {
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..setTextFormat(TextFormat.italic.bit));
    }, discrete: true);
    expect(
      _syncAfter(
        editor,
        () => ($getRoot().getFirstChild()! as ElementNode).selectStart(),
      ).$1,
      TextFormat.italic.bit,
    );
  });
}

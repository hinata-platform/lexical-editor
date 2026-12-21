import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';

void main() {
  const palette = LexicalPalette(surface: Color(0xFFF0F0F0));
  final theme = defaultLexicalTheme(
    baseTextStyle: const TextStyle(fontSize: 16),
    palette: palette,
  );

  /// A 3x3 table with headers and one coloured body cell, styled.
  ///
  /// `includeHeaders: true` makes the first row *and* the first column
  /// header cells, as upstream's does.
  ({
    Color? header,
    Color? body,
    Color? coloured,
    FontWeight? headerText,
    FontWeight? bodyText,
  })
  styles() {
    final editor = createLexicalEditor();
    editor.update(() {
      final table = $createTableNodeWithDimensions(3, 3, includeHeaders: true);
      $getRoot()
        ..clear()
        ..append(table);
      $computeTableGrid(table).at(2, 2)!.cell.setBackgroundColor('#fdf3d7');
    }, discrete: true);
    return editor.read(() {
      final grid = $computeTableGrid(
        $getRoot().children.whereType<TableNode>().single,
      );
      Color? fill(int row, int column) {
        final decoration = theme
            .blockStyleForNode(grid.at(row, column)!.cell)
            .decoration;
        return decoration is BoxDecoration ? decoration.color : null;
      }

      FontWeight? weight(int row, int column) => theme
          .blockStyleForNode(
            grid.at(row, column)!.cell.getFirstChild()! as ElementNode,
          )
          .textStyle
          ?.fontWeight;

      return (
        header: fill(0, 0),
        body: fill(1, 1),
        coloured: fill(2, 2),
        headerText: weight(0, 0),
        bodyText: weight(1, 1),
      );
    });
  }

  test('a header cell is shaded and its text is bold, as on Lexical web', () {
    final s = styles();
    expect(s.header, palette.surface);
    expect(s.headerText, FontWeight.w600);
  });

  test('a body cell is left as it was', () {
    final s = styles();
    expect(s.body, isNull);
    expect(s.bodyText, isNull);
  });

  test("a cell's own backgroundColor is painted", () {
    expect(styles().coloured, const Color(0xFFFDF3D7));
  });
}

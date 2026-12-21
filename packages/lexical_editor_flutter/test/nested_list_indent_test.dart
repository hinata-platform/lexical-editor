import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';

/// The left edges of the drawn bullets, in document order.
///
/// Body text is painted by the document's own render object, not by a text
/// widget, so the bullets are what can be measured: each one sits at the
/// start of its item's column.
List<double> _bullets(WidgetTester tester) => find
    .byWidgetPredicate((widget) {
      if (widget is! Container) return false;
      final decoration = widget.decoration;
      return decoration is BoxDecoration && decoration.shape == BoxShape.circle;
    })
    .evaluate()
    .map((element) => tester.getTopLeft(find.byWidget(element.widget)).dx)
    .toList();

Future<void> _pump(WidgetTester tester, void Function() build) async {
  final editor = createLexicalEditor()..update(build, discrete: true);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(800, 600)),
        child: LexicalEditorField(
          editor: editor,
          baseTextStyle: const TextStyle(fontSize: 16),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a list nested the way Lexical web nests it is indented', (
    tester,
  ) async {
    // Lexical web's Tab: the nested list in an item of its own, which holds
    // nothing else and so draws no bullet.
    await _pump(tester, () {
      $getRoot()
        ..clear()
        ..append(
          $createListNode(ListType.bullet)
            ..append($createListItemNode()..append($createTextNode('outer')))
            ..append(
              $createListItemNode()..append(
                $createListNode(ListType.bullet)..append(
                  $createListItemNode()..append($createTextNode('inner')),
                ),
              ),
            ),
        );
    });
    final bullets = _bullets(tester);
    expect(bullets, hasLength(2));
    expect(bullets[1], greaterThan(bullets[0]));
  });

  testWidgets('both nesting shapes indent by the same amount', (tester) async {
    await _pump(tester, () {
      $getRoot()
        ..clear()
        ..append(
          $createListNode(ListType.bullet)
            // This port's Tab: the nested list inside the previous item.
            ..append(
              $createListItemNode()
                ..append($createTextNode('a'))
                ..append(
                  $createListNode(ListType.bullet)..append(
                    $createListItemNode()..append($createTextNode('a1')),
                  ),
                ),
            )
            ..append($createListItemNode()..append($createTextNode('b')))
            // Lexical web's Tab.
            ..append(
              $createListItemNode()..append(
                $createListNode(
                  ListType.bullet,
                )..append($createListItemNode()..append($createTextNode('b1'))),
              ),
            ),
        );
    });
    // a, a1, b, b1
    final bullets = _bullets(tester);
    expect(bullets, hasLength(4));
    expect(bullets[3], bullets[1]);
    expect(bullets[3], greaterThan(bullets[2]));
  });
}

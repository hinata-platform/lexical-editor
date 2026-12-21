import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';

Map<String, Object?> _paragraph(String text) => {
  'children': [
    {'text': text, 'type': 'text'},
  ],
  'type': 'paragraph',
};

void main() {
  testWidgets('a quote that holds blocks draws each block on its own line', (
    tester,
  ) async {
    // Lexical writes this for `$createQuoteNode({shadowRoot: true})` holding
    // two paragraphs (compact form, as 0.54 exports it).
    final editor = createLexicalEditor();
    editor.setEditorState(
      editor.parseEditorState({
        'root': {
          'children': [
            {
              'children': [
                _paragraph('Erste Zeile'),
                _paragraph('Zweite Zeile'),
              ],
              'shadowRoot': true,
              'type': 'quote',
            },
          ],
          'type': 'root',
        },
      }),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: LexicalEditorField(
            editor: editor,
            baseTextStyle: const TextStyle(fontSize: 16),
            scrollable: false,
          ),
        ),
      ),
    );
    await tester.pump();

    Finder block(String text) => find.byWidgetPredicate(
      (w) => w is LexicalInlineBlock && w.span.toPlainText() == text,
    );
    expect(block('Erste Zeile'), findsOneWidget);
    expect(block('Zweite Zeile'), findsOneWidget);
    expect(
      tester.getRect(block('Zweite Zeile')).top,
      greaterThan(tester.getRect(block('Erste Zeile')).top),
    );
    expect(tester.takeException(), isNull);
  });
}

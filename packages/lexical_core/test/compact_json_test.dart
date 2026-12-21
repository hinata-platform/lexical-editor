import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

/// Lexical 0.51 added an opt-in compact export (`editorState.toJSON(true)`)
/// that omits every property equal to its schema default and every property
/// the parser derives. Documents written that way must read back as the same
/// document; the port keeps writing the legacy form, which every Lexical
/// version reads.
void main() {
  Map<String, Object?> paragraphWith(List<Map<String, Object?>> children) => {
    'root': {
      'type': 'root',
      'children': [
        {'type': 'paragraph', 'children': children},
      ],
    },
  };

  // Upstream: facebook/lexical#8602 — TabNode's detail and mode are fixed, so
  // its schema derives them on import and the compact form omits them.
  test('a compact tab reads as an unmergeable tab', () {
    final editor = LexicalEditor();
    final state = editor.parseEditorState(
      paragraphWith([
        {'type': 'text', 'text': 'a'},
        {'type': 'tab'},
        {'type': 'text', 'text': 'b'},
      ]),
    );
    final tab =
        (((state.toJson()['root']! as Map)['children']! as List).single
                as Map)['children']!
            as List;
    expect(tab[1], {
      'detail': 2,
      'format': 0,
      'mode': 'normal',
      'style': '',
      'text': '\t',
      'type': 'tab',
      'version': 1,
    });
  });

  test('a tab never takes a foreign detail or mode from the wire', () {
    final editor = LexicalEditor();
    final state = editor.parseEditorState(
      paragraphWith([
        {'type': 'tab', 'detail': 0, 'mode': 'token'},
      ]),
    );
    state.read(() {
      final paragraph = $getRoot().getFirstChild()! as ElementNode;
      final tab = paragraph.getFirstChild()! as TabNode;
      expect(tab.isUnmergeable, isTrue);
      expect(tab.getMode(), TextMode.normal);
    });
  });
}

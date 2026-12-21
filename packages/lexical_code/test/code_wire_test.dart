import 'dart:convert';

import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(nodes: codeNodes);

/// Documents as real Lexical writes them: `full` is the canonical JSON of
/// Lexical 0.48 and 0.54 (identical for these), `compact` is
/// `editorState.toJSON(true)` of Lexical 0.54, which parses back to `full`
/// upstream. Both must decode to `full` here.
const _cases = <String, (String, String)>{
  'a code block with a theme and no language': (
    r'''{"root": {"children": [{"children": [{"detail": 0, "format": 0, "mode": "normal", "style": "", "text": "let a", "type": "text", "version": 1}], "direction": null, "format": "left", "indent": 5, "theme": "$`M", "type": "code", "version": 1}], "direction": null, "format": "", "indent": 0, "type": "root", "version": 1}}''',
    r'''{"root": {"children": [{"children": [{"text": "let a", "type": "text"}], "format": "left", "indent": 5, "theme": "$`M", "type": "code"}], "type": "root"}}''',
  ),
  'a code block with a theme and a language': (
    r'''{"root": {"children": [{"children": [{"detail": 0, "format": 0, "mode": "normal", "style": "", "text": "let a", "type": "text", "version": 1}], "direction": "ltr", "format": "start", "indent": 5, "language": "e_}", "theme": "UrV&", "type": "code", "version": 1}], "direction": null, "format": "", "indent": 0, "type": "root", "version": 1}}''',
    r'''{"root": {"children": [{"children": [{"text": "let a", "type": "text"}], "direction": "ltr", "format": "start", "indent": 5, "language": "e_}", "theme": "UrV&", "type": "code"}], "type": "root"}}''',
  ),
  'a code block with neither': (
    r'''{"root": {"children": [{"children": [{"detail": 0, "format": 0, "mode": "normal", "style": "", "text": "let a", "type": "text", "version": 1}], "direction": null, "format": "start", "indent": 0, "type": "code", "version": 1}], "direction": null, "format": "", "indent": 0, "type": "root", "version": 1}}''',
    r'''{"root": {"children": [{"children": [{"text": "let a", "type": "text"}], "format": "start", "type": "code"}], "type": "root"}}''',
  ),
  'a highlight run without a highlight type': (
    r'''{"root": {"children": [{"children": [{"detail": 1, "format": 0, "mode": "token", "style": "'b", "text": "x", "type": "code-highlight", "version": 1}], "direction": null, "format": "", "indent": 0, "type": "code", "version": 1}], "direction": null, "format": "", "indent": 0, "type": "root", "version": 1}}''',
    r'''{"root": {"children": [{"children": [{"detail": 1, "mode": "token", "style": "'b", "text": "x", "type": "code-highlight"}], "type": "code"}], "type": "root"}}''',
  ),
};

void main() {
  for (final MapEntry(key: name, value: (full, compact)) in _cases.entries) {
    final canonical = jsonDecode(full) as Map<String, Object?>;
    test('$name round-trips as Lexical writes it', () {
      final decoded = _editor().parseEditorState(canonical).toJson();
      expect(jsonFirstDifference(canonical, decoded), isNull);
    });
    test('$name reads its compact export as the full one', () {
      final decoded = _editor()
          .parseEditorState(jsonDecode(compact) as Map<String, Object?>)
          .toJson();
      expect(jsonFirstDifference(canonical, decoded), isNull);
    });
  }

  test('an unset language, theme and highlight type are left out', () {
    // Lexical's setters store `value || undefined`, and JSON drops an
    // undefined field: a fresh block and run write none of the three.
    final editor = _editor();
    editor.update(() {
      $getRoot().append(
        $createCodeNode()..append($createCodeHighlightNode('a')),
      );
    }, discrete: true);
    final code =
        ((editor.toJson()['root']! as Map)['children']! as List).first as Map;
    expect(code.containsKey('language'), isFalse);
    expect(code.containsKey('theme'), isFalse);
    final run = (code['children']! as List).first as Map;
    expect(run.containsKey('highlightType'), isFalse);
  });

  test('a theme survives an edit and a clone', () {
    final editor = _editor();
    editor.update(() {
      $getRoot().append(
        $createCodeNode('dart')
          ..setTheme('dark')
          ..append($createTextNode('x')),
      );
    }, discrete: true);
    editor.update(() {
      ($getRoot().getFirstChild()! as CodeNode).setIndent(1);
    }, discrete: true);
    expect(
      editor.read(() => ($getRoot().getFirstChild()! as CodeNode).theme),
      'dark',
    );
  });
}

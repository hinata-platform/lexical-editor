// material_ui and cupertino_ui need Flutter 3.47; this set supports 3.27.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_flutter/lexical_flutter.dart';

// On the web, once semantics are on before the first text input of a page,
// the engine edits only through a focused semantics node that is a text field:
// that node's own <textarea> carries the keys. An editable that does not
// report itself as one gets no element at all, and every key typed into it is
// lost. These tests pin the node the engine looks for.

LexicalEditor _editor() {
  final editor = LexicalEditor();
  registerRichText(editor);
  editor.update(() {
    $getRoot()
      ..clear()
      ..append($createParagraphNode()..append($createTextNode('Hello')));
  }, discrete: true);
  return editor;
}

/// The editor [_pump] put on screen last.
late LexicalEditor _shown;

Future<FocusNode> _pump(
  WidgetTester tester, {
  bool autofocus = true,
  bool readOnly = false,
}) async {
  final focus = FocusNode();
  addTearDown(focus.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: LexicalEditable(
          editor: _shown = _editor(),
          focusNode: focus,
          autofocus: autofocus,
          readOnly: readOnly,
          scrollable: false,
          cursorBlinkInterval: Duration.zero,
          theme: const LexicalTheme(
            baseTextStyle: TextStyle(fontSize: 14, height: 1.4),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return focus;
}

SemanticsNode _field(WidgetTester tester) =>
    tester.getSemantics(find.byType(LexicalEditable));

void main() {
  testWidgets('the editor is an enabled, multiline text field', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, autofocus: false);

    expect(
      _field(tester),
      isSemantics(
        isTextField: true,
        isMultiline: true,
        hasEnabledState: true,
        isEnabled: true,
        isReadOnly: false,
        isFocusable: true,
        isFocused: false,
      ),
    );
    handle.dispose();
  });

  testWidgets('the field reports focus when the editor has it', (tester) async {
    final handle = tester.ensureSemantics();
    final focus = await _pump(tester);

    expect(focus.hasFocus, isTrue);
    expect(_field(tester), isSemantics(isTextField: true, isFocused: true));
    handle.dispose();
  });

  testWidgets('a semantics focus action focuses the editor', (tester) async {
    final handle = tester.ensureSemantics();
    final focus = await _pump(tester, autofocus: false);
    expect(focus.hasFocus, isFalse);

    final node = _field(tester);
    node.owner!.performAction(node.id, SemanticsAction.focus);
    await tester.pump();

    expect(focus.hasFocus, isTrue);
    handle.dispose();
  });

  testWidgets('a read-only editor is a read-only text field', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, autofocus: false, readOnly: true);

    expect(_field(tester), isSemantics(isTextField: true, isReadOnly: true));
    handle.dispose();
  });

  group('the input connection', () {
    tearDown(() => LexicalInput.debugSemanticsEditingOverride = null);

    testWidgets('asks for deltas by default', (tester) async {
      await _pump(tester);
      expect(tester.testTextInput.setClientArgs?['enableDeltaModel'], isTrue);
    });

    // The web engine's semantics text field drops every delta; whole values
    // arrive intact.
    testWidgets('asks for whole values where the web engine edits through '
        'its semantics text field', (tester) async {
      LexicalInput.debugSemanticsEditingOverride = true;
      await _pump(tester);
      expect(tester.testTextInput.setClientArgs?['enableDeltaModel'], isFalse);

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Hello!',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pump();
      expect(_shown.read(() => $getRoot().getTextContent()), 'Hello!');
    });
  });
}

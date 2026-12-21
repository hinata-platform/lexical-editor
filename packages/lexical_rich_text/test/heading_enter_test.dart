// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

import 'support/rich_text_harness.dart';

void main() {
  // Upstream: facebook/lexical#8926
  test('splitting a heading keeps its alignment', () {
    final editor = richTextTestEditor();
    buildDocument(editor, (root) {
      final run = $createTextNode('hello world');
      root.append(
        $createHeadingNode(HeadingTag.h1)
          ..setFormat(ElementFormat.center)
          ..append(run),
      );
      run.select(5, 5);
    });
    editor.dispatchCommand(insertParagraphCommand, null);
    expect(rootTypes(editor), ['heading', 'heading']);
    expect(
      editor.read(
        () => ($getRoot().getLastChild()! as ElementNode).getFormat(),
      ),
      ElementFormat.center,
    );
  });

  // Upstream: facebook/lexical#9295
  group('Enter in a heading after a line break or an inline decorator', () {
    void enter(LexicalEditor editor, void Function(RootNode root) build) {
      buildDocument(editor, build);
      editor.dispatchCommand(insertParagraphCommand, null);
    }

    HeadingNode heading(RootNode root, List<LexicalNode> children) {
      final node = $createHeadingNode(HeadingTag.h1)..appendAll(children);
      root.append(node);
      return node;
    }

    test('start of the text after a line break splits the heading', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        final second = $createTextNode('second');
        heading(root, [
          $createTextNode('first'),
          $createLineBreakNode(),
          second,
        ]);
        second.select(0, 0);
      });
      expect(describeBlocks(editor), [
        ['h1', 'first', 'linebreak'],
        ['h1', 'second'],
      ]);
    });

    test('just after an inline decorator splits the heading', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        final text = $createTextNode(' b');
        heading(root, [$createTextNode('a '), TestChipNode(), text]);
        text.select(0, 0);
      });
      expect(describeBlocks(editor), [
        ['h1', 'a ', 'test-chip'],
        ['h1', ' b'],
      ]);
    });

    test('end of a heading that ends with a line break adds a paragraph', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        heading(root, [
          $createTextNode('first'),
          $createLineBreakNode(),
        ]).select(2, 2);
      });
      expect(describeBlocks(editor), [
        ['h1', 'first', 'linebreak'],
        ['paragraph'],
      ]);
    });

    test('end of a heading that ends with an inline decorator adds a '
        'paragraph', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        heading(root, [$createTextNode('a '), TestChipNode()]).select(2, 2);
      });
      expect(describeBlocks(editor), [
        ['h1', 'a ', 'test-chip'],
        ['paragraph'],
      ]);
    });

    test('start of the heading adds a paragraph above', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        final first = $createTextNode('first');
        heading(root, [
          first,
          $createLineBreakNode(),
          $createTextNode('second'),
        ]);
        first.select(0, 0);
      });
      expect(describeBlocks(editor), [
        ['paragraph'],
        ['h1', 'first', 'linebreak', 'second'],
      ]);
    });

    test('start of the heading before an inline decorator adds a paragraph '
        'above', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        heading(root, [TestChipNode(), $createTextNode(' b')]).select(0, 0);
      });
      expect(describeBlocks(editor), [
        ['paragraph'],
        ['h1', 'test-chip', ' b'],
      ]);
    });

    test('middle of a word splits the heading', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        final second = $createTextNode('second');
        heading(root, [
          $createTextNode('first'),
          $createLineBreakNode(),
          second,
        ]);
        second.select(3, 3);
      });
      expect(describeBlocks(editor), [
        ['h1', 'first', 'linebreak', 'sec'],
        ['h1', 'ond'],
      ]);
    });

    test('end of the text adds a paragraph', () {
      final editor = richTextTestEditor();
      enter(editor, (root) {
        final second = $createTextNode('second');
        heading(root, [
          $createTextNode('first'),
          $createLineBreakNode(),
          second,
        ]);
        second.select(6, 6);
      });
      expect(describeBlocks(editor), [
        ['h1', 'first', 'linebreak', 'second'],
        ['paragraph'],
      ]);
    });
  });
}

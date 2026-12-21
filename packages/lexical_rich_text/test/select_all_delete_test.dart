// Translated from Lexical 0.49–0.54 fixes; each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

import 'support/rich_text_harness.dart';

void main() {
  // Upstream: facebook/lexical#8884
  group('select all, then delete, leaves an empty paragraph', () {
    for (final MapEntry(key: name, value: gesture) in wipeGestures.entries) {
      for (final backwards in [true, false]) {
        test('$name (backwards: $backwards) over a lone heading', () {
          final editor = richTextTestEditor();
          buildDocument(editor, (root) {
            root.append(
              $createHeadingNode(HeadingTag.h1)..append($createTextNode('hi')),
            );
          });
          selectAllAnd(editor, (s) => gesture(s, backwards));
          expect(rootTypes(editor), ['paragraph']);
          expect(editor.read(() => $getRoot().getAllTextNodes()), isEmpty);
        });

        test('$name (backwards: $backwards) over a lone quote', () {
          final editor = richTextTestEditor();
          buildDocument(editor, (root) {
            root.append($createQuoteNode()..append($createTextNode('hi')));
          });
          selectAllAnd(editor, (s) => gesture(s, backwards));
          expect(rootTypes(editor), ['paragraph']);
        });

        test('$name (backwards: $backwards) over a container then a '
            'paragraph', () {
          final editor = richTextTestEditor();
          buildDocument(editor, (root) {
            root
              ..append(
                TestBoxNode()..append(
                  $createParagraphNode()..append($createTextNode('item')),
                ),
              )
              ..append($createParagraphNode()..append($createTextNode('p')));
          });
          selectAllAnd(editor, (s) => gesture(s, backwards));
          expect(rootTypes(editor), ['paragraph']);
          expect(editor.read(() => $getRoot().getAllTextNodes()), isEmpty);
        });

        test('$name (backwards: $backwards) with a paragraph first', () {
          final editor = richTextTestEditor();
          buildDocument(editor, (root) {
            root
              ..append($createParagraphNode()..append($createTextNode('hi')))
              ..append(
                $createHeadingNode(HeadingTag.h1)
                  ..append($createTextNode('there')),
              );
          });
          selectAllAnd(editor, (s) => gesture(s, backwards));
          expect(rootTypes(editor), ['paragraph']);
        });
      }
    }

    for (final backwards in [true, false]) {
      test('deleteLine (backwards: $backwards) over a lone heading', () {
        final editor = richTextTestEditor();
        buildDocument(editor, (root) {
          root.append(
            $createHeadingNode(HeadingTag.h1)..append($createTextNode('hi')),
          );
        });
        selectAllAnd(editor, (s) => s.deleteLine(backwards: backwards));
        expect(rootTypes(editor), ['paragraph']);
      });

      test('deleteLine (backwards: $backwards) over a lone quote', () {
        final editor = richTextTestEditor();
        buildDocument(editor, (root) {
          root.append($createQuoteNode()..append($createTextNode('hi')));
        });
        selectAllAnd(editor, (s) => s.deleteLine(backwards: backwards));
        expect(rootTypes(editor), ['paragraph']);
      });
    }

    test('typing after the wipe writes into the fresh paragraph', () {
      final editor = richTextTestEditor();
      buildDocument(editor, (root) {
        root.append(
          $createHeadingNode(HeadingTag.h1)..append($createTextNode('hi')),
        );
      });
      selectAllAnd(editor, (s) => s.deleteCharacter(backwards: true));
      editor.dispatchCommand(insertTextCommand, 'neu');
      expect(describeBlocks(editor), [
        ['paragraph', 'neu'],
      ]);
    });

    test('replacing all text in a lone heading keeps the heading', () {
      final editor = richTextTestEditor();
      buildDocument(editor, (root) {
        root.append(
          $createHeadingNode(HeadingTag.h1)..append($createTextNode('hi')),
        );
      });
      selectAllAnd(editor, (s) => s.insertText('there'));
      expect(describeBlocks(editor), [
        ['h1', 'there'],
      ]);
    });
  });

  // Upstream: facebook/lexical#8884, facebook/lexical#9236
  group('a delete that only empties the first block keeps it', () {
    for (final backwards in [true, false]) {
      test('backwards: $backwards', () {
        final editor = richTextTestEditor();
        buildDocument(editor, (root) {
          final heading = $createHeadingNode(HeadingTag.h1)
            ..append($createTextNode('abc'));
          root
            ..append(heading)
            ..append($createParagraphNode()..append($createTextNode('def')));
          (heading.getFirstChild()! as TextNode).select(0, 3);
        });
        editor.update(() {
          ($getSelection()! as RangeSelection).deleteCharacter(
            backwards: backwards,
          );
        }, discrete: true);
        expect(rootTypes(editor), ['heading', 'paragraph']);
        expect(
          editor.read(() => $getRoot().getLastChild()!.getTextContent()),
          'def',
        );
      });
    }
  });

  // Upstream: facebook/lexical#9116
  group("the root's last child after select all and delete", () {
    test('a container that may not be empty becomes an empty paragraph', () {
      final editor = richTextTestEditor();
      buildDocument(editor, (root) {
        root
          ..append($createHorizontalRuleNode())
          ..append(
            TestBoxNode()
              ..append($createParagraphNode()..append($createTextNode('item'))),
          );
      });
      selectAllAnd(editor, (s) => s.removeText());
      expect(rootTypes(editor), ['paragraph']);
      expect(editor.read(() => $getRoot().getTextContent()), '');

      editor.update(() {
        ($getSelection()! as RangeSelection).insertNodes([
          $createLineBreakNode(),
        ]);
      }, discrete: true);
      expect(describeBlocks(editor), [
        ['paragraph', 'linebreak'],
      ]);
    });

    test('a container that may be empty is kept', () {
      final editor = richTextTestEditor();
      buildDocument(editor, (root) {
        root
          ..append($createHorizontalRuleNode())
          ..append(
            TestBoxNode(
              mayBeEmpty: true,
            )..append($createParagraphNode()..append($createTextNode('inner'))),
          );
      });
      selectAllAnd(editor, (s) => s.removeText());
      expect(rootTypes(editor), ['test-box']);
    });

    test('a paragraph is kept', () {
      final editor = richTextTestEditor();
      buildDocument(editor, (root) {
        root
          ..append($createHorizontalRuleNode())
          ..append($createParagraphNode()..append($createTextNode('text')));
      });
      selectAllAnd(editor, (s) => s.removeText());
      expect(rootTypes(editor), ['paragraph']);
      expect(editor.read(() => $getRoot().getTextContent()), '');
    });
  });
}

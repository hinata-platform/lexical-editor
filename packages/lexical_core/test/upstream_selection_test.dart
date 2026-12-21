// Behaviour carried over from Lexical 0.49–0.54 fixes to selection editing,
// checked against the port as it stands. Each case cites its upstream PR.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

import 'support/selection_harness.dart';

void main() {
  // Upstream: facebook/lexical#9104
  test('typing into the middle of a segmented run makes it one plain run', () {
    final editor = selectionTestEditor();
    updateNow(editor, () {
      final segmented = $createTextNode('JohnSmith')
        ..setMode(TextMode.segmented);
      $getRoot()
        ..clear()
        ..append($createParagraphNode()..append(segmented));
      segmented.select(4, 4).insertText('X');

      expect(segmented.isAttached, isFalse);
      final texts = $getRoot().getAllTextNodes().cast<TextNode>();
      expect(texts, hasLength(1));
      expect(texts.single.isSegmented, isFalse);
      expect(texts.single.getTextContent(), 'JohnXSmith');
      final selection = currentRange();
      expect(selection.isCollapsed, isTrue);
      expect(selection.anchor.key, texts.single.key);
      expect(selection.anchor.offset, 5);
    });
  });

  // Upstream: facebook/lexical#9863
  group('text at the edge of an inline element that accepts it', () {
    void seed(LexicalEditor editor) => updateNow(editor, () {
      $getRoot()
        ..clear()
        ..append(
          $createParagraphNode()
            ..append(TestSpanNode()..append($createTextNode('ab'))),
        );
    });

    TextNode inner() => $getRoot().getFirstDescendant()! as TextNode;

    /// Each child of the paragraph as `text [bold, bold…]`.
    List<String> shape(LexicalEditor editor) => editor.read(() {
      final paragraph = $getRoot().getFirstChild()! as ElementNode;
      return [
        for (final child in paragraph.children)
          '${child.getTextContent()} ${_boldRuns(child)}',
      ];
    });

    test('typing after toggling a format at its end stays inside it', () {
      final editor = selectionTestEditor();
      seed(editor);
      updateNow(editor, () => inner().select(2, 2));
      editor.dispatchCommand(formatTextCommand, TextFormat.bold);
      editor.dispatchCommand(insertTextCommand, 'x');
      expect(shape(editor), ['abx [false, true]']);
      expect(firstBlockChildren(editor), ['test-span']);
    });

    test('retyping a range that ends at its edge stays inside it', () {
      final editor = selectionTestEditor();
      seed(editor);
      updateNow(editor, () => inner().select(1, 2));
      editor.dispatchCommand(insertTextCommand, 'x');
      expect(shape(editor), ['ax [false]']);
      expect(firstBlockChildren(editor), ['test-span']);
    });
  });

  // Upstream: facebook/lexical#9261
  group('patching the style of a selection that is not the active one', () {
    for (final active in ['none', 'collapsed', 'range']) {
      for (final backward in [false, true]) {
        for (final partial in [false, true]) {
          test('styles a detached range repeatedly (active: $active, '
              'backward: $backward, partial: $partial)', () {
            final editor = selectionTestEditor();
            updateNow(editor, () {
              final text = $createTextNode('abcdef');
              final paragraph = $createParagraphNode()..append(text);
              final other = $createTextNode('xyz');
              $getRoot()
                ..clear()
                ..append(paragraph)
                ..append($createParagraphNode()..append(other));
              final activeSelection = active == 'none'
                  ? null
                  : other.select(0, active == 'range' ? 2 : 0);
              $setSelection(activeSelection);
              final originalActive = activeSelection?.clone();

              final selection = RangeSelection(
                Point(text.key, 0, PointType.text),
                Point(text.key, 0, PointType.text),
              );
              final (start, end) = backward
                  ? (selection.focus, selection.anchor)
                  : (selection.anchor, selection.focus);
              start.set(text.key, partial ? 2 : 0, PointType.text);
              end.set(text.key, partial ? 4 : 6, PointType.text);
              final expected = partial ? 'cd' : 'abcdef';

              $patchStyleText(selection, {'color': const StyleValue('red')});
              final styled =
                  paragraph.getChildAtIndex(partial ? 1 : 0)! as TextNode;
              expect(selection.getTextContent(), expected);
              expect(selection.getNodes().map((n) => n.key), [styled.key]);
              $patchStyleText(selection, {
                'font-size': const StyleValue('20px'),
              });
              expect(getStyleObjectFromCss(styled.getStyle()), {
                'color': 'red',
                'font-size': '20px',
              });
              expect(selection.getTextContent(), expected);
              expect(paragraph.getTextContent(), 'abcdef');
              if (partial) {
                expect((paragraph.getFirstChild()! as TextNode).getStyle(), '');
                expect((paragraph.getLastChild()! as TextNode).getStyle(), '');
              }

              // The active selection and its text are untouched.
              expect(other.getParent()!.children.map((n) => n.key), [
                other.key,
              ]);
              expect(other.getStyle(), '');
              expect(identical($getSelection(), activeSelection), isTrue);
              if (activeSelection != null) {
                expect(activeSelection.isSameAs(originalActive), isTrue);
              }
            });
          });
        }
      }

      test('styles a detached caret without styling active text ($active)', () {
        final editor = selectionTestEditor();
        updateNow(editor, () {
          final text = $createTextNode('abcdef');
          final other = $createTextNode('xyz');
          $getRoot()
            ..clear()
            ..append($createParagraphNode()..append(text))
            ..append($createParagraphNode()..append(other));
          final activeSelection = active == 'none'
              ? null
              : other.select(0, active == 'range' ? 2 : 0);
          $setSelection(activeSelection);
          final selection = RangeSelection(
            Point(text.key, 2, PointType.text),
            Point(text.key, 2, PointType.text),
          );
          $patchStyleText(selection, {'color': const StyleValue('red')});
          expect(getStyleObjectFromCss(selection.style), {'color': 'red'});
          expect(text.getStyle(), '');
          expect(other.getStyle(), '');
        });
      });

      test('styles a detached node selection ($active)', () {
        final editor = selectionTestEditor();
        updateNow(editor, () {
          final text = $createTextNode('abcdef');
          final other = $createTextNode('xyz');
          $getRoot()
            ..clear()
            ..append($createParagraphNode()..append(text))
            ..append($createParagraphNode()..append(other));
          final activeSelection = active == 'none'
              ? null
              : other.select(0, active == 'range' ? 2 : 0);
          $setSelection(activeSelection);
          $patchStyleText(NodeSelection({text.key}), {
            'color': const StyleValue('red'),
          });
          expect(getStyleObjectFromCss(text.getStyle()), {'color': 'red'});
          expect(other.getStyle(), '');
        });
      });
    }
  });

  // Upstream: facebook/lexical#9261
  test('formatting a detached range with an element end keeps its text', () {
    final editor = selectionTestEditor();
    updateNow(editor, () {
      final first = $createTextNode('abc');
      final second = $createTextNode('def')..setFormat(2);
      final paragraph = $createParagraphNode()
        ..append(first)
        ..append(second);
      final other = $createTextNode('other');
      $getRoot()
        ..clear()
        ..append(paragraph)
        ..append($createParagraphNode()..append(other));
      final active = other.select(2, 2);
      final selection = RangeSelection(
        Point(first.key, 1, PointType.text),
        Point(paragraph.key, 2, PointType.element),
      );
      selection.formatText(TextFormat.bold);
      expect(selection.getTextContent(), 'bcdef');
      expect(identical($getSelection(), active), isTrue);
      expect(active.anchor.key, other.key);
      expect(active.anchor.offset, 2);
      expect(
        [
          for (final t in paragraph.children.cast<TextNode>())
            '${t.getTextContent()}:${t.getFormat()}',
        ],
        ['a:0', 'bc:1', 'def:3'],
      );
    });
  });

  // Upstream: facebook/lexical#9261
  test('pending format leaves out a last node selected at offset zero', () {
    final editor = selectionTestEditor();
    updateNow(editor, () {
      final first = $createTextNode('abcd')..setFormat(1);
      final second = $createTextNode('efgh')..setFormat(2);
      $getRoot()
        ..clear()
        ..append(
          $createParagraphNode()
            ..append(first)
            ..append(second),
        );
      final selection = RangeSelection(
        Point(first.key, 0, PointType.text),
        Point(second.key, 0, PointType.text),
        format: 1,
      );
      $setSelection(selection);
      selection.formatText(TextFormat.bold);
      expect(first.getFormat(), 0);
      expect(second.getFormat(), 2);
      expect(selection.format, 0);
    });
  });

  // Upstream: facebook/lexical#8872
  group('an inline parent that cannot be empty', () {
    LexicalEditor seed(int count) {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final span = TestSpanNode(mayBeEmpty: false);
        for (var i = 0; i < count; i++) {
          span.append($createTextNode('t$i')..setFormat(i == 1 ? 1 : 0));
        }
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..append($createTextNode('before '))
              ..append(span)
              ..append($createTextNode(' after')),
          );
      });
      return editor;
    }

    test('goes when every child is deleted through an element range', () {
      final editor = seed(2);
      updateNow(editor, () {
        final span = ($getRoot().getFirstChild()! as ElementNode)
            .getChildAtIndex(1)!;
        $setSelection(
          RangeSelection(
            Point(span.key, 0, PointType.element),
            Point(span.key, 2, PointType.element),
          ),
        );
        currentRange().removeText();
      });
      // The two runs either side are then adjacent and normalize into one.
      expect(firstBlockChildren(editor), ['before  after']);
    });

    test('stays when only some children are deleted', () {
      final editor = seed(3);
      updateNow(editor, () {
        final span = ($getRoot().getFirstChild()! as ElementNode)
            .getChildAtIndex(1)!;
        $setSelection(
          RangeSelection(
            Point(span.key, 0, PointType.element),
            Point(span.key, 2, PointType.element),
          ),
        );
        currentRange().removeText();
      });
      expect(firstBlockChildren(editor), ['before ', 'test-span', ' after']);
      expect(
        editor.read(
          () => ($getRoot().getFirstChild()! as ElementNode)
              .getChildAtIndex(1)!
              .getTextContent(),
        ),
        't2',
      );
    });
  });

  // Upstream: facebook/lexical#8887
  test('ArrowUp before a leading block decorator stays in the document', () {
    final editor = selectionTestEditor();
    updateNow(editor, () {
      $getRoot()
        ..clear()
        ..append(TestRuleNode())
        ..append($createParagraphNode()..append($createTextNode('x')));
      $setSelection(
        RangeSelection(
          Point(NodeKey.root, 0, PointType.element),
          Point(NodeKey.root, 0, PointType.element),
        ),
      );
    });
    late bool moved;
    updateNow(editor, () {
      moved = currentRange().moveCaret(
        backwards: true,
        unit: SelectionUnit.line,
      );
    });
    expect(moved, isFalse);
    editor.read(() {
      expect(currentRange().anchor.key, NodeKey.root);
      expect(currentRange().anchor.offset, 0);
    });
  });

  // Upstream: facebook/lexical#9059 (ParagraphNode.collapseAtStart)
  group('backspace at the start of the first paragraph', () {
    LexicalEditor seed(List<LexicalNode> Function() first) {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final paragraph = $createParagraphNode()..appendAll(first());
        $getRoot()
          ..clear()
          ..append(paragraph)
          ..append($createParagraphNode()..append($createTextNode('world')));
        paragraph.selectStart();
      });
      editor.dispatchCommand(deleteCharacterCommand, true);
      return editor;
    }

    List<String> blocks(LexicalEditor editor) => editor.read(
      () => $getRoot().children.map((n) => n.getTextContent()).toList(),
    );

    test('keeps a paragraph whose content follows a blank run', () {
      final editor = seed(
        () => [$createTextNode('  '), $createTextNode('hello')..setFormat(1)],
      );
      expect(blocks(editor), ['  hello', 'world']);
    });

    test('keeps a paragraph whose other child is a line break', () {
      final editor = seed(() => [$createTextNode(' '), $createLineBreakNode()]);
      expect(editor.read(() => $getRoot().childrenSize), 2);
    });

    test('control: an empty first paragraph still goes', () {
      final editor = seed(() => []);
      expect(blocks(editor), ['world']);
    });
  });

  // Upstream: facebook/lexical#8870
  group('typing at the edge of a token', () {
    test('at its start joins the run before it', () {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final token = $createTextNode('locked')..setMode(TextMode.token);
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..append($createTextNode('before'))
              ..append(token),
          );
        token.select(0, 0);
      });
      editor.dispatchCommand(insertTextCommand, 'X');
      expect(firstBlockChildren(editor), ['beforeX', 'locked']);
    });

    test('at its end joins the run after it', () {
      final editor = selectionTestEditor();
      updateNow(editor, () {
        final token = $createTextNode('locked')..setMode(TextMode.token);
        $getRoot()
          ..clear()
          ..append(
            $createParagraphNode()
              ..append(token)
              ..append($createTextNode('after')),
          );
        token.select(6, 6);
      });
      editor.dispatchCommand(insertTextCommand, 'X');
      expect(firstBlockChildren(editor), ['locked', 'Xafter']);
    });
  });
}

List<bool> _boldRuns(LexicalNode node) => node is ElementNode
    ? [
        for (final run in node.children)
          run is TextNode && run.hasFormat(TextFormat.bold),
      ]
    : const [];

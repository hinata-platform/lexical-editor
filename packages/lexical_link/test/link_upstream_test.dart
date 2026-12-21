// Tests read node state and element style through the core's internal
// fields, which have no public read-only accessor.
// ignore_for_file: invalid_use_of_internal_member
// Behaviour upstream Lexical fixed between 0.49 and 0.54, translated from its
// own tests to this port's API.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(nodes: linkNodes);

ParagraphNode _paragraph() => $getRoot().getFirstChild()! as ParagraphNode;

LinkNode _link() => _paragraph().children.whereType<LinkNode>().single;

void _selectWhole(TextNode text) => $setSelection(
  RangeSelection(
    Point(text.key, 0, PointType.text),
    Point(text.key, text.getTextContentSize(), PointType.text),
  ),
);

void main() {
  // Upstream: facebook/lexical#9080
  group('link getters read the latest version', () {
    test('url after setUrl in a later update', () {
      final editor = _editor();
      late LinkNode link;
      editor.update(() {
        link = $createLinkNode('https://lexical.dev/')
          ..append($createTextNode('Hello'));
        $getRoot().append($createParagraphNode()..append(link));
      }, discrete: true);
      editor.update(() {
        // setUrl clones the node in this update; `link` still points at the
        // previous version, so a getter that skips getLatest reads stale data.
        link.setUrl('mailto:someone@example.com');
        expect(link.url, 'mailto:someone@example.com');
        expect(link.isSafe, isTrue);
      }, discrete: true);
    });

    test('isUnlinked after setUnlinked in a later update', () {
      final editor = _editor();
      late AutoLinkNode autoLink;
      editor.update(() {
        autoLink = $createAutoLinkNode('https://lexical.dev/')
          ..append($createTextNode('Hello'));
        $getRoot().append($createParagraphNode()..append(autoLink));
      }, discrete: true);
      editor.update(() {
        autoLink.setUnlinked(value: true);
        expect(autoLink.isUnlinked, isTrue);
      }, discrete: true);
    });
  });

  // Upstream: facebook/lexical#8993 (there for a NodeSelection, which this
  // port's $toggleLink does not take; the same three cases for a range).
  group(r'$toggleLink applies the title', () {
    LexicalEditor seeded() {
      final editor = _editor();
      editor.update(() {
        $getRoot().append(
          $createParagraphNode()..append($createTextNode('hello')),
        );
      }, discrete: true);
      return editor;
    }

    void selectAll(LexicalEditor editor) => editor.update(
      () => _selectWhole($getRoot().getAllTextNodes().single as TextNode),
      discrete: true,
    );

    test('when creating a link', () {
      final editor = seeded();
      selectAll(editor);
      editor.update(
        () => $toggleLink(
          'https://lexical.dev/',
          rel: 'noopener',
          target: '_blank',
          title: 'Lexical',
        ),
        discrete: true,
      );
      editor.read(() {
        final link = _link();
        expect(link.url, 'https://lexical.dev/');
        expect(link.rel, 'noopener');
        expect(link.target, '_blank');
        expect(link.title, 'Lexical');
      });
    });

    test('when updating an existing link', () {
      final editor = seeded();
      selectAll(editor);
      editor.update(
        () => $toggleLink('https://lexical.dev/', title: 'First'),
        discrete: true,
      );
      selectAll(editor);
      editor.update(
        () => $toggleLink('https://lexical.dev/docs', title: 'Second'),
        discrete: true,
      );
      editor.read(() {
        expect(_link().url, 'https://lexical.dev/docs');
        expect(_link().title, 'Second');
      });
    });

    test('and leaves an existing title alone when none is supplied', () {
      final editor = seeded();
      selectAll(editor);
      editor.update(
        () => $toggleLink('https://lexical.dev/', title: 'Kept'),
        discrete: true,
      );
      selectAll(editor);
      editor.update(
        () => $toggleLink('https://lexical.dev/docs'),
        discrete: true,
      );
      editor.read(() {
        expect(_link().url, 'https://lexical.dev/docs');
        expect(_link().title, 'Kept');
      });
    });
  });

  // Upstream: facebook/lexical#8996. Upstream builds the second half of a
  // split autolink in AutoLinkNode.insertNewAfter; this port splits inline
  // elements in the core, by clone() + afterCloneFrom().
  group('an autolink split by Enter keeps the node in both halves', () {
    test('its attributes, element fields and NodeState', () {
      final editor = _editor();
      editor.update(() {
        final autoLink =
            $createAutoLinkNode(
                'https://example.com',
                rel: 'noopener',
                target: '_blank',
                title: 'Example',
                isUnlinked: true,
              )
              ..setTextStyle('font-size: 20px')
              ..setTextFormat(1)
              ..append($createTextNode('https://example.com'));
        autoLink.style = 'color: red';
        autoLink.nodeState['autoLinkTestState'] = 'carried';
        $getRoot().append($createParagraphNode()..append(autoLink));
        final text = autoLink.getFirstChild()! as TextNode;
        $setSelection(RangeSelection.collapsedText(text.key, 8));
      }, discrete: true);
      editor.update(() {
        ($getSelection()! as RangeSelection).insertParagraph();
      }, discrete: true);
      editor.read(() {
        final halves = [
          for (final block in $getRoot().children.cast<ElementNode>())
            block.children.single as AutoLinkNode,
        ];
        expect(halves, hasLength(2));
        for (final half in halves) {
          expect(half.url, 'https://example.com');
          expect(half.rel, 'noopener');
          expect(half.target, '_blank');
          expect(half.title, 'Example');
          expect(half.isUnlinked, isTrue);
          expect(half.style, 'color: red');
          expect(half.getTextStyle(), 'font-size: 20px');
          expect(half.getTextFormat(), 1);
          expect(half.nodeState['autoLinkTestState'], 'carried');
        }
        expect(halves.map((h) => h.getTextContent()), [
          'https://',
          'example.com',
        ]);
      });
    });
  });

  // Upstream: facebook/lexical#9412
  group(r'$toggleLink(null) with a selection touching a link boundary', () {
    // A paragraph described as text (a String) and links (a List of their
    // text nodes' contents).
    void build(List<Object> layout) {
      final paragraph = $createParagraphNode();
      for (final (i, part) in layout.indexed) {
        if (part is String) {
          paragraph.append($createTextNode(part));
        } else {
          final link = $createLinkNode('https://example.com/$i');
          for (final (j, text) in (part as List<String>).indexed) {
            // Alternate formats so adjacent text nodes are not merged.
            link.append(
              $createTextNode(text)
                ..setFormat(j.isOdd ? TextFormat.bold.bit : 0),
            );
          }
          paragraph.append(link);
        }
      }
      $getRoot()
        ..clear()
        ..append(paragraph);
    }

    TextNode textNode(String text) =>
        $getRoot().getAllTextNodes().firstWhere(
              (node) => node.getTextContent() == text,
            )
            as TextNode;

    List<Object> describe() => [
      for (final child in _paragraph().children)
        if (child is LinkNode)
          [for (final c in child.children) c.getTextContent()]
        else
          child.getTextContent(),
    ];

    for (final (name, layout, anchor, focus, expected, selected)
        in <
          (
            String,
            List<Object>,
            (String, int),
            (String, int),
            List<Object>,
            String,
          )
        >[
          (
            'forward selection ending at offset 0 of the link text',
            [
              'ab',
              ['cd'],
              'ef',
            ],
            ('ab', 1),
            ('cd', 0),
            [
              'ab',
              ['cd'],
              'ef',
            ],
            'b',
          ),
          (
            'backward selection ending at offset 0 of the link text',
            [
              'ab',
              ['cd'],
              'ef',
            ],
            ('cd', 0),
            ('ab', 1),
            [
              'ab',
              ['cd'],
              'ef',
            ],
            'b',
          ),
          (
            'forward selection starting at the end of the link text',
            [
              'ab',
              ['cd'],
              'ef',
            ],
            ('cd', 2),
            ('ef', 1),
            [
              'ab',
              ['cd'],
              'ef',
            ],
            'e',
          ),
          (
            'backward selection starting at the end of the link text',
            [
              'ab',
              ['cd'],
              'ef',
            ],
            ('ef', 1),
            ('cd', 2),
            [
              'ab',
              ['cd'],
              'ef',
            ],
            'e',
          ),
          (
            'selection ending at offset 0 of a multi-child link',
            [
              'ab',
              ['cd', 'ef'],
            ],
            ('ab', 1),
            ('cd', 0),
            [
              'ab',
              ['cd', 'ef'],
            ],
            'b',
          ),
          (
            'selection starting at the end of a multi-child link',
            [
              ['ab', 'cd'],
              'ef',
            ],
            ('cd', 2),
            ('ef', 1),
            [
              ['ab', 'cd'],
              'ef',
            ],
            'e',
          ),
        ]) {
      test(name, () {
        final editor = _editor();
        editor.update(() => build(layout), discrete: true);
        editor.update(() {
          $setSelection(
            RangeSelection(
              Point(textNode(anchor.$1).key, anchor.$2, PointType.text),
              Point(textNode(focus.$1).key, focus.$2, PointType.text),
            ),
          );
          $toggleLink(null);
        }, discrete: true);
        editor.read(() {
          expect(describe(), expected);
          expect(
            ($getSelection()! as RangeSelection).getTextContent(),
            selected,
          );
        });
      });
    }
  });

  // Upstream: facebook/lexical#9822. An autolink's URL follows its text: a
  // client with automatic linking (Lexical's AutoLinkExtension) sets it again
  // from the text on its next transform, so a URL the user chose would be
  // lost the next time the document is opened there.
  group(r'$toggleLink inside an autolink', () {
    LexicalEditor seeded() {
      final editor = _editor();
      editor.update(() {
        $getRoot().append(
          $createParagraphNode()..appendAll([
            $createTextNode('see '),
            $createAutoLinkNode(
              'https://al.test/t30z',
              target: '_blank',
              title: 'Match',
            )..append($createTextNode('t30z')),
            $createTextNode(' now'),
          ]),
        );
      }, discrete: true);
      return editor;
    }

    void selectAutoLinkText(LexicalEditor editor) => editor.update(
      () => _selectWhole(
        _paragraph().children.whereType<LinkNode>().single.getFirstChild()!
            as TextNode,
      ),
      discrete: true,
    );

    test('makes it a link with the URL set', () {
      final editor = seeded();
      selectAutoLinkText(editor);
      editor.update(() => $toggleLink('https://u1.test'), discrete: true);
      editor.read(() {
        final link = _link();
        expect(link, isNot(isA<AutoLinkNode>()));
        expect(link.type, 'link');
        expect(link.url, 'https://u1.test');
        expect(link.getTextContent(), 't30z');
        expect(link.children.every((n) => n is TextNode), isTrue);
      });
    });

    test('keeps its target and title unless it sets them', () {
      final editor = seeded();
      selectAutoLinkText(editor);
      editor.update(() => $toggleLink('https://u1.test'), discrete: true);
      editor.read(() {
        final link = _link();
        expect(
          [link.url, link.target, link.title],
          ['https://u1.test', '_blank', 'Match'],
        );
      });
      selectAutoLinkText(editor);
      editor.update(
        () => $toggleLink('https://u2.test', title: 'Mine'),
        discrete: true,
      );
      editor.read(() {
        final link = _link();
        expect([link.url, link.title], ['https://u2.test', 'Mine']);
      });
    });

    test('with part of its text selected, makes all of it the link', () {
      final editor = seeded();
      editor.update(() {
        final text =
            _paragraph().children.whereType<LinkNode>().single.getFirstChild()!
                as TextNode;
        $setSelection(
          RangeSelection(
            Point(text.key, 1, PointType.text),
            Point(text.key, 3, PointType.text),
          ),
        );
        $toggleLink('https://u1.test');
      }, discrete: true);
      editor.read(() {
        expect(
          [
            for (final n in _paragraph().children)
              n is LinkNode
                  ? '${n.type}<${n.url}>(${n.getTextContent()})'
                  : n.getTextContent(),
          ],
          ['see ', 'link<https://u1.test>(t30z)', ' now'],
        );
      });
    });

    test('keeps the selection on its text', () {
      final editor = seeded();
      selectAutoLinkText(editor);
      editor.update(() => $toggleLink('https://u1.test'), discrete: true);
      editor.read(() {
        expect(($getSelection()! as RangeSelection).getTextContent(), 't30z');
      });
    });

    test(r'$toggleLink(null) still removes it', () {
      final editor = seeded();
      selectAutoLinkText(editor);
      editor.update(() => $toggleLink(null), discrete: true);
      editor.read(() {
        expect(_paragraph().children.whereType<LinkNode>(), isEmpty);
        expect(_paragraph().getTextContent(), 'see t30z now');
      });
    });
  });
}

// Behaviour carried over from Lexical 0.49–0.54. Each group names the
// upstream pull request it translates; the test bodies follow upstream's own
// test cases, adapted to this port's API.
import 'package:lexical_core/lexical_core.dart';
import 'package:test/test.dart';

/// A paragraph holding three text runs, "Foo", "Bar" and "Baz".
({ParagraphNode block, List<TextNode> texts}) _fooBarBaz() {
  final block = $createParagraphNode();
  final texts = [
    for (final text in ['Foo', 'Bar', 'Baz']) $createTextNode(text),
  ];
  // Unmergeable, so nothing normalizes the three runs into one.
  for (final text in texts) {
    text.setDetail(TextDetail.unmergeable.bit);
  }
  $getRoot().append(block..appendAll(texts));
  return (block: block, texts: texts);
}

List<NodeKey> _childKeys(ElementNode element) => [
  for (final child in element.children) child.key,
];

/// A text node reference captured in the seeding update. From the next
/// update on it is the previous version of the node — the reference a
/// listener or a plugin holds across updates.
TextNode _seedStaleTextNode(LexicalEditor editor) {
  late TextNode text;
  editor.update(() {
    text = $createTextNode('a');
    $getRoot()
      ..clear()
      ..append($createParagraphNode()..append(text));
  }, discrete: true);
  return text;
}

class _CustomParagraphNode extends ParagraphNode {
  @override
  String get type => 'custom-paragraph';

  @override
  _CustomParagraphNode clone() => _CustomParagraphNode();
}

/// One commit as an update listener saw it.
typedef _Commit = ({
  List<String> tags,
  String prev,
  String next,
  List<String> dirtyText,
});

String _textOf(EditorState state) =>
    state.read(() => $getRoot().getTextContent());

TextNode _textIn(LexicalNode? paragraph) =>
    (paragraph! as ElementNode).getFirstChild()! as TextNode;

/// An editor holding the paragraphs "one" and "two", recording every commit.
({LexicalEditor editor, List<_Commit> commits}) _setUpCommits([
  void Function(LexicalEditor editor)? configure,
]) {
  final editor = LexicalEditor();
  configure?.call(editor);
  editor.update(() {
    $getRoot().appendAll([
      $createParagraphNode()..append($createTextNode('one')),
      $createParagraphNode()..append($createTextNode('two')),
    ]);
  }, discrete: true);
  final commits = <_Commit>[];
  editor.registerUpdateListener((update) {
    commits.add((
      dirtyText: update.editorState.read(
        () => [
          for (final key in update.dirtyLeaves)
            switch (update.editorState.nodeMap[key]) {
              final TextNode node => node.getTextContent(),
              _ => '$key',
            },
        ],
      ),
      next: _textOf(update.editorState),
      prev: _textOf(update.previousEditorState),
      tags: update.tags.toList()..sort(),
    ));
  });
  return (editor: editor, commits: commits);
}

/// The next update commits alone: its own change, with its own tag.
void _expectNextUpdateAlone(
  LexicalEditor editor,
  List<_Commit> commits,
  String before,
) {
  commits.clear();
  editor.update(
    () => _textIn($getRoot().getLastChild()).setTextContent('two!'),
    discrete: true,
    tags: {'next'},
  );
  // Records compare their list fields by identity; compare the contents.
  expect(
    [
      for (final c in commits) [c.dirtyText, c.next, c.prev, c.tags],
    ],
    [
      [
        ['two!'],
        before.replaceFirst(RegExp(r'two$'), 'two!'),
        before,
        ['next'],
      ],
    ],
  );
}

Matcher get _appBug =>
    throwsA(isA<StateError>().having((e) => e.message, 'message', 'app bug'));

/// A text node that counts how often its text is read, so a test can tell
/// whether a commit walked the whole document's text.
class _CountingTextNode extends TextNode {
  _CountingTextNode([super.text]);

  static int reads = 0;

  @override
  String get type => 'counting-text';

  @override
  _CountingTextNode clone() => _CountingTextNode(textInternal);

  @override
  String getTextContent() {
    reads++;
    return super.getTextContent();
  }
}

/// A plain block element for structural tests.
class _TestElementNode extends ElementNode {
  @override
  String get type => 'test-element';

  @override
  _TestElementNode clone() => _TestElementNode();
}

/// A text node whose export and text read the active editor, as a node
/// that looks up editor configuration does.
class _EditorReadingTextNode extends TextNode {
  _EditorReadingTextNode([super.text]);

  @override
  String get type => 'editor-reading-text';

  @override
  _EditorReadingTextNode clone() => _EditorReadingTextNode(textInternal);

  @override
  String getTextContent() =>
      '${$getActiveEditor().config.namespace}:${super.getTextContent()}';

  @override
  Map<String, Object?> exportJson() => {
    ...super.exportJson(),
    'text': $getActiveEditor().config.namespace,
  };
}

/// An element whose text is not its children's, as a node that renders a
/// placeholder does.
class _CustomTextElementNode extends ElementNode {
  @override
  String get type => 'custom-text-element';

  @override
  _CustomTextElementNode clone() => _CustomTextElementNode();

  @override
  String getTextContent() => '[custom]';
}

void main() {
  group('ElementNode.splice', () {
    // Upstream: facebook/lexical#8916
    test('re-inserting the node after the range does not create a cycle', () {
      final editor = LexicalEditor();
      editor.update(() {
        final (:block, :texts) = _fooBarBaz();
        final [first, second, third] = texts;

        // A no-op splice: the node already sits at this position.
        block.splice(1, 0, [second]);

        expect(second.getNextSibling()!.key, third.key);
        expect(block.childrenSize, 3);
        expect(_childKeys(block), [first.key, second.key, third.key]);
        expect(block.getLastChild()!.key, third.key);
        expect(block.getTextContent(), 'FooBarBaz');
      }, discrete: true);
    });

    // Upstream: facebook/lexical#8916
    test('replacing a node with a later sibling does not create a cycle', () {
      final editor = LexicalEditor();
      editor.update(() {
        final (:block, :texts) = _fooBarBaz();
        final [first, _, third] = texts;

        // Delete "Bar" and move "Baz" into its place.
        block.splice(1, 1, [third]);

        expect(third.getNextSibling(), isNull);
        expect(block.childrenSize, 2);
        expect(_childKeys(block), [first.key, third.key]);
        expect(block.getLastChild()!.key, third.key);
        expect(block.getTextContent(), 'FooBaz');
      }, discrete: true);
    });
  });

  group('LexicalNode.replace', () {
    // Upstream: facebook/lexical#8917
    test('with a later sibling in the same parent', () {
      final editor = LexicalEditor();
      editor.update(() {
        final paragraph = $createParagraphNode();
        final text = $createTextNode('foo')
          ..setDetail(TextDetail.unmergeable.bit);
        $getRoot().append(paragraph..append(text));
        final bar = $createTextNode('bar');
        paragraph.append(bar);

        // Replacing a node with one of its own siblings must not leave the
        // parent's size counting the sibling twice.
        text.replace(bar);

        expect(paragraph.childrenSize, 1);
        expect(paragraph.children.toList(), hasLength(1));
        expect(paragraph.getFirstChild()!.getTextContent(), 'bar');
        expect(assertTreeIntegrity($getRoot()), isTrue);
      }, discrete: true);
    });

    // Upstream: facebook/lexical#8917 — the mirror case: the replacement is
    // the node's previous sibling.
    test('with an earlier sibling in the same parent', () {
      final editor = LexicalEditor();
      editor.update(() {
        final paragraph = $createParagraphNode();
        final bar = $createTextNode('bar')
          ..setDetail(TextDetail.unmergeable.bit);
        final text = $createTextNode('foo');
        $getRoot().append(paragraph..appendAll([bar, text]));

        text.replace(bar);

        expect(paragraph.childrenSize, 1);
        expect(paragraph.children.toList(), hasLength(1));
        expect(paragraph.getFirstChild()!.getTextContent(), 'bar');
        expect(assertTreeIntegrity($getRoot()), isTrue);
      }, discrete: true);
    });
  });

  // Upstream: facebook/lexical#9162
  group('TextNode stale state readers', () {
    test('setTextContent can restore the original text through a stale '
        'reference', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() {
        text
          ..setTextContent('b')
          ..setTextContent('a');
      }, discrete: true);
      expect(editor.read(text.getTextContent), 'a');
    });

    test('setMode can restore the original mode through a stale reference', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() {
        text
          ..setMode(TextMode.token)
          ..setMode(TextMode.normal);
      }, discrete: true);
      expect(editor.read(text.getMode), TextMode.normal);
    });

    test('isSimpleText reflects the latest mode', () {
      final editor = LexicalEditor();
      final text = _seedStaleTextNode(editor);
      editor.update(() => text.setMode(TextMode.token), discrete: true);
      editor.read(() {
        expect(text.isToken, isTrue);
        expect(text.isSimpleText, isFalse);
      });
    });
  });

  // Upstream: facebook/lexical#9061, facebook/lexical#9090
  group('importing JSON applies node replacements', () {
    LexicalEditor replacingEditor() => LexicalEditor(
      nodes: [
        NodeSpec<_CustomParagraphNode>(
          type: 'custom-paragraph',
          create: _CustomParagraphNode.new,
        ),
      ],
      replacements: [
        NodeReplacement(
          replacedType: 'paragraph',
          replaceWith: (_) => _CustomParagraphNode(),
        ),
      ],
    );

    // A document whose paragraph uses the default type, as an older
    // persisted document (or one produced without the replacement) would.
    const json = {
      'root': {
        'children': [
          {
            'children': <Object?>[],
            'direction': null,
            'format': '',
            'indent': 2,
            'type': 'paragraph',
            'version': 1,
          },
        ],
        'direction': null,
        'format': '',
        'indent': 0,
        'type': 'root',
        'version': 1,
      },
    };

    test('the replaced base type is built as its replacement', () {
      final editor = replacingEditor();
      editor.setEditorState(editor.parseEditorState(json));
      editor.read(() {
        final paragraph = $getRoot().getFirstChild();
        expect(paragraph, isA<_CustomParagraphNode>());
        expect(paragraph!.type, 'custom-paragraph');
        // The replacement still receives the serialized fields.
        expect((paragraph as ElementNode).getIndent(), 2);
      });
    });

    test('the node the replacement discarded is not left in the state', () {
      final editor = replacingEditor();
      final state = editor.parseEditorState(json);
      // The root and the one paragraph; nothing orphaned besides.
      expect(state.nodeMap, hasLength(2));
      editor.setEditorState(state);
      editor.read(() => expect(assertTreeIntegrity($getRoot()), isTrue));
    });
  });

  // Upstream: facebook/lexical#8863
  group('a command dispatched from a read-only context', () {
    const mutate = LexicalCommand<void>('READONLY_MUTATE_COMMAND');

    LexicalEditor mutatingEditor() {
      final editor = LexicalEditor();
      editor.registerCommand<void>(mutate, (_) {
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append($createTextNode('mutated')));
        return true;
      }, CommandPriority.editor);
      return editor;
    }

    test('applies when dispatched inside editor.read()', () {
      final editor = mutatingEditor();
      editor.read(() => editor.dispatchCommand(mutate, null));
      expect(editor.read(() => $getRoot().getTextContent()), 'mutated');
    });

    test('applies when dispatched inside editorState.read()', () {
      final editor = mutatingEditor();
      editor.editorState.read(() => editor.dispatchCommand(mutate, null));
      expect(editor.read(() => $getRoot().getTextContent()), 'mutated');
    });

    test('a top-level dispatch applies too', () {
      final editor = mutatingEditor();
      expect(editor.dispatchCommand(mutate, null), isTrue);
      expect(editor.read(() => $getRoot().getTextContent()), 'mutated');
    });
  });

  // Upstream: facebook/lexical#9183
  group('setEditorState with an empty editor state', () {
    // Content persisted while the editor was empty.
    const emptyDocument = {
      'root': {
        'children': <Object?>[],
        'direction': null,
        'format': '',
        'indent': 0,
        'type': 'root',
        'version': 1,
      },
    };

    test('does not throw and leaves the editor usable', () {
      final editor = LexicalEditor();
      registerRichText(editor);
      editor
        ..update(() {
          $getRoot().append(
            $createParagraphNode()..append($createTextNode('before')),
          );
        }, discrete: true)
        ..setEditorState(editor.parseEditorState(emptyDocument))
        ..update(() {
          $getRoot().selectEnd().insertText('typed');
        }, discrete: true);
      editor.read(() {
        expect($getRoot().childrenSize, 1);
        expect($getRoot().getFirstChild(), isA<ParagraphNode>());
        expect($getRoot().getTextContent(), 'typed');
      });
    });

    test('a non-empty editor state is left untouched', () {
      final editor = LexicalEditor();
      registerRichText(editor);
      editor.setEditorState(
        editor.parseEditorState({
          'root': {
            'children': [
              {
                'children': [
                  {
                    'detail': 0,
                    'format': 0,
                    'mode': 'normal',
                    'style': '',
                    'text': 'hello',
                    'type': 'text',
                    'version': 1,
                  },
                ],
                'direction': null,
                'format': '',
                'indent': 0,
                'type': 'paragraph',
                'version': 1,
              },
            ],
            'direction': null,
            'format': '',
            'indent': 0,
            'type': 'root',
            'version': 1,
          },
        }),
      );
      editor.read(() {
        expect($getRoot().childrenSize, 1);
        expect($getRoot().getTextContent(), 'hello');
      });
    });
  });

  // Upstream: facebook/lexical#9509. This port has no onError hook: an
  // update's error always propagates, which is upstream's "onError rethrows"
  // mode.
  group('an update that throws is discarded', () {
    for (final discrete in [true, false]) {
      test(
        'a callback that changes text, then throws (discrete: $discrete)',
        () async {
          final (:editor, :commits) = _setUpCommits();
          expect(
            () => editor.update(
              () {
                _textIn($getRoot().getFirstChild()).setTextContent('CHANGED');
                throw StateError('app bug');
              },
              discrete: discrete,
              tags: {'failed'},
            ),
            _appBug,
          );
          await Future<void>.delayed(Duration.zero);
          expect(_textOf(editor.editorState), 'one\n\ntwo');
          expect(commits, isEmpty);
          _expectNextUpdateAlone(editor, commits, 'one\n\ntwo');
        },
      );
    }

    test('a callback that throws before any change, then an update that '
        'changes nothing', () {
      final (:editor, :commits) = _setUpCommits();
      expect(
        () => editor.update(
          () => throw StateError('app bug'),
          discrete: true,
          tags: {'failed'},
        ),
        _appBug,
      );
      editor.update(() {}, discrete: true, tags: {'collaboration'});
      _expectNextUpdateAlone(editor, commits, 'one\n\ntwo');
      expect(editor.pendingEditorState, isNull);
    });

    test('a transform that throws', () {
      final (:editor, :commits) = _setUpCommits(
        (e) => e.registerNodeTransform('text', (node) {
          if (node.getTextContent() == 'boom') throw StateError('app bug');
        }),
      );
      expect(
        () => editor.update(
          () => _textIn($getRoot().getFirstChild()).setTextContent('boom'),
          discrete: true,
        ),
        _appBug,
      );
      expect(_textOf(editor.editorState), 'one\n\ntwo');
      _expectNextUpdateAlone(editor, commits, 'one\n\ntwo');
    });

    test('a joined update that throws discards the update it is part of', () {
      final (:editor, :commits) = _setUpCommits();
      expect(
        () => editor.update(() {
          _textIn($getRoot().getFirstChild()).setTextContent('ONE');
          editor.runUpdate(() {
            _textIn($getRoot().getLastChild()).setTextContent('TWO');
            throw StateError('app bug');
          });
        }, discrete: true),
        _appBug,
      );
      expect(_textOf(editor.editorState), 'one\n\ntwo');
      _expectNextUpdateAlone(editor, commits, 'one\n\ntwo');
    });

    test('an update batched after another one discards both', () async {
      final (:editor, :commits) = _setUpCommits();
      editor.update(
        () => _textIn($getRoot().getFirstChild()).setTextContent('ONE'),
      );
      expect(
        () => editor.update(() {
          _textIn($getRoot().getLastChild()).setTextContent('TWO');
          throw StateError('app bug');
        }),
        _appBug,
      );
      // The commit the first update scheduled finds nothing to commit.
      await Future<void>.delayed(Duration.zero);
      expect(_textOf(editor.editorState), 'one\n\ntwo');
      expect(commits, isEmpty);
      _expectNextUpdateAlone(editor, commits, 'one\n\ntwo');
    });

    test('an update listener that throws does not undo the commit', () {
      final (:editor, commits: _) = _setUpCommits();
      final remove = editor.registerUpdateListener(
        (_) => throw StateError('listener bug'),
      );
      expect(
        () => editor.update(
          () => _textIn($getRoot().getFirstChild()).setTextContent('ONE'),
          discrete: true,
        ),
        throwsA(isA<StateError>()),
      );
      remove();
      expect(editor.pendingEditorState, isNull);
      expect(_textOf(editor.editorState), 'ONE\n\ntwo');
    });
  });

  // Upstream: facebook/lexical#9548
  group('text content listeners', () {
    LexicalEditor headless(int paragraphs) {
      final editor = LexicalEditor(
        nodes: [
          NodeSpec<_CountingTextNode>(
            type: 'counting-text',
            create: _CountingTextNode.new,
          ),
        ],
      );
      editor.update(() {
        for (var i = 0; i < paragraphs; i++) {
          $getRoot().append(
            $createParagraphNode()..append($createTextNode('para $i')),
          );
        }
        // Never edited: any read of it is a walk of the document's text.
        $getRoot().append(
          $createParagraphNode()..append(_CountingTextNode('sentinel')),
        );
      }, discrete: true);
      return editor;
    }

    void edit(LexicalEditor editor, int index) {
      editor.update(() {
        final text = _textIn($getRoot().getChildAtIndex(index));
        text.setTextContent('x${text.getTextContent()}');
      }, discrete: true);
    }

    test('a commit computes no document text while nothing listens', () {
      final editor = headless(100);
      _CountingTextNode.reads = 0;
      for (var i = 0; i < 20; i++) {
        edit(editor, i);
      }
      expect(_CountingTextNode.reads, 0);
    });

    test('a listener still gets each change of the text, and only those', () {
      final editor = headless(3);
      final calls = <String>[];
      final unregister = editor.registerTextContentListener(calls.add);
      edit(editor, 1);
      expect(calls, ['para 0\n\nxpara 1\n\npara 2\n\nsentinel']);
      // A change that leaves the text as it was.
      editor.update(
        () => _textIn($getRoot().getFirstChild()).toggleFormat(TextFormat.bold),
        discrete: true,
      );
      expect(calls, hasLength(1));
      unregister();
      _CountingTextNode.reads = 0;
      edit(editor, 2);
      expect(calls, hasLength(1));
      expect(_CountingTextNode.reads, 0);
    });

    test('a listener registered on a document is not told about a change '
        'that leaves its text as it was', () {
      final editor = headless(3);
      final calls = <String>[];
      editor.registerTextContentListener(calls.add);
      editor.update(
        () => _textIn($getRoot().getFirstChild()).toggleFormat(TextFormat.bold),
        discrete: true,
      );
      expect(calls, isEmpty);
    });
  });

  // Upstream: facebook/lexical#9468. This port keeps a node's state in one
  // map, decoded or set alike, so there is no second copy to leave behind;
  // these pin that down through the block-style state.
  group('node state imported from JSON', () {
    const stored = {
      'root': {
        'children': [
          {
            'children': <Object?>[],
            'direction': null,
            'format': '',
            'indent': 0,
            'type': 'paragraph',
            'version': 1,
            'textFormat': 0,
            'textStyle': '',
            r'$': {'style': 'color: red', 'other': true},
          },
        ],
        'direction': null,
        'format': '',
        'indent': 0,
        'type': 'root',
        'version': 1,
      },
    };

    Object? exportedState(LexicalEditor editor) =>
        (((editor.toJson()['root']! as Map)['children']! as List).first
            as Map)[r'$'];

    test('a value that is set is the only copy of the key', () {
      final editor = LexicalEditor();
      editor
        ..setEditorState(editor.parseEditorState(stored))
        ..update(() {
          final node = $getRoot().getFirstChild()!;
          $setBlockStyle(node, 'color: blue');
          expect($getBlockStyle(node), 'color: blue');
        }, discrete: true);
      expect(exportedState(editor), {'style': 'color: blue', 'other': true});
    });

    test('reading it does not change the JSON', () {
      final editor = LexicalEditor();
      editor
        ..setEditorState(editor.parseEditorState(stored))
        ..update(() {
          expect($getBlockStyle($getRoot().getFirstChild()!), 'color: red');
        }, discrete: true);
      expect(exportedState(editor), {'style': 'color: red', 'other': true});
    });
  });

  // Upstream: facebook/lexical#9264
  group('garbage collection', () {
    LexicalEditor gcEditor() => LexicalEditor(
      nodes: [
        NodeSpec<_TestElementNode>(
          type: 'test-element',
          create: _TestElementNode.new,
        ),
      ],
    );

    for (final parentFirst in [false, true]) {
      test('collects newly created dirty subtrees, parent created first: '
          '$parentFirst', () {
        final editor = gcEditor();
        editor.update(() {
          final first = _TestElementNode();
          final second = _TestElementNode();
          final parent = parentFirst ? first : second;
          final child = parentFirst ? second : first;
          $getRoot().append(
            parent..append(
              child..append(
                $createParagraphNode()..append($createTextNode('temporary')),
              ),
            ),
          );
          parent.remove();
        }, discrete: true);
        expect(editor.editorState.nodeMap.keys, [NodeKey.root]);
      });
    }

    test('collects the untouched children of a removed element whose dirty '
        'first child was collected before it', () {
      final editor = gcEditor();
      editor.update(() {
        $getRoot().append(
          $createParagraphNode()..appendAll([
            for (final text in ['a', 'b', 'c'])
              $createTextNode(text)..setDetail(TextDetail.unmergeable.bit),
          ]),
        );
      }, discrete: true);
      editor.update(() {
        // Created before the paragraph is marked dirty, so the sweep reaches
        // it first and removes it while the paragraph still points at it.
        final element = _TestElementNode();
        ($getRoot().getFirstChild()! as ElementNode)
          ..insertChildAtStart(element)
          ..remove();
      }, discrete: true);
      expect(editor.editorState.nodeMap.keys, [NodeKey.root]);
    });
  });

  // Upstream: facebook/lexical#9108. The index of a removed node is now only
  // computed when a selection point needs it; these pin down the points that
  // do.
  group('removing the node a selection point sits on', () {
    test('moves the point to the parent at the node\'s index when no text '
        'neighbour can take it', () {
      final editor = LexicalEditor();
      editor.update(() {
        final text = $createTextNode('x');
        $getRoot().append(
          $createParagraphNode()..appendAll([
            $createLineBreakNode(),
            $createLineBreakNode(),
            text,
            $createLineBreakNode(),
          ]),
        );
        text.select(1, 1);
        text.remove();
        final selection = $getSelection()! as RangeSelection;
        expect(selection.anchor.key, $getRoot().getFirstChild()!.key);
        expect(selection.anchor.type, PointType.element);
        expect(selection.anchor.offset, 2);
        expect(selection.focus.offset, 2);
      }, discrete: true);
    });

    test('moves the point into a text neighbour', () {
      final editor = LexicalEditor();
      editor.update(() {
        final before = $createTextNode('ab')
          ..setDetail(TextDetail.unmergeable.bit);
        final text = $createTextNode('x');
        $getRoot().append($createParagraphNode()..appendAll([before, text]));
        text.select(0, 1);
        text.remove();
        final selection = $getSelection()! as RangeSelection;
        expect(selection.anchor.key, before.key);
        expect(selection.anchor.offset, 2);
        expect(selection.focus.key, before.key);
      }, discrete: true);
    });
  });

  // Upstream: facebook/lexical#9169
  group('writable nodes cached during an update', () {
    test('every write in one update reaches the same clone, and the '
        'committed version stays untouched', () {
      final editor = LexicalEditor();
      final stale = _seedStaleTextNode(editor);
      final committed = editor.editorState;
      editor.update(() {
        final first = stale.getWritable<TextNode>();
        final second = stale.getWritable<TextNode>();
        expect(identical(first, second), isTrue);
        expect(identical(first, stale), isFalse);
        expect(identical($getNodeByKey(stale.key), first), isTrue);
        first.setTextContent('b');
        expect(stale.getTextContent(), 'b');
      }, discrete: true);
      expect(committed.read(stale.getTextContent), 'a');
      expect(editor.read(stale.getTextContent), 'b');
    });

    test('a node created in the update is its own writable version', () {
      final editor = LexicalEditor();
      editor.update(() {
        final text = $createTextNode('new');
        expect(identical(text.getWritable<TextNode>(), text), isTrue);
        $getRoot().append($createParagraphNode()..append(text));
      }, discrete: true);
    });

    test('asking for the wrong type still fails', () {
      final editor = LexicalEditor();
      final stale = _seedStaleTextNode(editor);
      editor.update(() {
        stale.getWritable<TextNode>();
        expect(
          stale.getWritable<ElementNode>,
          throwsA(isA<LexicalStateError>()),
        );
      }, discrete: true);
    });
  });

  // Upstream: facebook/lexical#9941
  group('reading and exporting with the editor active', () {
    LexicalEditor readingEditor() {
      final editor = LexicalEditor(
        config: const EditorConfig(namespace: 'reading'),
        nodes: [
          NodeSpec<_EditorReadingTextNode>(
            type: 'editor-reading-text',
            create: _EditorReadingTextNode.new,
          ),
        ],
      );
      editor.update(() {
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append(_EditorReadingTextNode('a')));
      }, discrete: true);
      return editor;
    }

    Object? exportedText(Map<String, Object?> json) {
      final root = json['root']! as Map;
      final paragraph = (root['children']! as List).first as Map;
      return ((paragraph['children']! as List).first as Map)['text'];
    }

    test('text content listeners have the active editor', () {
      final editor = LexicalEditor(
        config: const EditorConfig(namespace: 'reading'),
        nodes: [
          NodeSpec<_EditorReadingTextNode>(
            type: 'editor-reading-text',
            create: _EditorReadingTextNode.new,
          ),
        ],
      );
      final seen = <String>[];
      editor
        ..registerTextContentListener(seen.add)
        ..update(() {
          $getRoot().append(
            $createParagraphNode()..append(_EditorReadingTextNode('a')),
          );
        }, discrete: true);
      expect(seen, ['reading:a']);
    });

    test('editor.toJson exports with the editor active', () {
      final editor = readingEditor();
      expect(exportedText(editor.toJson()), 'reading');
    });

    test('EditorState.toJson exports with the editor of the read it is in', () {
      final editor = readingEditor();
      final editorState = editor.editorState;
      editor.update(() => $getRoot().clear(), discrete: true);
      // A state other than the one read, such as a listener's previous
      // state read inside editor.read().
      expect(exportedText(editor.read(editorState.toJson)), 'reading');
      expect(exportedText(editorState.toJson(editor: editor)), 'reading');
    });

    test('an update listener can export both states it is given', () {
      final editor = readingEditor();
      final exported = <Object?>[];
      editor
        ..registerUpdateListener((update) {
          exported
            ..add(exportedText(update.editorState.toJson(editor: editor)))
            ..add(
              exportedText(update.previousEditorState.toJson(editor: editor)),
            );
        })
        ..update(
          () => ($getRoot().getFirstChild()! as ElementNode).append(
            _EditorReadingTextNode('b'),
          ),
          discrete: true,
        );
      expect(exported, ['reading', 'reading']);
    });
  });

  // Upstream: facebook/lexical#9793
  group('a text node shrunk under the selection', () {
    LexicalEditor setUp() {
      final editor = LexicalEditor();
      registerRichText(editor);
      editor.update(() {
        final a = $createTextNode('ab')..toggleFormat(TextFormat.bold);
        final t = $createTextNode('cde');
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..appendAll([a, t]));
        final selection = t.select(3, 3);
        selection.anchor.set(a.key, 1, PointType.text);
      }, discrete: true);
      return editor;
    }

    TextNode first() => $getRoot().getFirstDescendant()! as TextNode;
    TextNode last() => $getRoot().getLastDescendant()! as TextNode;

    final shrinks = <String, void Function()>{
      'setTextContent': () => last().setTextContent('a'),
      'spliceText': () => last().spliceText(1, 2, ''),
    };

    for (final MapEntry(key: name, value: shrink) in shrinks.entries) {
      test('$name: the committed selection stays inside the node', () {
        final editor = setUp()..update(shrink, discrete: true);
        editor.editorState.read(() {
          final selection = $getSelection()! as RangeSelection;
          expect(selection.anchor.key, first().key);
          expect(selection.anchor.offset, 1);
          expect(selection.focus.key, last().key);
          expect(selection.focus.offset, last().getTextContentSize());
        });
      });

      test('$name: a later splitText on the node does not throw', () {
        final editor = setUp()..update(shrink, discrete: true);
        final text = editor.read(() => $getRoot().getTextContent());
        editor.update(() => first().splitText([1]), discrete: true);
        expect(editor.read(() => $getRoot().getTextContent()), text);
      });
    }

    test('control: an in-bounds selection and the same splitText', () {
      final editor = setUp()
        ..update(() {
          final selection = last().select(1, 1);
          selection.anchor.set(first().key, 1, PointType.text);
        }, discrete: true)
        ..update(() => last().spliceText(1, 2, ''), discrete: true)
        ..update(() => first().splitText([1]), discrete: true);
      expect(editor.read(() => $getRoot().getTextContent()), 'abc');
    });
  });

  // Upstream: facebook/lexical#9335
  group('a read during listener dispatch', () {
    test('does not commit an update started by a commit listener until every '
        'listener of that commit has run', () async {
      final editor = LexicalEditor();
      editor.update(() {
        $getRoot()
          ..clear()
          ..append($createParagraphNode()..append($createTextNode('first')));
      }, discrete: true);

      final updates = <EditorUpdate>[];
      editor.registerUpdateListener(updates.add);
      var appended = false;
      editor.registerMutationListener('paragraph', (_) {
        if (appended) return;
        appended = true;
        editor.update(() {
          $getRoot().append(
            $createParagraphNode()..append($createTextNode('third')),
          );
        });
      });
      final reads = <String>[];
      editor.registerMutationListener('paragraph', (_) {
        reads.add(editor.read(() => $getRoot().getTextContent()));
      });

      editor.update(() {
        $getRoot().append(
          $createParagraphNode()..append($createTextNode('second')),
        );
      }, discrete: true);
      // The read must not commit the update the first mutation listener
      // started: the update listeners would have been told about it before
      // the commit that is still notifying its own listeners.
      expect(updates, hasLength(1));
      expect(_textOf(updates[0].editorState), 'first\n\nsecond');
      expect(reads, ['first\n\nsecond']);

      // The pending update commits afterwards, continuing from that state.
      await Future<void>.delayed(Duration.zero);
      expect(updates, hasLength(2));
      expect(
        identical(updates[1].previousEditorState, updates[0].editorState),
        isTrue,
      );
      expect(identical(updates[1].editorState, editor.editorState), isTrue);
      expect(reads, ['first\n\nsecond', 'first\n\nsecond\n\nthird']);
    });
  });

  // Upstream: facebook/lexical#9366
  group('stale node references', () {
    ({LexicalEditor editor, TextNode text}) removedTextNode() {
      final editor = LexicalEditor();
      late TextNode text;
      editor
        ..update(() {
          text = $createTextNode('removed');
          $getRoot().append($createParagraphNode()..append(text));
        }, discrete: true)
        ..update(() => text.getParentOrThrow().remove(), discrete: true);
      return (editor: editor, text: text);
    }

    Matcher staleError(TextNode text) => throwsA(
      isA<LexicalStateError>().having(
        (e) => e.message,
        'message',
        allOf(
          contains('key ${text.key}, type text'),
          contains('isAttached'),
          contains(r'$getNodeByKey(node.key)'),
        ),
      ),
    );

    test('the error explains how to guard a stale reference when reading', () {
      final (:editor, :text) = removedTextNode();
      editor.read(() => expect(text.getTextContent, staleError(text)));
    });

    test('the error explains how to guard a stale reference when writing', () {
      final (:editor, :text) = removedTextNode();
      editor.update(
        () => expect(() => text.setTextContent('changed'), staleError(text)),
        discrete: true,
      );
    });

    test('the suggested guards do not throw for a stale reference', () {
      final (:editor, :text) = removedTextNode();
      editor.update(() {
        expect(text.isAttached, isFalse);
        expect($getNodeByKey(text.key), isNull);
      }, discrete: true);
    });
  });

  // Upstream: facebook/lexical#9260
  group('an element with its own text content', () {
    test('its size and the document text follow getTextContent', () {
      final editor = LexicalEditor(
        nodes: [
          NodeSpec<_CustomTextElementNode>(
            type: 'custom-text-element',
            create: _CustomTextElementNode.new,
          ),
        ],
      );
      editor.update(() {
        $getRoot().appendAll([
          _CustomTextElementNode()
            ..append($createParagraphNode()..append($createTextNode('hidden'))),
          $createParagraphNode()..append($createTextNode('after')),
        ]);
      }, discrete: true);
      editor.read(() {
        final custom = $getRoot().getFirstChild()!;
        expect(custom.getTextContentSize(), '[custom]'.length);
        expect($getRoot().getTextContent(), '[custom]\n\nafter');
        expect($getRoot().getTextContentSize(), '[custom]\n\nafter'.length);
      });
    });
  });
}

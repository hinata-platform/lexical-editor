// Behaviour fixed in Lexical 0.49–0.54, reproduced against this port's API.
// Each test names the upstream pull request it was translated from.
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:test/test.dart';

LexicalEditor _editor() {
  final editor = LexicalEditor(nodes: listNodes);
  registerRichText(editor);
  registerList(editor);
  return editor;
}

Map<String, Object?> _text(String text) => {
  'detail': 0,
  'format': 0,
  'mode': 'normal',
  'style': '',
  'text': text,
  'type': 'text',
  'version': 1,
};

Map<String, Object?> _item(
  List<Map<String, Object?>> children, {
  int value = 1,
  bool? checked,
}) => {
  'children': children,
  'direction': null,
  'format': '',
  'indent': 0,
  'type': 'listitem',
  'value': value,
  'version': 1,
  'checked': ?checked,
};

Map<String, Object?> _list(
  String listType,
  List<Map<String, Object?>> items, {
  Map<String, Object?> extra = const {},
}) => {
  'children': items,
  'direction': null,
  'format': '',
  'indent': 0,
  'listType': listType,
  'start': 1,
  'tag': listType == 'number' ? 'ol' : 'ul',
  'type': 'list',
  'version': 1,
  ...extra,
};

void _load(LexicalEditor editor, List<Map<String, Object?>> blocks) {
  editor.setEditorState(
    editor.parseEditorState({
      'root': {
        'children': blocks,
        'direction': null,
        'format': '',
        'indent': 0,
        'type': 'root',
        'version': 1,
      },
    }),
  );
}

/// The list at the top of the document. Inside a read or an update.
ListNode _rootList([int index = 0]) =>
    $getRoot().getChildAtIndex(index)! as ListNode;

ListItemNode _itemAt(ListNode list, int index) =>
    list.getChildAtIndex(index)! as ListItemNode;

void main() {
  group('checked outside a check list', () {
    // Upstream: facebook/lexical#9823
    for (final listType in ['number', 'bullet']) {
      test('in a $listType list it is lost once an update edits the item', () {
        final editor = _editor();
        // A checked value an update without transforms left behind, as a
        // collaborator's change or hand-written JSON brings it in.
        _load(editor, [
          _list(listType, [
            _item([_text('one')], checked: true),
          ]),
        ]);
        expect(editor.read(() => _itemAt(_rootList(), 0).checked), isTrue);

        editor.update(() {
          // An edit of the item itself (its alignment).
          _itemAt(_rootList(), 0).setFormat(ElementFormat.center);
        }, discrete: true);
        expect(editor.read(() => _itemAt(_rootList(), 0).checked), isNull);

        // And it does not come back checked when its list becomes a check
        // list.
        editor.update(() {
          _rootList().setListType(ListType.check);
        }, discrete: true);
        expect(
          editor.read(() => _itemAt(_rootList(), 0).checked ?? false),
          isFalse,
        );
      });
    }

    test('a check list turned into another type and back is unchecked', () {
      final editor = _editor();
      _load(editor, [
        _list('check', [
          _item([_text('done')], checked: true),
        ]),
      ]);
      editor.update(() {
        _rootList().setListType(ListType.bullet);
      }, discrete: true);
      // Upstream writes no `checked` outside a check list.
      final json = editor.editorState.toJson();
      final list =
          ((json['root']! as Map)['children']! as List).first
              as Map<String, Object?>;
      final item = (list['children']! as List).first as Map<String, Object?>;
      expect(item.containsKey('checked'), isFalse);

      editor.update(() {
        _rootList().setListType(ListType.check);
      }, discrete: true);
      expect(
        editor.read(() => _itemAt(_rootList(), 0).checked ?? false),
        isFalse,
      );
    });
  });

  group('indenting between two nested lists', () {
    // Upstream: facebook/lexical#9118
    test('does not convert the second list to the first one\'s type', () {
      final editor = _editor();
      editor.update(() {
        ListItemNode nested(ListType type, List<String> texts) =>
            $createListItemNode()..append(
              $createListNode(type)..appendAll([
                for (final text in texts)
                  $createListItemNode()..append($createTextNode(text)),
              ]),
            );
        final middle = $createListItemNode()..append($createTextNode('middle'));
        $getRoot()
          ..clear()
          ..append(
            $createListNode()
              ..append(nested(ListType.bullet, ['bullet child']))
              ..append(middle)
              ..append(nested(ListType.number, ['number one', 'number two'])),
          );
        (middle.getFirstChild()! as TextNode).select(0, 0);
      }, discrete: true);

      editor.dispatchCommand(indentContentCommand, null);

      editor.read(() {
        final sublists = _rootList().children
            .cast<ListItemNode>()
            .map((item) => item.getFirstChild()! as ListNode)
            .toList();
        expect(sublists.map((list) => list.listType), [
          ListType.bullet,
          ListType.number,
        ]);
        expect(
          sublists.map(
            (list) => list.children.map((item) => item.getTextContent()),
          ),
          [
            ['bullet child', 'middle'],
            ['number one', 'number two'],
          ],
        );
      });
    });
  });

  group('splitting a list keeps the list\'s own state', () {
    // Upstream: facebook/lexical#9050. The list split off below the split
    // point stands in for the same list, so it is a copy of it — direction,
    // format, indent and node state included — rather than a fresh list.
    final styled = {
      'direction': 'rtl',
      'format': 'center',
      r'$': {'marker': 'kept'},
    };

    Map<String, Object?> tailList(LexicalEditor editor) {
      final json = editor.editorState.toJson();
      final blocks = (json['root']! as Map)['children']! as List;
      return blocks.last as Map<String, Object?>;
    }

    test('Enter on an empty item in the middle', () {
      final editor = _editor();
      _load(editor, [
        _list('bullet', [
          _item([_text('a')]),
          _item([], value: 2),
          _item([_text('c')], value: 3),
        ], extra: styled),
      ]);
      editor.update(
        () => _itemAt(_rootList(), 1).selectStart(),
        discrete: true,
      );
      editor.dispatchCommand(insertParagraphCommand, null);

      final tail = tailList(editor);
      expect(tail['type'], 'list');
      expect(tail['direction'], 'rtl');
      expect(tail['format'], 'center');
      expect(tail[r'$'], {'marker': 'kept'});
    });

    test('Backspace at the start of the first item', () {
      final editor = _editor();
      _load(editor, [
        _list('bullet', [
          _item([_text('a')]),
          _item([_text('b')], value: 2),
          _item([_text('c')], value: 3),
        ], extra: styled),
      ]);
      editor.update(
        () =>
            (_itemAt(_rootList(), 0).getFirstChild()! as TextNode).select(0, 0),
        discrete: true,
      );
      editor.dispatchCommand(deleteCharacterCommand, true);

      expect(
        editor.read(() => $getRoot().children.map((n) => n.type).toList()),
        ['paragraph', 'list'],
      );
      final tail = tailList(editor);
      expect(tail['direction'], 'rtl');
      expect(tail['format'], 'center');
      expect(tail[r'$'], {'marker': 'kept'});
    });
  });

  group('delete line', () {
    // Upstream: facebook/lexical#8851 enables DELETE_LINE in table cells; the
    // list has no handler for it and must not swallow it either.
    test('falls through to the default handler inside an item', () {
      final editor = _editor();
      _load(editor, [
        _list('bullet', [
          _item([_text('hello world')]),
        ]),
      ]);
      editor.update(
        () => (_itemAt(_rootList(), 0).getFirstChild()! as TextNode).select(
          11,
          11,
        ),
        discrete: true,
      );
      editor.dispatchCommand(deleteLineCommand, true);
      expect(editor.read(() => _rootList().getTextContent()), '');
    });
  });

  // Upstream updateChildrenListItemValue (0.48 and 0.54): an item that only
  // holds a nested list takes the next value but does not use it up, so the
  // item after it carries on from the item before it.
  test('an item holding only a nested list does not use up a number', () {
    final editor = _editor();
    editor.update(() {
      $getRoot()
        ..clear()
        ..append(
          $createListNode(ListType.number)..appendAll([
            $createListItemNode()..append($createTextNode('eins')),
            $createListItemNode()..append(
              $createListNode(ListType.number)
                ..append($createListItemNode()..append($createTextNode('a'))),
            ),
            $createListItemNode()..append($createTextNode('zwei')),
            $createListItemNode()..append($createTextNode('drei')),
          ]),
        );
    }, discrete: true);
    expect(
      editor.read(
        () => ($getRoot().getFirstChild()! as ListNode).children
            .cast<ListItemNode>()
            .map((item) => item.value)
            .toList(),
      ),
      [1, 2, 2, 3],
    );
  });
}

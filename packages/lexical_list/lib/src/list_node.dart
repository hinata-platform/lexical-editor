/// List containers.
library;

import 'package:lexical_core/lexical_core.dart';

import 'list_item_node.dart';

/// The kinds of list Lexical serializes.
enum ListType {
  /// Unordered.
  bullet('bullet', 'ul'),

  /// Ordered.
  number('number', 'ol'),

  /// A checklist. Its items carry a `checked` flag.
  check('check', 'ul');

  const ListType(this.wire, this.tag);

  /// The wire-format `listType` value.
  final String wire;

  /// The wire-format `tag` value that accompanies it.
  ///
  /// It is derived rather than authored — a check list is `ul` — so it is
  /// recomputed on export instead of being copied through.
  final String tag;

  /// Parses a wire-format list type, defaulting to [number].
  ///
  /// The default is upstream's schema default, the first member of its
  /// `listType` enum. It matters for the compact form Lexical >= 0.51 writes,
  /// which leaves `listType` out exactly when it is `number`. The legacy
  /// tag-form values some older documents carry, `ul` and `ol`, are read as
  /// the aliases upstream reads them as.
  static ListType fromWire(Object? value) {
    for (final type in ListType.values) {
      if (type.wire == value) return type;
    }
    return switch (value) {
      'ul' => ListType.bullet,
      _ => ListType.number,
    };
  }
}

/// A list container.
class ListNode extends ElementNode {
  /// Creates a list of [listType] numbered from [start].
  ListNode([this._listType = ListType.bullet, this._start = 1]);

  ListType _listType;
  int _start;

  @override
  String get type => 'list';

  @override
  ListNode clone() => ListNode(_listType, _start);

  @override
  void afterCloneFrom(covariant ListNode prev) {
    super.afterCloneFrom(prev);
    _listType = prev._listType;
    _start = prev._start;
  }

  /// The kind of list.
  ListType get listType => getLatest<ListNode>()._listType;

  /// The number the first item is labelled with.
  int get start => getLatest<ListNode>()._start;

  /// Changes the kind of list, renumbering its items.
  ListNode setListType(ListType value) {
    final writable = getWritable<ListNode>().._listType = value;
    renumberItems(writable);
    return writable;
  }

  /// Changes the starting number, renumbering its items.
  ListNode setStart(int value) {
    final writable = getWritable<ListNode>().._start = value;
    renumberItems(writable);
    return writable;
  }

  @override
  Map<String, Object?> exportJson() => {
    ...super.exportJson(),
    'listType': _listType.wire,
    'start': _start,
    'tag': _listType.tag,
  };

  @override
  void updateFromJson(Map<String, Object?> json) {
    super.updateFromJson(json);
    _listType = ListType.fromWire(json['listType']);
    final start = json['start'];
    _start = start is int ? start : 1;
  }
}

/// Renumbers [list]'s direct item children from its start value.
///
/// `listitem.value` is derived, not authored. It is maintained by a transform
/// rather than recomputed on export, because import must stay verbatim: a
/// document whose values disagree with its positions is upstream's problem to
/// have created, and silently rewriting it on load would break the fixed-point
/// round-trip.
///
/// Outside a check list an item has no `checked`, which is cleared here, as
/// upstream's `updateChildrenListItemValue` does, so that it does not come
/// back the moment the list becomes a check list again.
void renumberItems(ListNode list) {
  final isCheckList = list.listType == ListType.check;
  var value = list.start;
  for (final child in list.children) {
    if (child is ListItemNode) {
      if (child.value != value) child.setValue(value);
      if (!isCheckList && child.checked != null) child.setChecked(null);
      // An item that only holds a nested list shows no number of its own,
      // so it does not use one up — as upstream counts.
      if (child.getFirstChild() is! ListNode) value++;
    }
  }
}

/// Registers the transforms that keep list items in step with their list.
///
/// The list's own transform renumbers its items; the item's clears a
/// `checked` it holds outside a check list, for an edit that changes the item
/// but not its list.
Unsubscribe registerListNumbering(LexicalEditor editor) {
  final unsubscribes = [
    editor.registerNodeTransform('list', (node) {
      if (node is ListNode) renumberItems(node);
    }),
    editor.registerNodeTransform('listitem', (node) {
      // `checked` first: it is the cheap test, and null for almost every
      // item a renumbering touches.
      if (node is! ListItemNode || node.checked == null) return;
      final list = node.getParent();
      if (list is ListNode && list.listType != ListType.check) {
        node.setChecked(null);
      }
    }),
  ];
  return () {
    for (final unsubscribe in unsubscribes) {
      unsubscribe();
    }
  };
}

/// A copy of [list] — type, start, format, indent, direction and node state —
/// with no children, for the list that stands in for it below a split.
ListNode $copyListNode(ListNode list) {
  final latest = list.getLatest<ListNode>();
  return latest.clone()..afterCloneFrom(latest);
}

/// Creates a list, applying any registered node replacement.
ListNode $createListNode([
  ListType listType = ListType.bullet,
  int start = 1,
]) => $applyNodeReplacement(ListNode(listType, start));

/// Removing detached nodes from the pending state at commit.
///
/// Nodes are removed from the tree by unlinking their pointers, which leaves
/// them in the node map. Without a sweep they would be copied into every
/// subsequent state for the lifetime of the editor — unbounded growth over a
/// long editing session, and one that is invisible until a profiler is
/// pointed at it.
///
/// The sweep is O(dirty nodes), not O(document): only a node that changed
/// this update can have become detached.
library;

import 'package:meta/meta.dart';

import 'editor_state.dart';
import 'keys.dart';
import 'nodes/element_node.dart';
import 'nodes/lexical_node.dart';
import 'updates.dart';

/// Drops nodes that became unreachable from the root during this update.
///
/// Must run inside the update context, while [pending] is the active state.
@internal
void garbageCollectDetachedNodes(
  EditorState previous,
  EditorState pending,
  Set<NodeKey> dirtyLeaves,
  Map<NodeKey, bool> dirtyElements,
) {
  final previousMap = previous.nodeMap;
  final map = pending.nodeMapInternal;
  // Dirty elements this sweep already took out of the map. A detached
  // element's children are found by walking its sibling chain, and a child
  // collected earlier in the sweep — a dirty element visited before its
  // parent — would otherwise cut that chain, leaving every sibling after it
  // in the state. A subtree's own nodes cannot: each element's children are
  // all queued before any of them is removed.
  final removed = <NodeKey, LexicalNode>{};
  var collectedLeaves = false;

  for (final key in dirtyElements.keys.toList()) {
    final node = map[key];
    if (node == null || node.isAttached) continue;
    if (node is ElementNode) {
      _collectSubtree(
        node,
        map,
        removed,
        previousMap,
        dirtyLeaves,
        dirtyElements,
      );
    }
    // A node created and dereferenced within the same update never existed
    // for a listener, so it should not be reported as dirty either.
    if (!previousMap.containsKey(key)) dirtyElements.remove(key);
    removed[key] = node;
    map.remove(key);
  }

  for (final key in dirtyLeaves.toList()) {
    final node = map[key];
    if (node == null || node.isAttached) continue;
    if (!previousMap.containsKey(key)) dirtyLeaves.remove(key);
    map.remove(key);
    collectedLeaves = true;
  }

  // The writable-node cache must not hand a collected node back. It holds
  // only the nodes written in this update, so this is no more work than the
  // sweep itself — and none at all when nothing was collected.
  if (removed.isNotEmpty || collectedLeaves) {
    $getActiveEditor().cloneNotNeeded.removeWhere(
      (key, _) => !map.containsKey(key),
    );
  }
}

/// Removes every descendant of a detached element.
///
/// Iterative rather than recursive: a detached subtree can be arbitrarily
/// deep, and the sweep must not be the thing that overflows the stack.
void _collectSubtree(
  ElementNode root,
  Map<NodeKey, LexicalNode> map,
  Map<NodeKey, LexicalNode> removed,
  Map<NodeKey, LexicalNode> previousMap,
  Set<NodeKey> dirtyLeaves,
  Map<NodeKey, bool> dirtyElements,
) {
  final queue = <NodeKey>[];
  _enqueueChildren(root, map, removed, queue);

  while (queue.isNotEmpty) {
    final key = queue.removeLast();
    final node = map[key];
    // Collected already, with its own subtree.
    if (node == null) continue;
    if (node is ElementNode) {
      _enqueueChildren(node, map, removed, queue);
      if (!previousMap.containsKey(key)) dirtyElements.remove(key);
    } else if (!previousMap.containsKey(key)) {
      dirtyLeaves.remove(key);
    }
    map.remove(key);
  }
}

void _enqueueChildren(
  ElementNode element,
  Map<NodeKey, LexicalNode> map,
  Map<NodeKey, LexicalNode> removed,
  List<NodeKey> queue,
) {
  var childKey = element.firstKey;
  while (childKey != null) {
    queue.add(childKey);
    childKey = (map[childKey] ?? removed[childKey])?.nextKey;
  }
}

/// Undo and redo over immutable editor-state snapshots.
library;

import 'dart:convert';

import 'package:lexical_core/lexical_core.dart';
import 'package:meta/meta.dart';

/// Update tag that forces a new undo entry.
const String historyPushTag = 'history-push';

/// Update tag that folds the change into the previous undo entry.
const String historyMergeTag = 'history-merge';

/// Update tag marking a change *produced by* history, so it is not recorded.
const String historicTag = 'historic';

/// The tag a collaborative change carries.
///
/// Declared here rather than imported: this package must not depend on
/// `lexical_collab` to know that someone else's typing is not this user's to
/// undo. The string is upstream's, so anything else using it agrees.
const String collaborationTag = 'collaboration';

/// How one commit relates to the previous undo entry.
enum HistoryMergeAction {
  /// Start a new undo entry.
  push,

  /// Fold into the current entry — a continued typing run.
  merge,

  /// Record nothing; the change came from history itself.
  discard,
}

/// The shape of a change, used to decide whether a run continues.
///
/// Coalescing is driven by this and by update tags, **not by a timer**.
/// Timer-based coalescing produces tests that pass locally and flake in CI,
/// and it makes undo granularity depend on how fast the user types rather
/// than on what they did.
enum HistoryChangeType {
  /// Anything that ends the current run.
  other,

  /// Text appended at the caret inside one text node.
  insertText,

  /// Text removed before the caret inside one text node.
  deleteBackward,

  /// Text removed after the caret inside one text node.
  deleteForward,
}

/// One state of one editor on the stacks.
///
/// A history can be shared by several editors — a nested editor joining its
/// parent's — so every entry names the editor whose state it is, and an undo
/// installs it there rather than in the editor the command reached.
final class _Entry {
  const _Entry(this.editor, this.state);

  final LexicalEditor editor;
  final EditorState state;
}

/// The undo and redo stacks.
///
/// Because committed states are immutable and structurally shared, an undo
/// stack is a list of state references: cheap to keep, and correct by
/// construction rather than by replaying operations.
final class HistoryState {
  /// Creates an empty history.
  HistoryState({this.maxDepth = 500});

  /// How many undo entries to retain. Older entries are dropped.
  final int maxDepth;

  final List<_Entry> _undo = <_Entry>[];
  final List<_Entry> _redo = <_Entry>[];

  _Entry? _current;

  /// The last state each editor sharing this history committed.
  ///
  /// Read when an undo reaches an editor other than the current one: that
  /// editor may be the one running the undo command, whose own state is
  /// then an update in flight rather than what it shows.
  final Expando<EditorState> _committed = Expando<EditorState>();
  HistoryChangeType _lastChangeType = HistoryChangeType.other;
  NodeKey? _lastChangeKey;

  /// Whether an undo is available.
  bool get canUndo => _undo.isNotEmpty;

  /// Whether a redo is available.
  bool get canRedo => _redo.isNotEmpty;

  /// Number of retained undo entries.
  int get undoDepth => _undo.length;

  /// Number of retained redo entries.
  int get redoDepth => _redo.length;

  /// Forgets everything, keeping the current state as the baseline.
  void clear() {
    _undo.clear();
    _redo.clear();
    _lastChangeType = HistoryChangeType.other;
    _lastChangeKey = null;
  }
}

/// Wires undo and redo into [editor].
///
/// Registers handlers for `undoCommand`, `redoCommand` and
/// `clearHistoryCommand` at [CommandPriority.editor], so an application can
/// override any of them by registering at `beforeEditor`.
///
/// Returns an unsubscribe callback that removes every registration.
Unsubscribe registerHistory(
  LexicalEditor editor, {
  HistoryState? state,
  void Function(HistoryState state)? onChange,
}) {
  final history = state ?? HistoryState();
  history._current = _Entry(editor, editor.editorState);
  history._committed[editor] = editor.editorState;
  // Seeded from the state rather than left null, so registering announces
  // nothing. Dispatching a command opens an update, and every Flutter
  // integration registers from `initState` — which is inside a build, where a
  // commit would notify listeners that are not allowed to rebuild yet.
  var reportedCanUndo = history.canUndo;
  var reportedCanRedo = history.canRedo;

  // Only dispatch on an actual change. A dispatch opens an update, and an
  // update fires this listener again — cheap to make idempotent, expensive
  // to debug once it is not.
  void notify() {
    onChange?.call(history);
    if (reportedCanUndo != history.canUndo) {
      reportedCanUndo = history.canUndo;
      editor.dispatchCommand(canUndoCommand, history.canUndo);
    }
    if (reportedCanRedo != history.canRedo) {
      reportedCanRedo = history.canRedo;
      editor.dispatchCommand(canRedoCommand, history.canRedo);
    }
  }

  final subscriptions = <Unsubscribe>[
    editor.registerUpdateListener((update) {
      final action = _decide(history, editor, update);
      switch (action) {
        case HistoryMergeAction.discard:
        case HistoryMergeAction.merge:
          break;
        case HistoryMergeAction.push:
          final undoEntry = _undoEntry(
            editor,
            update.previousEditorState,
            history._current,
          );
          if (undoEntry != null) {
            history._undo.add(undoEntry);
            if (history._undo.length > history.maxDepth) {
              history._undo.removeAt(0);
            }
          }
          history._redo.clear();
      }
      history._current = _Entry(editor, update.editorState);
      history._committed[editor] = update.editorState;
      if (action != HistoryMergeAction.discard) notify();
    }),
    editor.registerCommand(undoCommand, (_) {
      return _undo(history, notify);
    }, CommandPriority.editor),
    editor.registerCommand(redoCommand, (_) {
      return _redo(history, notify);
    }, CommandPriority.editor),
    editor.registerCommand(clearHistoryCommand, (_) {
      history.clear();
      notify();
      return true;
    }, CommandPriority.editor),
  ];

  notify();

  return () {
    for (final unsubscribe in subscriptions) {
      unsubscribe();
    }
  };
}

/// The entry an update of [editor] pushes onto the undo stack.
///
/// [current] is the state to go back to — unless a shared history's current
/// state belongs to another editor, which this update does not change:
/// restoring that would undo nothing here. This editor's own state before
/// the update is the one to keep then.
_Entry? _undoEntry(
  LexicalEditor editor,
  EditorState previousState,
  _Entry? current,
) {
  if (current == null) return null;
  if (identical(current.editor, editor)) return current;
  return _Entry(editor, previousState);
}

/// The entry that reverses [entry], for the opposite stack.
///
/// With one editor that is always the current entry. With a shared history
/// the current entry may belong to an editor [entry] does not change, so the
/// state about to be overwritten is the last one [entry]'s own editor
/// committed.
_Entry _inverseEntry(HistoryState history, _Entry entry) {
  final current = history._current;
  if (current != null && identical(current.editor, entry.editor)) {
    return current;
  }
  final editor = entry.editor;
  return _Entry(editor, history._committed[editor] ?? editor.editorState);
}

bool _undo(HistoryState history, void Function() notify) {
  if (history._undo.isEmpty) return false;
  final previous = history._undo.removeLast();
  history._redo.add(_inverseEntry(history, previous));
  _restore(history, previous);
  notify();
  return true;
}

bool _redo(HistoryState history, void Function() notify) {
  if (history._redo.isEmpty) return false;
  final next = history._redo.removeLast();
  history._undo.add(_inverseEntry(history, next));
  _restore(history, next);
  notify();
  return true;
}

void _restore(HistoryState history, _Entry entry) {
  history
    .._current = entry
    .._lastChangeType = HistoryChangeType.other
    .._lastChangeKey = null;
  entry.editor.setEditorState(entry.state, tags: {historicTag});
}

HistoryMergeAction _decide(
  HistoryState history,
  LexicalEditor editor,
  EditorUpdate update,
) {
  if (update.hasTag(historicTag)) return HistoryMergeAction.discard;
  // A collaborator's change is not a step this user took, so it must not
  // become one: pressing undo would otherwise step back over someone else's
  // typing instead of over your own. Merging it into the current step is the
  // most this can do — a snapshot history cannot undo *only* the local
  // changes, which is why collaborative sessions want an undo manager scoped
  // to the replicated document instead of this one.
  if (update.hasTag(collaborationTag)) {
    history
      .._lastChangeType = HistoryChangeType.other
      .._lastChangeKey = null;
    return HistoryMergeAction.merge;
  }
  if (update.hasTag(historyPushTag)) {
    history
      .._lastChangeType = HistoryChangeType.other
      .._lastChangeKey = null;
    return HistoryMergeAction.push;
  }
  // Folding a change into an entry of another editor sharing this history
  // would leave nothing to undo it with.
  final current = history._current;
  final isSameEditor = current == null || identical(current.editor, editor);
  if (update.hasTag(historyMergeTag) && isSameEditor) {
    return HistoryMergeAction.merge;
  }
  if (history._current == null) return HistoryMergeAction.push;

  // A commit that dirtied no node changed no character: the caret moved, and
  // where someone last clicked is not a step in the document's history.
  // Recording it makes undo appear broken — the text before and after the
  // entry is identical, so the first undo only moves the caret back — and,
  // worse, pushing clears the redo stack, so clicking anywhere after an undo
  // throws the redo away. `isFullReconcile` is excluded because a state
  // installed wholesale carries no dirty sets to reason about and *is* a step.
  if (!update.isFullReconcile &&
      update.dirtyLeaves.isEmpty &&
      update.dirtyElements.isEmpty) {
    // The run ends all the same: text typed, caret moved, text typed again is
    // two edits, not one, and undo should take them one at a time.
    history
      .._lastChangeType = HistoryChangeType.other
      .._lastChangeKey = null;
    return update.editorState.selection == null
        ? HistoryMergeAction.discard
        : HistoryMergeAction.merge;
  }

  final change = classifyChange(update);
  final sameRun =
      change.type != HistoryChangeType.other &&
      change.type == history._lastChangeType &&
      change.key == history._lastChangeKey;

  history
    .._lastChangeType = change.type
    .._lastChangeKey = change.key;

  if (sameRun) return HistoryMergeAction.merge;

  // A node can be marked dirty and end up identical — a transform that undid
  // the edit, or a write of the value that was already there. Nothing about
  // the document differs, so there is nothing for an undo to step back over.
  if (update.dirtyLeaves.length == 1 && _leafUnchanged(update)) {
    return HistoryMergeAction.merge;
  }

  return HistoryMergeAction.push;
}

/// Whether the single dirty leaf of [update] came out of it unchanged.
bool _leafUnchanged(EditorUpdate update) {
  final previousSelection = update.previousEditorState.selection;
  final nextSelection = update.editorState.selection;
  // Deleting a line leaves its remaining text node untouched while the
  // selection moves out of the element and into that text. The node compares
  // equal, but the document lost a line: that is a step, and it must push.
  if (previousSelection is RangeSelection &&
      nextSelection is RangeSelection &&
      previousSelection.anchor.type == PointType.element &&
      previousSelection.focus.type == PointType.element &&
      nextSelection.anchor.type == PointType.text &&
      nextSelection.focus.type == PointType.text) {
    return false;
  }

  final key = update.dirtyLeaves.single;
  final before = update.previousEditorState.nodeMap[key];
  final after = update.editorState.nodeMap[key];
  if (before is! TextNode || after is! TextNode) return false;
  final beforeParent = update.previousEditorState.read(
    () => before.getParent()?.key,
  );
  final afterParent = update.editorState.read(() => after.getParent()?.key);
  if (beforeParent != afterParent) return false;

  // Comparing the serialized form rather than field by field, so a node type
  // that carries extra state is compared by all of it. Key order is stable
  // for a given type, which is what makes encoding a sound comparison.
  final beforeJson = jsonEncode(
    update.previousEditorState.read(before.exportJson),
  );
  final afterJson = jsonEncode(update.editorState.read(after.exportJson));
  return beforeJson == afterJson;
}

/// The classification of a single commit.
@immutable
final class HistoryChange {
  /// Describes one commit.
  const HistoryChange(this.type, this.key);

  /// What kind of change this was.
  final HistoryChangeType type;

  /// The text node it happened in, when there was exactly one.
  final NodeKey? key;
}

/// Classifies [update] as a continuable run or as something that breaks one.
///
/// A run continues only when exactly one text node changed, its formatting
/// did not, no element was modified in its own right, and the new text
/// extends or truncates the old one at a single edge. Anything else — a
/// format toggle, a split, a paste, a structural change — starts a new undo
/// entry, which is what a user expects when they press undo.
@visibleForTesting
HistoryChange classifyChange(EditorUpdate update) {
  const none = HistoryChange(HistoryChangeType.other, null);
  if (update.isFullReconcile) return none;
  if (update.dirtyLeaves.length != 1) return none;
  // An element dirty with `true` was modified in its own right; `false` means
  // it is dirty only because a descendant changed, which is expected here.
  //
  // The root is exempt: the transform pass always flags it intentionally
  // dirty so its transform can act as the update finalizer, so its value
  // carries no information about what the user did. A genuine structural
  // change at the root still shows up as some *other* element being
  // intentionally dirty — the node that was added or removed.
  final structural = update.dirtyElements.entries.any(
    (entry) => entry.value && entry.key != NodeKey.root,
  );
  if (structural) return none;

  final key = update.dirtyLeaves.single;
  final before = update.previousEditorState.nodeMap[key];
  final after = update.editorState.nodeMap[key];
  if (before is! TextNode || after is! TextNode) return none;

  final oldText = update.previousEditorState.read(before.getTextContent);
  final newText = update.editorState.read(after.getTextContent);
  if (oldText == newText) return none;

  final beforeAttributes = update.previousEditorState.read(
    () => (before.getFormat(), before.getStyle(), before.getMode()),
  );
  final afterAttributes = update.editorState.read(
    () => (after.getFormat(), after.getStyle(), after.getMode()),
  );
  if (beforeAttributes != afterAttributes) return none;

  if (newText.length > oldText.length && newText.startsWith(oldText)) {
    return HistoryChange(HistoryChangeType.insertText, key);
  }
  if (newText.length < oldText.length && oldText.startsWith(newText)) {
    return HistoryChange(HistoryChangeType.deleteBackward, key);
  }
  if (newText.length < oldText.length && oldText.endsWith(newText)) {
    return HistoryChange(HistoryChangeType.deleteForward, key);
  }
  return none;
}

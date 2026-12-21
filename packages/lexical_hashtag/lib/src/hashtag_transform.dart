/// Turning `#something` into a hashtag while it is typed.
library;

import 'package:lexical_core/lexical_core.dart';

import 'hashtag_node.dart';

/// What counts as a hashtag.
///
/// `#` followed by letters, digits or underscores, and only at the start of a
/// word — otherwise `a#b` and every URL fragment would become one. Letters
/// are matched by Unicode class, so `#Grüße` and `#مرحبا` are tags too.
final RegExp defaultHashtagPattern = RegExp(
  r'(?<![\w#])#[\p{L}\p{N}_]+',
  unicode: true,
);

/// Detects hashtags as they are typed, and undoes the detection when the
/// text stops being one.
///
/// Without this a `HashtagNode` can only be created in code — which is what
/// `lexical_hashtag` did until now, and not what a package with this name is
/// expected to do. Upstream registers the same pair of transforms.
///
/// ```dart
/// final editor = LexicalEditor(nodes: hashtagNodes);
/// registerHashtag(editor);
/// ```
///
/// Both directions matter and the second is the one that is easy to forget:
/// deleting the `#` in front of a tag has to turn it back into ordinary text,
/// or the run stays a hashtag that no longer looks like one.
///
/// Text inside a code block is left alone — `#include` is not a tag.
Unsubscribe registerHashtag(
  LexicalEditor editor, {
  RegExp? pattern,
  Set<String> excludedAncestors = const {'code'},
}) {
  final match = pattern ?? defaultHashtagPattern;

  bool insideExcluded(LexicalNode node) {
    for (
      LexicalNode? parent = node.getParent();
      parent != null;
      parent = parent.getParent()
    ) {
      if (excludedAncestors.contains(parent.type)) return true;
    }
    return false;
  }

  // A tag is found as a fresh parse of the paragraph would find it: the text
  // of the run before it — in another format, so another node — decides
  // whether `#` starts a word. Upstream, bold "b" followed by "#tag" is text.
  String before(LexicalNode node) {
    final previous = node.getPreviousSibling();
    return previous is TextNode ? previous.getTextContent() : '';
  }

  final unsubscribes = <Unsubscribe>[
    editor.registerNodeTransform('text', (node) {
      if (node is! TextNode || node is HashtagNode) return;
      // A tag right after this run is found again against its new end.
      final next = node.getNextSibling();
      if (next is HashtagNode) next.markDirty();
      if (node.isToken || insideExcluded(node)) return;
      final text = node.getTextContent();
      final prefix = before(node);
      final found = match
          .allMatches(prefix + text)
          .where((hit) => hit.start >= prefix.length)
          .firstOrNull;
      if (found == null) return;
      final hit = (
        start: found.start - prefix.length,
        end: found.end - prefix.length,
      );

      // Split off the tag and replace only that run: the surrounding text
      // keeps its own formatting, and the caret keeps its offsets.
      final offsets = <int>[
        if (hit.start > 0) hit.start,
        if (hit.end < text.length) hit.end,
      ];
      final parts = offsets.isEmpty ? [node] : node.splitText(offsets);
      final target = hit.start > 0 ? parts[1] : parts.first;
      final hashtag = $createHashtagNode(target.getTextContent())
        ..setFormat(target.getFormat())
        ..setStyle(target.getStyle());
      _copyNodeState(target, hashtag);
      target.replace(hashtag);
    }),
    editor.registerNodeTransform('hashtag', (node) {
      if (node is! HashtagNode) return;
      final text = node.getTextContent();
      final prefix = before(node);
      // Still exactly a tag: nothing to do.
      if (match
          .allMatches(prefix + text)
          .any(
            (hit) =>
                hit.start == prefix.length &&
                hit.end == prefix.length + text.length,
          )) {
        return;
      }
      // No longer one — the `#` was deleted, or ordinary text was typed onto
      // the end. It goes back to being text, and the transform above picks
      // the tag out again if one is still in there.
      final plain = $createTextNode(text)
        ..setFormat(node.getFormat())
        ..setStyle(node.getStyle());
      _copyNodeState(node, plain);
      node.replace(plain);
    }),
  ];

  return () {
    for (final unsubscribe in unsubscribes) {
      unsubscribe();
    }
  };
}

/// Gives [to] the node state of [from] — comment ids, a suggestion's members,
/// whatever a collaborator stored on the text — for every key [to] does not
/// hold already, as upstream's text entities do.
void _copyNodeState(LexicalNode from, LexicalNode to) {
  // Read through the core's internal field: the public `nodeState` getter
  // would allocate an empty container on a node that has none.
  // ignore: invalid_use_of_internal_member
  final source = from.state;
  if (source == null || source.isEmpty) return;
  final target = to.getWritable<LexicalNode>().nodeState;
  for (final MapEntry(:key, :value) in source.flat.entries) {
    if (!target.flat.containsKey(key)) target.setFlat(key, value);
  }
  for (final MapEntry(:key, :value) in source.nested.entries) {
    if (!target.nested.containsKey(key)) target[key] = value;
  }
}

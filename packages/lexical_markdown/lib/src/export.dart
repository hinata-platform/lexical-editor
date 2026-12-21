/// A document back into markdown text.
library;

import 'package:lexical_core/lexical_core.dart';

import 'transformers.dart';

/// Renders the document as markdown.
///
/// Must be called inside a read or an update.
String $convertToMarkdown({
  MarkdownTransformers transformers = const MarkdownTransformers(),
}) {
  final blocks = <String>[];
  for (final child in $getRoot().children) {
    final rendered = _exportBlock(child, transformers);
    if (rendered != null) blocks.add(rendered);
  }
  return blocks.join('\n\n');
}

String? _exportBlock(LexicalNode node, MarkdownTransformers transformers) {
  String exportChildren(ElementNode element) =>
      _exportInline(element, transformers);

  // Blocks that contain blocks: a list holds items, and an item may hold a
  // nested list. Rendering only the node a rule claimed would silently drop
  // every level below the first.
  final nested = <String>[
    if (node is ElementNode)
      for (final child in node.children)
        if (child is ElementNode && !child.isInline)
          ?_exportBlock(child, transformers),
  ];

  for (final transformer in transformers.elements) {
    final rendered = transformer.export(node, exportChildren);
    if (rendered == null) continue;
    if (transformer.exportsSubtree) return rendered;
    final parts = <String>[if (rendered.isNotEmpty) rendered, ...nested];
    return parts.join('\n');
  }

  if (nested.isNotEmpty) return nested.join('\n');
  // A block that is not an element has no children to fall back on — a
  // decorator either has a rule that names it or has no markdown spelling.
  return node is ElementNode ? exportChildren(node) : null;
}

/// Renders an element's inline children.
///
/// Formats are opened in a **fixed order** rather than in the order the bits
/// happen to appear, and closed innermost first. Markdown has no way to
/// express crossing delimiters, so a stack is what keeps `**_a_**` from coming
/// back as `**_a**_`, which no parser accepts.
///
/// Upstream: meta/lexical#9420. A marker stays open across the runs that
/// share its format, so `**x*y*z**` is not written as `**x*****y*****z**`,
/// which reads back as other text. A marker never sits beside whitespace —
/// CommonMark only lets `**` open before and close after a non-space — so the
/// space a format covers goes outside its markers, and a run that is only
/// whitespace opens nothing.
String _exportInline(ElementNode element, MarkdownTransformers transformers) {
  final buffer = StringBuffer();
  final open = <TextFormatTransformer>[];

  /// Closes every marker from the top of the stack down to [index].
  void closeFrom(int index) {
    while (open.length > index) {
      buffer.write(open.removeLast().tag);
    }
  }

  for (final child in element.children) {
    if (child is! TextNode) {
      closeFrom(0);
      final rendered = _exportInlineNode(child, transformers);
      if (rendered != null) {
        buffer.write(rendered);
      } else if (child is LineBreakNode) {
        buffer.write('\n');
      } else if (child is ElementNode && child.isInline) {
        buffer.write(_exportInline(child, transformers));
      }
      continue;
    }

    final raw = child.getTextContent();
    final isCode = child.hasFormat(TextFormat.code);
    final holdsMarker = raw.trim().isNotEmpty;
    // One delimiter per format: `**` and `__` both mean bold, and writing
    // both would produce `**__x__**`. Code is written around the text as a
    // span of its own, inside every other format.
    final wanted = _markersOf(child, transformers, withCode: false);

    // A marker that this run does not carry closes before it, and so does
    // every marker opened after it.
    final mismatch = open.indexWhere(
      (marker) =>
          !wanted.contains(marker) ||
          (!holdsMarker && !_continues(child, marker.format)),
    );
    if (mismatch >= 0) closeFrom(mismatch);

    final text = isCode
        ? _codeSpan(raw, transformers)
        : raw.replaceAllMapped(_markup, (match) => '\\${match[0]}');
    if (!holdsMarker && !isCode) {
      buffer.write(text);
      continue;
    }

    final body = isCode ? text : text.trim();
    final leading = isCode ? '' : text.substring(0, text.indexOf(body));
    final trailing = isCode ? '' : text.substring(leading.length + body.length);
    buffer.write(leading);
    if (holdsMarker) {
      for (final marker in wanted) {
        if (open.contains(marker)) continue;
        buffer.write(marker.tag);
        open.add(marker);
      }
    }
    buffer.write(body);
    // A marker this run carries closes here unless text after it, past any
    // whitespace that carries it too, needs it open.
    final ending = open.indexWhere(
      (marker) => !_continues(child, marker.format),
    );
    if (ending >= 0) closeFrom(ending);
    buffer.write(trailing);
  }

  closeFrom(0);
  return buffer.toString();
}

/// The markers [node] needs, one per format, in the order of [transformers].
List<TextFormatTransformer> _markersOf(
  TextNode node,
  MarkdownTransformers transformers, {
  required bool withCode,
}) {
  final markers = <TextFormatTransformer>[];
  final seen = <TextFormat>{};
  for (final transformer in transformers.textFormats) {
    if (!withCode && transformer.format == TextFormat.code) continue;
    if (!node.hasFormat(transformer.format)) continue;
    if (!seen.add(transformer.format)) continue;
    markers.add(transformer);
  }
  return markers;
}

/// Whether text after [node] in its element still carries [format] and can
/// hold the marker, looking past whitespace-only runs that carry it too.
///
/// Mirrors upstream's `$continuesTag`: a marker cannot close on whitespace,
/// so it either closes before the space or stays open across it to the text
/// that needs it.
bool _continues(TextNode node, TextFormat format) {
  var next = node.getNextSibling();
  while (next is TextNode && next.hasFormat(format)) {
    final text = next.getTextContent();
    if (text.trim().isNotEmpty) return true;
    // Markdown import matches a marker within one line.
    if (text.contains('\n')) return false;
    next = next.getNextSibling();
  }
  return false;
}

/// [text] as a code span, delimited by the code transformer's tag.
String _codeSpan(String text, MarkdownTransformers transformers) {
  final tag = transformers.textFormats
      .firstWhere(
        (transformer) => transformer.format == TextFormat.code,
        orElse: () => const TextFormatTransformer(
          tag: '`',
          format: TextFormat.code,
          literal: true,
        ),
      )
      .tag;
  return '$tag$text$tag';
}

/// What text has to escape to come back as itself: the format delimiters and
/// the backslash upstream escapes, and an `&` that would start a numeric
/// reference, which import decodes.
final RegExp _markup = RegExp(r'[*_`~\\]|&(?=#\d{1,7};)');

String? _exportInlineNode(LexicalNode node, MarkdownTransformers transformers) {
  String exportChildren(ElementNode element) =>
      _exportInline(element, transformers);
  for (final transformer in transformers.textMatches) {
    final rendered = transformer.export(node, exportChildren);
    if (rendered != null) return rendered;
  }
  return null;
}

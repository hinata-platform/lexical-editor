/// A document back into markdown text.
library;

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';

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

  final children = element.children.toList();
  final continues = _Continues(children);

  for (var position = 0; position < children.length; position++) {
    final child = children[position];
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
    // An empty run writes nothing; as code it would write a pair of
    // backticks that read back as text.
    if (raw.isEmpty) continue;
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
          (!holdsMarker && !continues(position, marker.format)),
    );
    if (mismatch >= 0) closeFrom(mismatch);

    final text = isCode
        ? _codeSpan(raw, transformers)
        : _escapeBrackets(
            raw.replaceAllMapped(_markup, (match) => '\\${match[0]}'),
            child,
            element,
          );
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
      (marker) => !continues(position, marker.format),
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

/// Whether text after the child at a position of its element still carries
/// a format and can hold the marker, looking past whitespace-only runs that
/// carry it too.
///
/// Mirrors upstream's `$continuesTag`: a marker cannot close on whitespace,
/// so it either closes before the space or stays open across it to the text
/// that needs it. Each answer is remembered for every run walked to reach
/// it, so a long stretch of whitespace runs is walked once (meta/lexical#9420
/// keeps this linear).
class _Continues {
  _Continues(this.children);

  final List<LexicalNode> children;
  final Map<TextFormat, Map<int, bool>> _answers = {};

  bool call(int position, TextFormat format) {
    final known = _answers.putIfAbsent(format, () => {});
    final walked = <int>[];
    var result = false;
    for (var index = position; ; index++) {
      final remembered = known[index];
      if (remembered != null) {
        result = remembered;
        break;
      }
      walked.add(index);
      final next = index + 1 < children.length ? children[index + 1] : null;
      if (next is! TextNode || !next.hasFormat(format)) break;
      final text = next.getTextContent();
      if (text.trim().isNotEmpty) {
        result = true;
        break;
      }
      // Markdown import matches a marker within one line.
      if (text.contains('\n')) break;
    }
    for (final index in walked) {
      known[index] = result;
    }
    return result;
  }
}

/// [text] as a code span.
///
/// Upstream's `getCodeSpanDelimiter` (meta/lexical#9488): the fence is one
/// backtick longer than the longest run of them in the code, and the code is
/// padded with a space on each side when it holds a backtick or when a reader
/// would otherwise strip the space at each of its ends — but not when it is
/// only spaces, which a reader keeps as they are.
///
/// A code rule with a tag that is not made of backticks keeps its own tag.
String _codeSpan(String text, MarkdownTransformers transformers) {
  final rule = transformers.textFormats.firstWhere(
    (transformer) => transformer.format == TextFormat.code,
    orElse: () => const TextFormatTransformer(
      tag: '`',
      format: TextFormat.code,
      literal: true,
    ),
  );
  if (rule.tag.isEmpty || rule.tag.split('').any((c) => c != '`')) {
    return '${rule.tag}$text${rule.tag}';
  }
  var longest = 0;
  for (final run in RegExp('`+').allMatches(text)) {
    final length = run.end - run.start;
    if (length > longest) longest = length;
  }
  final fence = '`' * (longest + 1);
  final pad =
      text.isEmpty ||
      text.contains('`') ||
      (RegExp(r'^\s').hasMatch(text) &&
          RegExp(r'\s$').hasMatch(text) &&
          RegExp('[^ ]').hasMatch(text));
  return pad ? '$fence $text $fence' : '$fence$text$fence';
}

/// Stands for exported text after a node that is not known to be text — a
/// decorator, say — where a `]` could be followed by anything.
const String _unknown = '\u0002';

/// The first character exported after [node] in its element, as far as a
/// bracket in [node] is concerned: the next text, `[` for a link, the end of
/// the block as nothing, and [_unknown] for anything else.
String _nextChar(TextNode node) {
  final next = node.getNextSibling();
  if (next == null) return '';
  if (next is TextNode) {
    final text = next.getTextContent();
    return text.isEmpty ? _nextChar(next) : text[0];
  }
  if (next is LineBreakNode) return '\n';
  if (next is LinkNode) return '[';
  return _unknown;
}

/// Whether [node] starts a line of its block, where a `[` may open a link
/// reference definition or a task marker.
bool _startsLine(TextNode node, ElementNode element) {
  if (element is LinkNode || element.isInline) return false;
  final previous = node.getPreviousSibling();
  return previous == null || previous is LineBreakNode;
}

/// [text] with the brackets escaped that would otherwise read as markup.
///
/// Upstream: meta/lexical#9481, meta/lexical#9600. A bracket is escaped only
/// where it would start a link, a link reference definition or a task item,
/// so `[1]` and `array[0]` go out as typed. The escape is a numeric
/// character reference rather than a backslash, as upstream writes it,
/// because a reference does not change the flanking of a marker beside it.
///
/// Inside a link label an unmatched bracket is escaped, and a matched pair
/// that would read as a link of its own.
///
/// Brackets are looked at within one text node, with the character that
/// follows it; upstream also follows a label across formatted runs.
String _escapeBrackets(String text, TextNode node, ElementNode element) {
  if (!text.contains('[') && !text.contains(']')) return text;
  final escaped = <int>{};
  final after = _nextChar(node);
  String next(int index) => index + 1 < text.length ? text[index + 1] : after;

  if (element is LinkNode) {
    final openers = <int>[];
    for (var index = 0; index < text.length; index++) {
      if (text[index] == '[') {
        openers.add(index);
      } else if (text[index] == ']') {
        if (openers.isEmpty) {
          escaped.add(index);
        } else {
          final opener = openers.removeLast();
          if (next(index) == '(' || next(index) == _unknown) {
            escaped
              ..add(opener)
              ..add(index);
          }
        }
      }
    }
    escaped.addAll(openers);
  } else {
    final atLineStart = _startsLine(node, element);
    var lineStart = atLineStart;
    var opener = -1;
    var openerAtLineStart = false;
    for (var index = 0; index < text.length; index++) {
      final character = text[index];
      if (character == ']') {
        final following = next(index);
        final distance = opener < 0 ? -1 : index - opener;
        final opensLine = opener >= 0 && openerAtLineStart;
        final isTaskMarker =
            distance == 1 ||
            (distance == 2 && RegExp(r'^[ xX]$').hasMatch(text[opener + 1]));
        if (following == '(' ||
            following == _unknown ||
            (opensLine && following == ':') ||
            (opensLine &&
                RegExp(r'^\s$').hasMatch(following) &&
                isTaskMarker)) {
          escaped.add(index);
        }
      } else if (character == '[') {
        opener = index;
        openerAtLineStart = lineStart;
      }
      if (character == '\n') {
        lineStart = true;
      } else if (character != ' ' && character != '\t') {
        lineStart = false;
      }
    }
  }

  if (escaped.isEmpty) return text;
  final buffer = StringBuffer();
  for (var index = 0; index < text.length; index++) {
    buffer.write(
      escaped.contains(index) ? '&#${text.codeUnitAt(index)};' : text[index],
    );
  }
  return buffer.toString();
}

/// What text has to escape to come back as itself: the format delimiters and
/// the backslash upstream escapes, and an `&` that would start a numeric
/// reference, which import decodes.
final RegExp _markup = RegExp(r'[*_`~\\]|&(?=#\d{1,7};|#[xX][\da-fA-F]{1,6};)');

String? _exportInlineNode(LexicalNode node, MarkdownTransformers transformers) {
  String exportChildren(ElementNode element) =>
      _exportInline(element, transformers);
  for (final transformer in transformers.textMatches) {
    final rendered = transformer.export(node, exportChildren);
    if (rendered != null) return rendered;
  }
  return null;
}

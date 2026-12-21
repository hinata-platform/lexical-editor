/// A document back into markdown text.
library;

import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';

import 'flanking.dart';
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
  final pieces = _Pieces();
  final open = <TextFormatTransformer>[];
  final children = element.children.toList();
  final continues = _Continues(children);

  /// Closes every marker from the top of the stack down to [index].
  void closeFrom(int index) {
    while (open.length > index) {
      pieces.add(_closer, open.removeLast().tag);
    }
  }

  for (var position = 0; position < children.length; position++) {
    final child = children[position];
    if (child is! TextNode) {
      closeFrom(0);
      final rendered = _exportInlineNode(child, transformers);
      if (rendered != null) {
        pieces.add(_raw, rendered);
      } else if (child is LineBreakNode) {
        pieces.add(_raw, '\n');
      } else if (child is ElementNode && child.isInline) {
        pieces.add(_raw, _exportInline(child, transformers));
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
      pieces.add(_text, text);
      continue;
    }

    final body = isCode ? text : text.trim();
    final leading = isCode ? '' : text.substring(0, text.indexOf(body));
    final trailing = isCode ? '' : text.substring(leading.length + body.length);
    pieces.add(_text, leading);
    if (holdsMarker) {
      for (final marker in wanted) {
        if (open.contains(marker)) continue;
        pieces.add(_opener, marker.tag);
        open.add(marker);
      }
    }
    // A code span is literal: a character reference in it would show as is.
    pieces.add(isCode ? _raw : _text, body);
    // A marker this run carries closes here unless text after it, past any
    // whitespace that carries it too, needs it open.
    final ending = open.indexWhere(
      (marker) => !continues(position, marker.format),
    );
    if (ending >= 0) closeFrom(ending);
    pieces.add(_text, trailing);
  }

  closeFrom(0);
  return pieces.join();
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

// What a piece of exported inline markdown is. A character reference can
// stand in for a character of text; raw output, such as a code span, a line
// break or what a rule writes, is syntax a reference could break; openers and
// closers are format markers.
const int _text = 0;
const int _raw = 1;
const int _opener = 2;
const int _closer = 3;

bool _isMarker(int? kind) => kind == _opener || kind == _closer;

/// Exported inline markdown with the format markers kept apart from the
/// text until [join] can see the characters on both sides of each delimiter
/// run. Upstream: `MarkdownPieces` (meta/lexical#9430, meta/lexical#9735).
class _Pieces {
  final List<int> kinds = [];
  final List<String> values = [];

  /// Adds [value] as a piece of [kind]. Adjacent text, and adjacent raw
  /// output, is merged, so that each run of markers sits between the pieces
  /// whose characters a reader sees beside it.
  void add(int kind, String value) {
    if (value.isEmpty) return;
    if (kinds.isNotEmpty && kinds.last == kind && !_isMarker(kind)) {
      values.last += value;
    } else {
      kinds.add(kind);
      values.add(value);
    }
  }

  /// Joins the pieces into markdown.
  ///
  /// A delimiter run between a letter and punctuation can only open or close
  /// on the punctuation side (CommonMark flanking), so plain `a` before a
  /// bold `.` cannot go out as `a**.**`. The letter beside such a run goes
  /// out as a numeric reference instead, whose `&` or `;` is punctuation:
  /// `&#97;**.**`.
  String join() {
    final text = values.join();
    if (kinds.every((kind) => kind == _text)) return text;
    final (encodeStart, encodeEnd) = _decideReferences(kinds, values);
    // The code units of `text` that go out as references.
    final isReference = List<bool>.filled(text.length, false);
    var base = 0;
    for (var index = 0; index < kinds.length; index++) {
      final value = values[index];
      final start = encodeStart[index] ? characterAt(value, 0)!.length : 0;
      var end = value.length;
      if (encodeEnd[index] && end > start) {
        end -= characterBefore(value, end)!.length;
      }
      // A backslash left unescaped would escape the reference, marker or raw
      // punctuation written after it.
      final following = index + 1 < kinds.length ? kinds[index + 1] : null;
      if (kinds[index] == _text &&
          (_isMarker(following) ||
              (following == _raw && _escapable.hasMatch(values[index + 1]))) &&
          end > start &&
          _isEscapedAt(value, end)) {
        end--;
      }
      isReference.fillRange(base, base + start, true);
      isReference.fillRange(base + end, base + value.length, true);
      base += value.length;
    }
    final markdown = StringBuffer();
    var from = 0;
    for (
      var at = isReference.indexOf(true, from);
      at != -1;
      at = isReference.indexOf(true, from)
    ) {
      final character = characterAt(text, at)!;
      markdown
        ..write(text.substring(from, at))
        ..write(toCharacterReference(character));
      from = at + character.length;
    }
    markdown.write(text.substring(from));
    return markdown.toString();
  }
}

// What a backslash before it escapes: ASCII punctuation or a line ending.
final RegExp _escapable = RegExp(r'^[!-/:-@[-`{-~\n\r]');

/// Whether the character at [index] is escaped by a backslash.
bool _isEscapedAt(String text, int index) {
  var count = 0;
  for (var i = index - 1; i >= 0 && text.codeUnitAt(i) == 0x5c; i--) {
    count++;
  }
  return count.isOdd;
}

// Characters that a reference does not stand in for everywhere: CommonMark
// readers and HTML decode references to control characters, unpaired
// surrogates and noncharacters as U+FFFD (or remap them).
final RegExp _unreferenceable = RegExp(
  r'^[\p{Cc}\p{Cs}\p{Noncharacter_Code_Point}]$',
  unicode: true,
);

/// Whether a character reference can stand in for [character] beside a
/// marker.
bool _isReferenceable(String? character) {
  // Of a variation selector after the character it varies, the reference is
  // to the selector.
  var target = character;
  if (target != null &&
      target.length > 1 &&
      isVariationSelector(target[target.length - 1])) {
    target = target[target.length - 1];
  }
  return target != null &&
      isLetterForSomeReader(target) &&
      !_unreferenceable.hasMatch(target);
}

/// Adjacent markers between the pieces at `before` and `after`: whether the
/// first delimiter run opens a format, the marker character after it within
/// the markers (if any), whether the last delimiter run closes a format, and
/// the marker character before it.
typedef _MarkerRun = ({
  int before,
  int after,
  bool opens,
  String? afterFirst,
  bool closes,
  String? beforeLast,
});

/// Walks the delimiter run at the edge of the markers from [from] to [to],
/// forward when [step] is 1 and backward when it is -1. Returns whether a
/// marker of [kind] is part of that run, and the character past it within
/// the markers, if any.
(bool, String?) _scanDelimiterRun(
  List<int> kinds,
  List<String> values,
  int from,
  int to,
  int step,
  int kind,
) {
  final edge = values[from];
  final delimiter = step == 1 ? edge[0] : edge[edge.length - 1];
  var hasKind = false;
  for (var i = from; i != to + step; i += step) {
    final value = values[i];
    for (
      var c = step == 1 ? 0 : value.length - 1;
      c >= 0 && c < value.length;
      c += step
    ) {
      if (value[c] != delimiter) return (hasKind, value[c]);
      hasKind = hasKind || kinds[i] == kind;
    }
  }
  return (hasKind, null);
}

/// Marks the text pieces whose first (in the first list) or last character
/// has to go out as a reference for the marker run beside it to open or
/// close. Upstream's `decideReferences`.
(List<bool>, List<bool>) _decideReferences(
  List<int> kinds,
  List<String> values,
) {
  final count = kinds.length;
  final encodeStart = List<bool>.filled(count, false);
  final encodeEnd = List<bool>.filled(count, false);
  final runs = <_MarkerRun>[];
  // The run that follows and the run that precedes each piece, or -1.
  final runAfter = List<int>.filled(count, -1);
  final runBefore = List<int>.filled(count, -1);
  for (var start = 0; start < count; start++) {
    if (!_isMarker(kinds[start])) continue;
    var end = start;
    while (end + 1 < count && _isMarker(kinds[end + 1])) {
      end++;
    }
    if (start > 0) runAfter[start - 1] = runs.length;
    if (end + 1 < count) runBefore[end + 1] = runs.length;
    // Markers of one character form one delimiter run, and only the first
    // and the last delimiter run touch text.
    final (opens, afterFirst) = _scanDelimiterRun(
      kinds,
      values,
      start,
      end,
      1,
      _opener,
    );
    final (closes, beforeLast) = _scanDelimiterRun(
      kinds,
      values,
      end,
      start,
      -1,
      _closer,
    );
    runs.add((
      before: start - 1,
      after: end + 1,
      opens: opens,
      afterFirst: afterFirst,
      closes: closes,
      beforeLast: beforeLast,
    ));
    start = end;
  }

  String firstChar(int index) => characterAt(values[index], 0)!;
  bool isLoneSelector(int index) =>
      values[index].length == 1 && isVariationSelector(values[index]);
  // A one-character piece written as a reference reads as punctuation at
  // both ends: `&#97;`.
  bool isOneCharacter(int index) =>
      firstChar(index).length == values[index].length;
  bool isEncoded(int index) =>
      (encodeStart[index] || encodeEnd[index]) && isOneCharacter(index);
  String? startChar(int index) => index >= count
      ? null
      : encodeStart[index] || isEncoded(index)
      ? '&'
      : firstChar(index);
  // A piece of a character and a variation selector whose first character
  // goes out as a reference: the selector then varies the reference's `;`.
  bool isVariedByStart(int index) =>
      encodeStart[index] &&
      values[index].length == firstChar(index).length + 1 &&
      isVariationSelector(values[index][values[index].length - 1]);
  late final String? Function(int) endChar;
  // A variation selector that starts a piece varies what ends the piece
  // before it.
  String lastChar(int index) => flankingBefore(
    values[index],
    values[index].length,
    index > 0 && isLoneSelector(index)
        ? isLoneSelector(index - 1) && !isEncoded(index - 1)
              ? values[index - 1]
              : endChar(index - 1)
        : null,
  )!;
  endChar = (index) => index < 0
      ? null
      : encodeEnd[index] || isEncoded(index)
      ? ';'
      : isVariedByStart(index)
      ? flankingBefore(values[index][values[index].length - 1], 1, ';')
      : lastChar(index);
  // Whether the last (or first) character of the piece at [index] can go
  // out as a reference.
  bool canReference(int index, bool atEnd) =>
      index >= 0 &&
      index < count &&
      kinds[index] == _text &&
      _isReferenceable(atEnd ? endChar(index) : startChar(index));

  // Writing a one-character piece as a reference makes its other edge
  // punctuation too. That can stop the delimiter run touching that edge from
  // flanking unless the piece past it is written as a reference as well, and
  // so on along a chain of one-character pieces. Where the chain ends at
  // something that cannot be, the first reference is not written. Each
  // piece's answer is remembered for each direction: 0 while unknown, 1 when
  // it spreads and 2 when it is blocked.
  final spreads = [List<int>.filled(count, 0), List<int>.filled(count, 0)];
  bool canSpread(int index, bool leftward) {
    final known = spreads[leftward ? 1 : 0];
    final visited = <int>[];
    var result = true;
    for (var piece = index; ;) {
      if (known[piece] != 0) {
        result = known[piece] == 1;
        break;
      }
      visited.add(piece);
      final runIndex = (leftward ? runBefore : runAfter)[piece];
      if (runIndex == -1) break;
      final run = runs[runIndex];
      final next = leftward ? run.before : run.after;
      // Only a run of a single delimiter character touches both pieces.
      if (!(leftward
              ? run.opens && run.afterFirst == null
              : run.closes && run.beforeLast == null) ||
          isPortablyFlankedBy(
            leftward ? '&' : ';',
            leftward ? endChar(next) : startChar(next),
            leftward,
          )) {
        break;
      }
      if (!canReference(next, leftward)) {
        result = false;
        break;
      }
      if (!isOneCharacter(next)) break;
      piece = next;
    }
    for (final piece in visited) {
      known[piece] = result ? 1 : 2;
    }
    return result;
  }

  // Whether a reference beside the run, before it when [opening] and after
  // it otherwise, lets its first delimiter run open (or its last close)
  // where it could not, and whether that reference can be written.
  bool isHelpedBy(_MarkerRun run, bool opening) {
    final piece = opening ? run.before : run.after;
    if (!(opening ? run.opens : run.closes) || !canReference(piece, opening)) {
      return false;
    }
    final marker = opening
        ? values[run.before + 1][0]
        : values[run.after - 1][values[run.after - 1].length - 1];
    final previous = !opening && run.beforeLast != null
        ? run.beforeLast
        : endChar(run.before);
    final next = opening && run.afterFirst != null
        ? run.afterFirst
        : startChar(run.after);
    bool side(EmphasisSides sides) => opening ? sides.canOpen : sides.canClose;
    return !side(portableEmphasisSides(marker, previous, next)) &&
        side(
          portableEmphasisSides(
            marker,
            opening ? ';' : previous,
            opening ? next : '&',
          ),
        ) &&
        (!isOneCharacter(piece) || canSpread(piece, opening));
  }

  // Text does not escape every marker character, and one right beside a
  // marker of the same character would join its delimiter run, so it goes
  // out as a reference.
  for (var i = 0; i < count; i++) {
    if (kinds[i] != _text) continue;
    final value = values[i];
    final last = value[value.length - 1];
    if (i + 1 < count &&
        _isMarker(kinds[i + 1]) &&
        ((last == values[i + 1][0] && !_isEscapedAt(value, value.length - 1)) ||
            // A reader of CJK-friendly strikethrough reads a selector before
            // `~` as a letter, but reads its reference as every reader does.
            (kinds[i + 1] == _closer &&
                values[i + 1][0] == '~' &&
                isVariationSelector(last)))) {
      encodeEnd[i] = true;
    }
    if (i > 0 &&
        _isMarker(kinds[i - 1]) &&
        value[0] == values[i - 1][values[i - 1].length - 1]) {
      encodeStart[i] = true;
    }
  }

  // Writing a one-character piece as a reference changes what the run on its
  // other side sees, so that run is decided again. Each piece changes at
  // most twice, so this stays linear.
  final pending = [for (var index = 0; index < runs.length; index++) index];
  while (pending.isNotEmpty) {
    final index = pending.removeLast();
    final run = runs[index];
    if (isHelpedBy(run, true)) {
      encodeEnd[run.before] = true;
      if (isEncoded(run.before) && runBefore[run.before] != -1) {
        pending.add(runBefore[run.before]);
      }
    }
    if (isHelpedBy(run, false)) {
      encodeStart[run.after] = true;
      // An opener that sees the same character, of a run that both closes
      // and opens, may now need its own reference.
      if (run.opens && run.afterFirst == null) pending.add(index);
      if ((isEncoded(run.after) || isVariedByStart(run.after)) &&
          runAfter[run.after] != -1) {
        pending.add(runAfter[run.after]);
      }
    }
  }
  return (encodeStart, encodeEnd);
}

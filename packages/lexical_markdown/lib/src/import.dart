/// Markdown text into a document.
library;

import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';

import 'flanking.dart';
import 'transformers.dart';

/// Replaces the document with [markdown].
///
/// Parsing is **line-based** for blocks and recursive for inline content,
/// which is the shape that keeps the two independent: a rule that recognizes
/// a heading never has to know what bold looks like.
///
/// Fenced code is handled ahead of the line rules because it is the one
/// construct that spans lines and whose contents must not be parsed at all —
/// a `*` inside code is an asterisk.
///
/// Must be called inside an update.
void $convertFromMarkdown(
  String markdown, {
  MarkdownTransformers transformers = const MarkdownTransformers(),
}) {
  final root = $getRoot()..clear();
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');

  var index = 0;
  while (index < lines.length) {
    final line = lines[index];

    final fence = _fenceOpen.firstMatch(line);
    // CommonMark: the info string of a backtick fence holds no backtick, so
    // ```` ```a``` ```` is a code span in a paragraph, not a fence that would
    // swallow the rest of the document.
    if (fence != null && !fence.group(4)!.contains('`')) {
      index = _appendCodeBlock(root, lines, index, fence);
      continue;
    }

    if (line.trim().isEmpty) {
      index++;
      continue;
    }

    _appendLine(root, line, transformers);
    index++;
  }

  if (root.isEmpty) root.append($createParagraphNode());
}

/// Parses [markdown] as **inline** content: text, formats, links, images.
///
/// The piece an [ElementTransformer] needs when the text it has to parse is
/// not the last captured group — a table row, where every cell is its own
/// inline run and the rule alone knows where the boundaries are.
///
/// Block constructs are not recognized: a `# ` here is a literal hash.
///
/// Must be called inside an update, since it creates nodes.
List<LexicalNode> $parseMarkdownInline(
  String markdown, {
  MarkdownTransformers transformers = const MarkdownTransformers(),
}) => _parseLine(markdown, 0, transformers);

/// An opening code fence: its indentation, the run of backticks, the
/// language (the first word of the info string) and whatever follows it.
///
/// Upstream's `CODE_START_REGEX`, with the language characters this port has
/// always accepted (`c++`).
final RegExp _fenceOpen = RegExp(r'^([ \t]*)(`{3,})([\w+-]+)?(.*)$');

/// Reads the code block whose opening fence is `lines[start]`, appends it to
/// [root] and returns the index of the first line after it.
///
/// Upstream: meta/lexical#9055. Only the first word of the info string is the
/// language; the rest of it (```` ```js title="x" ````) is metadata, kept in
/// the node's state so it goes back out, and never content. A fence closes
/// only at a fence of at least its own length, so a block can show a shorter
/// one. The fence's indentation is removed from each content line, as
/// CommonMark asks.
int _appendCodeBlock(
  ElementNode root,
  List<String> lines,
  int start,
  RegExpMatch open,
) {
  final indent = open.group(1)!.length;
  final fence = open.group(2)!;
  final language = open.group(3);
  final rest = open.group(4)!;
  final close = RegExp('^[ \\t]*`{${fence.length},}[ \\t]*\$');

  var end = start + 1;
  while (end < lines.length && !close.hasMatch(lines[end])) {
    end++;
  }
  final closed = end < lines.length;

  final body = [
    for (var i = start + 1; i < end; i++) _stripIndent(lines[i], indent),
  ];
  // With a language, the rest of a closed fence's line is metadata. With
  // none, or on a fence nothing closes, upstream keeps it as the first line
  // of content, less the one space that separates it from the fence.
  var meta = '';
  final remainder = rest.startsWith(' ') || rest.startsWith('\t')
      ? rest.substring(1)
      : rest;
  if (language != null && closed) {
    meta = rest.trim();
  } else if (remainder.trim().isNotEmpty) {
    body.insert(0, remainder);
  }

  final code = $createCodeNode(language);
  if (meta.isNotEmpty) code.nodeState[codeMetaStateKey] = meta;
  if (fence != '```') code.nodeState[codeFenceStateKey] = fence;
  code.appendAll(_rawTextNodes(body.join('\n')));
  root.append(code);
  return closed ? end + 1 : end;
}

/// The node-state key under which upstream keeps the info string after a
/// fence's language.
const String codeMetaStateKey = 'mdCodeMeta';

/// The node-state key under which upstream keeps a fence longer than three
/// backticks.
const String codeFenceStateKey = 'mdCodeFence';

/// [line] with up to [indent] leading spaces or tabs removed.
String _stripIndent(String line, int indent) {
  var index = 0;
  while (index < indent &&
      index < line.length &&
      (line[index] == ' ' || line[index] == '\t')) {
    index++;
  }
  return line.substring(index);
}

/// [text] as the nodes a code block holds: a text node per run, a
/// `LineBreakNode` per line feed and a `TabNode` per tab.
///
/// Upstream: meta/lexical#9911. It is the shape the editor itself writes in a
/// code block, and the only one that keeps a line feed out of a text node.
List<LexicalNode> _rawTextNodes(String text) {
  final nodes = <LexicalNode>[];
  final run = StringBuffer();
  void flush() {
    if (run.isEmpty) return;
    nodes.add($createTextNode(run.toString()));
    run.clear();
  }

  for (final unit in text.split('')) {
    switch (unit) {
      case '\n':
        flush();
        nodes.add($createLineBreakNode());
      case '\t':
        flush();
        nodes.add($createTabNode());
      default:
        run.write(unit);
    }
  }
  flush();
  return nodes;
}

void _appendLine(
  ElementNode root,
  String line,
  MarkdownTransformers transformers,
) {
  for (final transformer in transformers.elements) {
    final match = transformer.regExp.firstMatch(line);
    if (match == null) continue;
    final block = $createParagraphNode();
    root.append(block);
    // The rule reads the captured content itself, so it decides which group
    // carries text and which carries structure.
    final children = _parseLine(
      match.groupCount >= 1 ? (match.group(match.groupCount) ?? '') : line,
      0,
      transformers,
    );
    transformer.replace(block, children, match);
    return;
  }

  final paragraph = $createParagraphNode();
  root.append(paragraph);
  paragraph.appendAll(_parseLine(line, 0, transformers));
}

/// Parses [text], a line or the part of one a rule captured, as inline
/// markdown.
///
/// Markdown written by earlier versions of this package put the whitespace
/// at the edge of a format inside its markers, `**Hallo **Welt`, and wrote
/// a marker between a letter and punctuation as is, `**Ende.**Weiter`. A
/// CommonMark reader, and Lexical 0.54, reads those markers as text. Such a
/// line is read again with `*` and `~` paired as those versions paired
/// them, and that reading is kept when it leaves fewer of them unpaired.
/// Markdown written now pairs under CommonMark's rules and never needs it.
List<LexicalNode> _parseLine(
  String text,
  int format,
  MarkdownTransformers transformers, {
  int contentDepth = 0,
  String before = '',
  String after = '',
}) {
  final strict = _parseInline(
    text,
    format,
    transformers,
    contentDepth: contentDepth,
    before: before,
    after: after,
  );
  final left = _unpairedMarkers(strict);
  if (left == 0) return strict;
  final asBefore = _parseInline(
    text,
    format,
    transformers,
    contentDepth: contentDepth,
    before: before,
    after: after,
    legacy: true,
  );
  return _unpairedMarkers(asBefore) < left ? asBefore : strict;
}

/// How many `*` and `~` characters [nodes] hold as text outside code.
int _unpairedMarkers(List<LexicalNode> nodes) {
  var count = 0;
  void walk(LexicalNode node) {
    if (node is TextNode) {
      if (node.hasFormat(TextFormat.code)) return;
      for (final unit in node.getTextContent().codeUnits) {
        if (unit == 0x2a || unit == 0x7e) count++;
      }
    } else if (node is ElementNode) {
      node.children.forEach(walk);
    }
  }

  nodes.forEach(walk);
  return count;
}

/// The first [tag] that is not escaped or inside a code span, as earlier
/// versions of this package found an opening delimiter.
int _findOpenAsBefore(String text, String tag, bool Function(int) inSpan) {
  var index = text.indexOf(tag);
  while (index >= 0) {
    if (!_isEscaped(text, index) && !inSpan(index)) return index;
    index = text.indexOf(tag, index + 1);
  }
  return -1;
}

/// The first [tag] after [from] that ends its run of delimiter characters,
/// as earlier versions of this package found a closing delimiter.
int _findCloseAsBefore(
  String text,
  String tag,
  int from,
  bool Function(int) inSpan,
) {
  final character = tag.codeUnitAt(0);
  var index = text.indexOf(tag, from);
  while (index >= 0) {
    var runEnd = index;
    while (runEnd < text.length && text.codeUnitAt(runEnd) == character) {
      runEnd++;
    }
    if (index + tag.length == runEnd &&
        !_isEscaped(text, index) &&
        !inSpan(index)) {
      return index;
    }
    index = text.indexOf(tag, index + 1);
  }
  return -1;
}

/// How deep a rule's own content may itself be parsed as markdown.
///
/// A link inside a link label inside a link label is not a document anyone
/// writes; it is what a rule whose output re-matches its own pattern produces,
/// forever. Two levels is more than the constructs that exist need.
const int _maxContentDepth = 2;

/// Parses [text] into inline nodes, carrying [format] into everything it makes.
///
/// [contentDepth] counts only the recursion through
/// [TextMatchTransformer.parsesInlineContent] — the ordinary recursion into a
/// delimiter's body is unbounded on purpose, because it always consumes input
/// and therefore always terminates. The rest of the line after a hit is a
/// loop, not a call, so the stack grows with nesting, not with line length.
///
/// [before] and [after] are the characters around [text] in the line it was
/// cut from, empty at the edge of the line. Whether a delimiter run opens or
/// closes depends on its neighbours, and a cut must not change them.
List<LexicalNode> _parseInline(
  String text,
  int format,
  MarkdownTransformers transformers, {
  int contentDepth = 0,
  String before = '',
  String after = '',
  bool legacy = false,
}) {
  final result = <LexicalNode>[];
  // The rest of the line after a hit is parsed by the next turn of this loop
  // rather than by a call of its own, so a long line costs no stack.
  //
  // Code spans bind tighter than anything else inline: a `*` inside one is
  // an asterisk, and cannot close the emphasis it sits in. They are found
  // once for the line; `spanBase` is where the text still to parse starts in
  // the text they were found in.
  var spans = transformers.textFormats.any(_isCodeSpanRule)
      ? _scanCodeSpans(text)
      : const <_CodeSpan>[];
  var spanBase = 0;
  var firstSpan = 0;

  /// The span that holds [at], a position in the text the spans were found
  /// in, or -1.
  int spanAt(int at) {
    var low = firstSpan;
    var high = spans.length - 1;
    var found = -1;
    while (low <= high) {
      final middle = (low + high) >> 1;
      if (spans[middle].start <= at) {
        found = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return found >= 0 && at < spans[found].end ? found : -1;
  }

  bool inSpan(int index) => spanAt(index + spanBase) >= 0;

  /// Moves past the first [cut] characters of `text`.
  void advance(int cut) {
    final at = spanBase + cut;
    final holder = spanAt(at);
    text = text.substring(cut);
    if (holder >= 0 && spans[holder].start < at) {
      // A rule took text out of the middle of a span: the backticks after
      // it pair up anew.
      spans = _scanCodeSpans(text);
      spanBase = 0;
      firstSpan = 0;
    } else {
      spanBase = at;
      while (firstSpan < spans.length && spans[firstSpan].start < spanBase) {
        firstSpan++;
      }
    }
  }

  while (text.isNotEmpty) {
    var earliest = text.length;
    TextFormatTransformer? formatHit;
    // Where the content of the format hit starts and ends, and where the text
    // after its closing delimiter starts.
    var innerStart = -1;
    var innerEnd = -1;
    var afterEnd = -1;
    TextMatchTransformer? matchHit;
    RegExpMatch? matchResult;

    for (final transformer in transformers.textMatches) {
      final match = _firstUnescapedMatch(transformer.regExp, text);
      if (match == null || match.start >= earliest) continue;
      earliest = match.start;
      matchHit = transformer;
      matchResult = match;
      formatHit = null;
    }

    for (final transformer in transformers.textFormats) {
      if ((format & transformer.format.bit) != 0) continue;
      if (_isCodeSpanRule(transformer)) {
        if (firstSpan >= spans.length) continue;
        final span = spans[firstSpan];
        if (span.start - spanBase >= earliest) continue;
        earliest = span.start - spanBase;
        formatHit = transformer;
        innerStart = span.contentStart - spanBase;
        innerEnd = span.contentEnd - spanBase;
        afterEnd = span.end - spanBase;
        matchHit = null;
        matchResult = null;
        continue;
      }
      final pairsAsBefore = legacy && !transformer.tag.startsWith('_');
      final open = pairsAsBefore
          ? _findOpenAsBefore(text, transformer.tag, inSpan)
          : _findOpen(text, transformer.tag, inSpan, before, after);
      if (open < 0 || open >= earliest) continue;
      final close = pairsAsBefore
          ? _findCloseAsBefore(
              text,
              transformer.tag,
              open + transformer.tag.length,
              inSpan,
            )
          : _findClose(
              text,
              transformer.tag,
              open + transformer.tag.length,
              inSpan,
              before,
              after,
            );
      // An unpaired delimiter is a literal asterisk, not a parse error.
      if (close < 0 || close == open + transformer.tag.length) continue;
      earliest = open;
      formatHit = transformer;
      innerStart = open + transformer.tag.length;
      innerEnd = close;
      afterEnd = close + transformer.tag.length;
      matchHit = null;
      matchResult = null;
    }

    if (formatHit != null) {
      if (earliest > 0) {
        result.add(_text(text.substring(0, earliest), format));
      }
      final inner = text.substring(innerStart, innerEnd);
      if (formatHit.literal) {
        // A code span is the characters between the backticks, exactly.
        // Parsing emphasis in there invents formatting nobody wrote and
        // exports as markdown that no longer says the same thing.
        if (inner.isNotEmpty) {
          result.add(_text(inner, format | formatHit.format.bit));
        }
      } else {
        result.addAll(
          _parseInline(
            inner,
            format | formatHit.format.bit,
            transformers,
            contentDepth: contentDepth,
            before: _flankingEdge(text, innerStart, before),
            after: _charAfter(text, innerEnd, after),
            legacy: legacy,
          ),
        );
      }
      before = _flankingEdge(text, afterEnd, before);
      advance(afterEnd);
      continue;
    }

    if (matchHit != null && matchResult != null) {
      if (earliest > 0) {
        result.add(_text(text.substring(0, earliest), format));
      }
      final node = matchHit.replace(matchResult, format);
      if (node != null) {
        if (matchHit.parsesInlineContent &&
            node is ElementNode &&
            contentDepth < _maxContentDepth) {
          _parseContentOf(node, transformers, contentDepth + 1);
        }
        result.add(node);
      } else {
        result.add(_text(matchResult.group(0)!, format));
      }
      before = _flankingEdge(text, matchResult.end, before);
      advance(matchResult.end);
      continue;
    }

    result.add(_text(text, format));
    break;
  }
  return result;
}

/// Parses the text a rule put inside [element] as inline markdown.
///
/// Each text child is replaced by what its own content parses to. The child's
/// format is carried in rather than dropped: a link inside emphasis has that
/// emphasis on the label the rule made, and re-parsing it must add to that
/// rather than replace it.
void _parseContentOf(
  ElementNode element,
  MarkdownTransformers transformers,
  int contentDepth,
) {
  for (final child in element.children.toList()) {
    if (child is! TextNode) continue;
    final text = child.getTextContent();
    if (text.isEmpty) continue;

    // A label sits between brackets, which are punctuation to the runs at
    // its edges.
    final parsed = _parseLine(
      text,
      child.getFormat(),
      transformers,
      contentDepth: contentDepth,
      before: '[',
      after: ']',
    );
    // Nothing in it was markdown: keep the node the rule made, with its escapes
    // resolved, rather than swapping it for an identical one.
    if (parsed.length == 1 && parsed.single is TextNode) {
      final single = parsed.single as TextNode;
      final plain = single.getTextContent();
      if (plain != text) child.setTextContent(plain);
      // A label that is formatted as a whole, `[**b**](u)`, parses to one
      // node too, and its format is the part that changed.
      if (single.getFormat() != child.getFormat()) {
        child.setFormat(single.getFormat());
      }
      continue;
    }

    LexicalNode anchor = child;
    for (final node in parsed) {
      anchor.insertAfter(node);
      anchor = node;
    }
    child.remove();
  }
}

/// Whether the character at [index] is escaped by a backslash.
///
/// An odd number of backslashes escapes; an even number is that many literal
/// backslashes. `\*nicht kursiv\*` is text the author asked for verbatim, and
/// treating its asterisks as emphasis both loses the asterisks and leaves the
/// backslashes stranded in the document.
bool _isEscaped(String text, int index) {
  var count = 0;
  for (var i = index - 1; i >= 0 && text.codeUnitAt(i) == 0x5c; i--) {
    count++;
  }
  return count.isOdd;
}

/// The first match of [regExp] in [text] whose first character is not
/// escaped by a backslash.
///
/// Upstream: meta/lexical#9481. `\[x](y)` is the text `[x](y)`, not a
/// backslash and a link.
RegExpMatch? _firstUnescapedMatch(RegExp regExp, String text) {
  var from = 0;
  while (from <= text.length) {
    final matches = regExp.allMatches(text, from).iterator;
    if (!matches.moveNext()) return null;
    final match = matches.current;
    if (!_isEscaped(text, match.start)) return match;
    from = match.start + 1;
  }
  return null;
}

/// Finds the first delimiter [tag] that is not escaped, not inside a code
/// span, and in a run that can open emphasis.
int _findOpen(
  String text,
  String tag,
  bool Function(int) inSpan,
  String before,
  String after,
) {
  final character = tag.codeUnitAt(0);
  var index = text.indexOf(tag);
  while (index >= 0) {
    if (!_isEscaped(text, index) && !inSpan(index)) {
      final (start, end) = _runAround(text, index, character);
      if (_flanking(text, start, end, before, after).canOpen) return index;
      index = text.indexOf(tag, end);
      continue;
    }
    index = text.indexOf(tag, index + 1);
  }
  return -1;
}

/// Finds the delimiter that closes [tag] opened before [from].
///
/// Runs of the same character in between open and close emphasis of their
/// own, counted in characters as CommonMark pairs them: a closing run first
/// closes what opened most recently, two characters at a time where both
/// sides have them. The rest of the opening run is such an inner opener, so
/// `***bold and italic***` closes at the last two of the three, and
/// `*a **b***` closes at the last `*`.
int _findClose(
  String text,
  String tag,
  int from,
  bool Function(int) inSpan,
  String before,
  String after,
) {
  final character = tag.codeUnitAt(0);
  final openStart = _runAround(text, from - 1, character).$1;
  var index = from;
  while (index < text.length && text.codeUnitAt(index) == character) {
    index++;
  }
  final opener = _flanking(text, openStart, index, before, after);
  final own = (
    length: index - openStart,
    both: opener.canOpen && opener.canClose,
  );
  final inner = <({int left, int length, bool both})>[
    if (index > from)
      (left: index - from, length: index - openStart, both: own.both),
  ];
  while (index < text.length) {
    if (text.codeUnitAt(index) != character ||
        inSpan(index) ||
        _isEscaped(text, index)) {
      index++;
      continue;
    }
    var end = index;
    while (end < text.length && text.codeUnitAt(end) == character) {
      end++;
    }
    final run = _flanking(text, index, end, before, after);
    final closer = (length: end - index, both: run.canOpen && run.canClose);
    var left = end - index;
    if (run.canClose) {
      while (left > 0) {
        final match = inner.lastIndexWhere(
          (o) => _canPair((length: o.length, both: o.both), closer),
        );
        if (match < 0) break;
        // Openers between the closer and the one it pairs with stay text.
        inner.removeRange(match + 1, inner.length);
        final top = inner.last;
        final use = top.left >= 2 && left >= 2 ? 2 : 1;
        left -= use;
        if (top.left == use) {
          inner.removeLast();
        } else {
          inner.last = (
            left: top.left - use,
            length: top.length,
            both: top.both,
          );
        }
      }
      if (left >= tag.length && _canPair(own, closer)) {
        return index + (end - index - left);
      }
      if (run.canOpen && left > 0) {
        inner.add((left: left, length: end - index, both: closer.both));
      }
    } else if (run.canOpen) {
      inner.add((left: left, length: end - index, both: closer.both));
    }
    index = end;
  }
  return -1;
}

/// CommonMark's rule of three: when either run can both open and close, the
/// two pair only if their lengths do not add up to a multiple of three,
/// unless both are multiples of three themselves.
bool _canPair(
  ({int length, bool both}) opener,
  ({int length, bool both}) closer,
) =>
    !((opener.both || closer.both) &&
        (opener.length + closer.length) % 3 == 0 &&
        !(opener.length % 3 == 0 && closer.length % 3 == 0));

/// The run of [character] around [index]: an escaped first character is not
/// part of it.
(int, int) _runAround(String text, int index, int character) {
  var start = index;
  while (start > 0 &&
      text.codeUnitAt(start - 1) == character &&
      !_isEscaped(text, start - 1)) {
    start--;
  }
  var end = index;
  while (end < text.length && text.codeUnitAt(end) == character) {
    end++;
  }
  return (start, end);
}

/// Whether the delimiter run `text[start, end)` can open and close emphasis.
///
/// CommonMark's flanking rules, with its Unicode classes (meta/lexical#9430)
/// and the CJK-friendly amendment that Lexical 0.54 reads by default
/// (meta/lexical#9735): a run is left-flanking when what follows is not
/// whitespace and is either not punctuation or comes after whitespace or
/// punctuation, and right-flanking the other way round; beside CJK text a
/// run opens and closes as its writer meant. `*` and `~` open when
/// left-flanking and close when right-flanking; `_` in addition may not open
/// or close inside a word, so `snake_case_name` stays as typed.
({bool canOpen, bool canClose}) _flanking(
  String text,
  int start,
  int end,
  String before,
  String after,
) {
  final previous = _flankingEdge(text, start, before);
  final next = _charAfter(text, end, after);
  return emphasisSides(
    text[start],
    previous.isEmpty ? null : previous,
    next.isEmpty ? null : next,
  );
}

/// The character before [index] in [text] as flanking reads it — with the
/// character it varies when it is a variation selector — or [edge] at the
/// start.
String _flankingEdge(String text, int index, String edge) =>
    index <= 0 ? edge : flankingBefore(text, index, edge)!;

/// The character at [index] in [text], whole even when it is two code units,
/// or [edge] at the end.
String _charAfter(String text, int index, String edge) =>
    characterAt(text, index) ?? edge;

/// Whether [transformer] is the code-span rule, whose delimiters are runs of
/// backticks of any length rather than one fixed tag.
bool _isCodeSpanRule(TextFormatTransformer transformer) =>
    transformer.literal &&
    transformer.tag.isNotEmpty &&
    transformer.tag.split('').every((character) => character == '`');

/// A code span: where it starts and ends, and where its content does.
typedef _CodeSpan = ({int start, int end, int contentStart, int contentEnd});

/// The code spans of [text], by CommonMark's rule.
///
/// A span opens at a run of backticks that is not escaped and closes at the
/// next run of exactly the same length; a run with no such closer is
/// literal text. When the content both starts and ends with a space and is
/// not only spaces, one space is stripped from each end, which is how a span
/// holds a backtick at its edge: `` `` `a` `` ``.
List<_CodeSpan> _scanCodeSpans(String text) {
  final spans = <_CodeSpan>[];
  var index = 0;
  while (index < text.length) {
    if (text.codeUnitAt(index) != 0x60 || _isEscaped(text, index)) {
      index++;
      continue;
    }
    final length = _backtickRun(text, index);
    var close = index + length;
    var found = -1;
    while (close < text.length) {
      if (text.codeUnitAt(close) != 0x60) {
        close++;
        continue;
      }
      final run = _backtickRun(text, close);
      if (run == length) {
        found = close;
        break;
      }
      close += run;
    }
    if (found < 0) {
      index += length;
      continue;
    }
    var contentStart = index + length;
    var contentEnd = found;
    final content = text.substring(contentStart, contentEnd);
    if (content.length >= 2 &&
        content.startsWith(' ') &&
        content.endsWith(' ') &&
        content.trim().isNotEmpty) {
      contentStart++;
      contentEnd--;
    }
    spans.add((
      start: index,
      end: found + length,
      contentStart: contentStart,
      contentEnd: contentEnd,
    ));
    index = found + length;
  }
  return spans;
}

int _backtickRun(String text, int start) {
  var end = start;
  while (end < text.length && text.codeUnitAt(end) == 0x60) {
    end++;
  }
  return end - start;
}

/// [text] with its markdown escapes resolved, by upstream's rule: a backslash
/// before ASCII punctuation is that character, and `&#NN;` or `&#xHH;` is the
/// code point it names. `Hilfe \& FAQ` is the text `Hilfe & FAQ`; keeping the backslash
/// shows the reader markup that was never meant to be seen.
///
/// Called on each run once its delimiters are matched, so an escaped `\*`
/// has already been refused as a delimiter by the time it becomes a `*`.
String unescapeMarkdown(String text) {
  if (!text.contains('\\') && !text.contains('&#')) return text;
  // One pass, as CommonMark reads it: `\&#38;` is an escaped ampersand and
  // then `#38;`. Upstream's two passes in a row decode the reference the
  // escape uncovered.
  return text.replaceAllMapped(_escapeOrReference, (match) {
    final escaped = match.group(1);
    if (escaped != null) return escaped;
    final decimal = match.group(2);
    final codePoint = decimal != null
        ? int.parse(decimal)
        : int.parse(match.group(3)!, radix: 16);
    // NUL, lone surrogates and anything past U+10FFFF are not text;
    // CommonMark asks for U+FFFD in their place.
    final invalid =
        codePoint == 0 ||
        codePoint > 0x10ffff ||
        (codePoint >= 0xd800 && codePoint <= 0xdfff);
    return invalid ? '\ufffd' : String.fromCharCode(codePoint);
  });
}

/// A backslash escape, or a decimal or hexadecimal character reference.
///
/// Upstream: meta/lexical#9481 reads both kinds of reference in one pass.
final RegExp _escapeOrReference = RegExp(
  r'\\([!-/:-@[-`{-~])|&#(?:(\d{1,7})|[xX]([\da-fA-F]{1,6}));',
);

TextNode _text(String text, int format) {
  // A code span is the characters between the backticks, escapes included —
  // CommonMark reads `\*` there as two characters.
  final node = $createTextNode(
    (format & TextFormat.code.bit) != 0 ? text : unescapeMarkdown(text),
  );
  if (format != 0) node.setFormat(format);
  return node;
}

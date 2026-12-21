/// The rules that make up ordinary markdown.
library;

import 'package:lexical_code/lexical_code.dart';
import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_link/lexical_link.dart';
import 'package:lexical_list/lexical_list.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';

import 'import.dart' show codeFenceStateKey, codeMetaStateKey, unescapeMarkdown;
import 'transformers.dart';

/// `# ` through `###### `.
final ElementTransformer headingTransformer = ElementTransformer(
  regExp: RegExp(r'^(#{1,6})\s+(.*)$'),
  replace: (block, children, match) {
    final level = match.group(1)!.length;
    block.replace(
      $createHeadingNode(HeadingTag.values[level - 1])..appendAll(children),
    );
  },
  export: (node, exportChildren) {
    if (node is! HeadingNode) return null;
    return '${'#' * node.tag.level} ${exportChildren(node)}';
  },
);

/// `---`, `***` and `___` on a line of their own.
///
/// All three spellings mean the same break, and all three have to be here: the
/// inline rules claim the other two otherwise — by the time a `***` line
/// reaches a block rule it has already become an empty emphasis run and a
/// stray asterisk. Matching the line before anything inline sees it is what
/// makes the spelling irrelevant, which is what CommonMark says it is.
///
/// Declared **before** [quoteTransformer] and the list rules for the same
/// reason a check list is declared before a bullet: `---` also matches nothing
/// else here, but `***` and `___` are ambiguous with emphasis and the earliest
/// rule wins.
final ElementTransformer horizontalRuleTransformer = ElementTransformer(
  regExp: RegExp(r'^\s{0,3}(?:-{3,}|\*{3,}|_{3,})\s*$'),
  replace: (block, children, match) {
    block.replace($createHorizontalRuleNode());
  },
  export: (node, exportChildren) => $isHorizontalRuleNode(node) ? '---' : null,
);

/// `> `.
final ElementTransformer quoteTransformer = ElementTransformer(
  regExp: RegExp(r'^>\s?(.*)$'),
  replace: (block, children, match) {
    block.replace($createQuoteNode()..appendAll(children));
  },
  export: (node, exportChildren) {
    if (node is! QuoteNode) return null;
    // Every line gets its own marker: a quote holding a line break would
    // otherwise export to something that reads back as a quote followed by a
    // paragraph.
    return exportChildren(node).split('\n').map((line) => '> $line').join('\n');
  },
);

/// `- [ ] ` and `- [x] `, tried before the plain bullet rule.
final ElementTransformer checkListTransformer = ElementTransformer(
  regExp: RegExp(r'^(\s*)[-*+]\s+\[([ xX])\]\s+(.*)$'),
  replace: (block, children, match) {
    final checked = match.group(2)!.toLowerCase() == 'x';
    _appendItem(
      block,
      children,
      match: match,
      listType: ListType.check,
      checked: checked,
    );
  },
  export: (node, exportChildren) {
    if (node is! ListItemNode) return null;
    final list = node.getParent();
    if (list is! ListNode || list.listType != ListType.check) return null;
    if (node.isNestedListHolder) return '';
    final mark = (node.checked ?? false) ? 'x' : ' ';
    return '${_indentOf(node)}- [$mark] '
        '${_escapeOrderedStart(exportChildren(node))}';
  },
);

/// `- `, `* ` and `+ `.
final ElementTransformer bulletListTransformer = ElementTransformer(
  regExp: RegExp(r'^(\s*)[-*+]\s+(.*)$'),
  replace: (block, children, match) =>
      _appendItem(block, children, match: match, listType: ListType.bullet),
  export: (node, exportChildren) {
    if (node is! ListItemNode) return null;
    final list = node.getParent();
    if (list is! ListNode || list.listType != ListType.bullet) return null;
    if (node.isNestedListHolder) return '';
    return '${_indentOf(node)}- ${_escapeOrderedStart(exportChildren(node))}';
  },
);

/// `1. `, `2. ` and so on.
final ElementTransformer orderedListTransformer = ElementTransformer(
  regExp: RegExp(r'^(\s*)(\d+)[.)]\s+(.*)$'),
  replace: (block, children, match) => _appendItem(
    block,
    children,
    match: match,
    listType: ListType.number,
    start: int.tryParse(match.group(2)!) ?? 1,
  ),
  export: (node, exportChildren) {
    if (node is! ListItemNode) return null;
    final list = node.getParent();
    if (list is! ListNode || list.listType != ListType.number) return null;
    if (node.isNestedListHolder) return '';
    // Upstream's numbering: the list's start, counting the items that carry
    // text and not the ones that only hold a sublist.
    var number = list.start;
    for (
      var sibling = node.getPreviousSibling();
      sibling != null;
      sibling = sibling.getPreviousSibling()
    ) {
      if (sibling is ListItemNode && !sibling.isNestedListHolder) number++;
    }
    return '${_indentOf(node)}$number. ${exportChildren(node)}';
  },
);

/// A code block, exported as a fence. Import is handled before the line rules.
final ElementTransformer codeTransformer = ElementTransformer(
  // Never matches: a fence spans lines and is consumed by the importer
  // itself. The rule exists so that export stays declared in the same place
  // as every other block's.
  regExp: RegExp(r'^￿$'),
  replace: (block, children, match) {},
  export: (node, exportChildren) {
    if (node is! CodeNode) return null;
    // Upstream: meta/lexical#9055. The fence the block was read with, longer
    // than any fence the code holds; the info string's tail after the
    // language; and no blank line in an empty block.
    final text = node.getTextContent();
    var fence = (node.nodeState[codeFenceStateKey] as String?) ?? '```';
    if (text.contains(fence)) {
      final longest = RegExp('`{3,}')
          .allMatches(text)
          .map((run) => run.end - run.start)
          .reduce((a, b) => a > b ? a : b);
      fence = '`' * (longest + 1);
    }
    final language = node.language ?? '';
    final meta = language.isEmpty
        ? ''
        : (node.nodeState[codeMetaStateKey] as String?) ?? '';
    return '$fence$language${meta.isEmpty ? '' : ' $meta'}'
        '${text.isEmpty ? '' : '\n$text'}\n$fence';
  },
);

/// `[label](url)`, `[label](<url with spaces>)` and `[label](url "title")`.
///
/// The label is markdown in its own right — CommonMark reads
/// `[ein *kursiver* Link](url)` as a link holding emphasis — so it is parsed
/// rather than taken as characters.
///
/// Upstream: meta/lexical#9093, meta/lexical#9464. The pattern is upstream's:
/// a destination is either pointy (`<…>`, which may hold spaces) or raw,
/// where it may hold escapes and parentheses balanced up to three deep, as a
/// Wikipedia URL needs; a title comes in any of its three spellings. A label
/// may hold brackets balanced up to three deep but no unmatched one, so in
/// `[h[ello](u)` only `[ello](u)` is the link and `[h` stays text, with
/// whatever format is around it.
final TextMatchTransformer linkTransformer = TextMatchTransformer(
  regExp: RegExp(
    r'\[((?:\\[\s\S]|[^\[\]\\]'
    r'|\[(?:\\[\s\S]|[^\[\]\\]'
    r'|\[(?:\\[\s\S]|[^\[\]\\]'
    r'|\[(?:\\[\s\S]|[^\[\]\\])*\])*\])*\])+)\]'
    r'\(\s*(?:(?:<((?:\\[^\n\r]|[^<>\n\r\\])*)>'
    r'|((?!<)(?:\\[^\s]|\\(?=\s)'
    r'|\((?:\\[^\s]|[^\s()\\]|\((?:\\[^\s]|[^\s()\\]'
    r'|\((?:\\[^\s]|[^\s()\\])*\))*\))*\)|[^\s()\\])+))'
    r'(?:\s+(?:"((?:\\[\s\S]|[^"\\])*)"'
    "|'((?:\\\\[\\s\\S]|[^'\\\\])*)'"
    r'|\(((?:\\[\s\S]|[^()\\])*)\)))?\s*)?\)',
  ),
  parsesInlineContent: true,
  replace: (match, format) {
    // A destination and a title take backslash escapes like any text does.
    // Scheme validation happens where the link is made tappable, not here:
    // rewriting it would break the round trip, and a document is allowed to
    // contain a link this application will refuse to open.
    final url = unescapeMarkdown(match.group(2) ?? match.group(3) ?? '');
    final title = match.group(4) ?? match.group(5) ?? match.group(6);
    final link = $createLinkNode(
      url,
      title: title == null ? null : unescapeMarkdown(title),
    );
    final label = $createTextNode(match.group(1)!);
    if (format != 0) label.setFormat(format);
    return link..append(label);
  },
  export: (node, exportChildren) {
    if (node is! LinkNode) return null;
    final title = node.title;
    final suffix = title == null || title.isEmpty
        ? ''
        : ' "${_escapeLinkPart(title, RegExp(r'[\\"]'))}"';
    return '[${exportChildren(node)}](${_linkDestination(node.url)}$suffix)';
  },
);

/// [url] written so that it reads back as itself.
///
/// Upstream: meta/lexical#9464. A URL holding whitespace or a control
/// character, or none at all, goes in the pointy form, where `<`, `>` and a
/// backslash are syntax. Everywhere else it is written raw, where a
/// parenthesis would close it early, a backslash would start an escape, and a
/// `<` in first place would make it pointy.
String _linkDestination(String url) =>
    url.isEmpty || RegExp(r'[\s\x00-\x1f\x7f]').hasMatch(url)
    ? '<${_escapeLinkPart(url, RegExp(r'[\\<>]'))}>'
    : _escapeLinkPart(url, RegExp(r'[\\()]|^<'));

/// Upstream's `escapeLinkPart`: an `&` that would start a character
/// reference goes out as `&#38;`, every match of [syntax] and every backtick
/// get a backslash, and a line ending becomes a character reference.
String _escapeLinkPart(String value, RegExp syntax) => value
    .replaceAll(
      RegExp(r'&(?=#\d+;|#[Xx][\dA-Fa-f]+;|[A-Za-z][\dA-Za-z]*;)'),
      '&#38;',
    )
    .replaceAllMapped(syntax, (match) => '\\${match[0]}')
    .replaceAll('`', r'\`')
    .replaceAllMapped(
      RegExp(r'[\r\n]'),
      (match) => '&#${match[0]!.codeUnitAt(0)};',
    );

/// Bold, italic, strikethrough and inline code.
///
/// Ordered longest-delimiter-first: `**` has to be tried before `*`, or bold
/// parses as two empty italics.
const List<TextFormatTransformer> defaultTextFormatTransformers = [
  TextFormatTransformer(tag: '**', format: TextFormat.bold),
  TextFormatTransformer(tag: '__', format: TextFormat.bold),
  TextFormatTransformer(tag: '~~', format: TextFormat.strikethrough),
  TextFormatTransformer(tag: '*', format: TextFormat.italic),
  TextFormatTransformer(tag: '_', format: TextFormat.italic),
  TextFormatTransformer(tag: '`', format: TextFormat.code, literal: true),
];

/// Ordinary markdown: headings, quotes, lists, code, links and formatting.
///
/// The order of [MarkdownTransformers.elements] is the order they are tried
/// in, and it matters: a check-list item also matches the bullet rule, so it
/// has to come first.
MarkdownTransformers get defaultMarkdownTransformers => MarkdownTransformers(
  elements: [
    horizontalRuleTransformer,
    headingTransformer,
    quoteTransformer,
    codeTransformer,
    checkListTransformer,
    orderedListTransformer,
    bulletListTransformer,
  ],
  textFormats: defaultTextFormatTransformers,
  textMatches: [linkTransformer],
);

/// The levels the list lines read so far leave open: for each, the column a
/// line has to reach to nest under its last item.
///
/// Upstream: meta/lexical#8283. A sublist is measured against where the
/// content of the item above it begins, not against a fixed number of
/// spaces, which is what lets two items written at the same column stay
/// siblings (`- a\n    * b\n    * c`). The column is capped two past the
/// marker, because that is how this package wrote nested lists until now and
/// a document saved that way must keep its levels.
///
/// Reset whenever a list line follows anything but a list; a markdown import
/// is synchronous, so one list of columns serves every import.
final List<int> _openColumns = [];

/// Spaces per level on export: upstream's `LIST_INDENT_SIZE`.
const int _listIndentSize = 4;

/// The column the text after [whitespace] starts at, a tab expanded to the
/// next multiple of four as CommonMark does.
int _columnOf(String whitespace) {
  var column = 0;
  for (final unit in whitespace.codeUnits) {
    column += unit == 0x09 ? _listIndentSize - column % _listIndentSize : 1;
  }
  return column;
}

/// Appends an item to the list above, or starts a new one.
void _appendItem(
  ElementNode block,
  List<LexicalNode> children, {
  required RegExpMatch match,
  required ListType listType,
  bool? checked,
  int start = 1,
}) {
  final item = $createListItemNode(
    listType == ListType.check ? (checked ?? false) : null,
  )..appendAll(children);

  final previous = block.getPreviousSibling();
  if (previous is! ListNode) _openColumns.clear();

  // The level is the innermost open one whose column this line reaches.
  final markerIndent = match.group(1)!;
  final column = _columnOf(markerIndent);
  var level = 0;
  for (var i = _openColumns.length - 1; i >= 0; i--) {
    if (column >= _openColumns[i]) {
      level = i + 1;
      break;
    }
  }
  // The column this item's content starts at: after its bullet (a check
  // box is content), with the whitespace that follows it.
  final line = match.group(0)!;
  final marker = RegExp(r'^\s*(?:\d+[.)]|[-*+])[ \t]*').firstMatch(line)!;
  final content = _columnOf(marker.group(0)!.replaceAll(RegExp(r'[^\t]'), ' '));
  _openColumns
    ..length = level
    ..add(content < column + 2 ? content : column + 2);

  // Continuing the list above rather than starting a new one for every line
  // is what makes three bullets one list instead of three. An indented item
  // of another type belongs inside it too, in a sublist of its own type.
  if (previous is ListNode && (previous.listType == listType || level > 0)) {
    final container = _placeAtIndent(previous, item, level, listType, start);
    block.remove(preserveEmptyParent: true);
    // Numbering is derived from position, and import must produce a
    // well-formed document whether or not the numbering transform happens to
    // be registered on this editor. Every list on the path is renumbered, not
    // just the outer one: placing an item deeper also inserts the holder that
    // shifts the numbering of the list it was inserted into.
    for (LexicalNode? node = container; node != null; node = node.getParent()) {
      if (node is ListNode) renumberItems(node);
    }
    return;
  }
  _openColumns
    ..clear()
    ..add(content < column + 2 ? content : column + 2);
  block.replace($createListNode(listType, start)..append(item));
}

/// Puts [item] at nesting depth [indent] inside [list], and returns the list it
/// ended up in.
///
/// A nested list is a sibling of the item it sits under, held by an item of its
/// own — not a child of that item. Both shapes carry the same words, which is
/// why the wrong one survives casual inspection, but only this one matches what
/// Lexical itself writes, what `ListItemNode.isNestedListHolder` describes, and
/// what the indent of an item means. Anything reading structure rather than
/// text — an exporter, an outline, a document authored on another platform —
/// sees two different documents otherwise.
///
/// The list [item] lands in has its type: a sublist may change type the way
/// CommonMark lets it (`1. a` followed by an indented `- b`), and then gets a
/// holder of its own after the one above it, as upstream's
/// `$retypeNestedList` does.
///
/// The depth is carried by the items, never by the list element: an item's
/// `indent` is the nesting level of the list it belongs to.
ListNode _placeAtIndent(
  ListNode list,
  ListItemNode item,
  int indent,
  ListType listType,
  int start,
) {
  var container = list;
  var depth = 0;
  while (depth < indent) {
    final last = container.getLastChild();
    if (last is! ListItemNode) break;
    final isTarget = depth + 1 == indent;
    // A holder is an item whose only child is the nested list — so descending
    // looks at the first child, not the last.
    final nested = last.getFirstChild();
    if (nested is ListNode && (!isTarget || nested.listType == listType)) {
      container = nested;
      depth++;
      continue;
    }
    final fresh = isTarget
        ? $createListNode(listType, start)
        : $createListNode(container.listType);
    last.insertAfter(
      $createListItemNode()
        ..setIndent(depth)
        ..append(fresh),
    );
    container = fresh;
    depth++;
  }
  item.setIndent(depth);
  container.append(item);
  return container;
}

/// The indentation an item is exported with: four spaces per level, as
/// upstream writes it and as every CommonMark reader nests it — two spaces
/// are not enough under `1. `, whose content starts in the fourth column.
String _indentOf(ListItemNode item) {
  var depth = 0;
  var parent = item.getParent();
  while (parent != null) {
    if (parent is ListNode) depth++;
    parent = parent.getParent();
  }
  return ' ' * ((depth - 1) * _listIndentSize);
}

/// Item text that starts like an ordered list marker, with the dot escaped,
/// as upstream writes it: `- 1. Platz` reads as a bullet holding an ordered
/// list to a CommonMark reader.
String _escapeOrderedStart(String text) =>
    text.replaceFirstMapped(RegExp(r'^(\s{0,3}\d+)(\.\s)'), (match) {
      return '${match[1]}\\${match[2]}';
    });

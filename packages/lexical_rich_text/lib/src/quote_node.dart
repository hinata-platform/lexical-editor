/// Block quotes.
library;

import 'package:lexical_core/lexical_core.dart';

/// A block quote.
///
/// A quote holds inline content by default. A quote with [isShadowRoot] set
/// holds blocks instead, the way Lexical's `$createQuoteNode({shadowRoot:
/// true})` does; the flag goes over the wire as `"shadowRoot": true` and is
/// left out when it is false.
class QuoteNode extends ElementNode {
  /// Creates an empty quote.
  QuoteNode({bool shadowRoot = false}) : _shadowRoot = shadowRoot;

  bool _shadowRoot;

  @override
  String get type => 'quote';

  @override
  QuoteNode clone() => QuoteNode(shadowRoot: _shadowRoot);

  @override
  void afterCloneFrom(covariant QuoteNode prev) {
    super.afterCloneFrom(prev);
    _shadowRoot = prev._shadowRoot;
  }

  /// Whether this quote holds blocks rather than inline content.
  @override
  bool get isShadowRoot => getLatest<QuoteNode>()._shadowRoot;

  /// Makes this quote hold blocks, or inline content again.
  ///
  /// Existing children are not restructured.
  QuoteNode setIsShadowRoot(bool value) =>
      getWritable<QuoteNode>().._shadowRoot = value;

  @override
  Map<String, Object?> exportJson() => {
    ...super.exportJson(),
    if (_shadowRoot) 'shadowRoot': true,
  };

  @override
  void updateFromJson(Map<String, Object?> json) {
    super.updateFromJson(json);
    // Lexical only ever writes true or false here.
    _shadowRoot = json['shadowRoot'] == true;
  }

  @override
  bool collapseAtStart() {
    if (isShadowRoot) {
      // A quote that holds blocks dissolves and its blocks become siblings,
      // as upstream does, instead of being merged into one paragraph.
      for (final child in children.toList()) {
        insertBefore(child);
      }
      remove();
      return true;
    }
    // Backspace at the start of a quote un-quotes it. Without this a quote at
    // the top of a document cannot be undone with the keyboard at all: there
    // is nothing before it to delete, so the key does nothing.
    final paragraph = $createParagraphNode();
    $copyBlockFormatIndent(this, paragraph);
    replace(paragraph, includeChildren: true);
    paragraph.selectStart();
    return true;
  }

  @override
  ElementNode insertNewAfter({required bool isAtEnd}) {
    // Enter always leaves the quote, even from the middle of one — that is
    // what Lexical web does, and a document edited on both must behave the
    // same way on both. To continue a quote, press Shift-Enter, which is a
    // line break rather than a block split.
    // The paragraph keeps the quote's alignment: Enter at the end of a
    // centred quote carries on centred, as Lexical web does.
    final paragraph = $createParagraphNode()
      ..setDirection(getDirection())
      ..setFormat(getFormat());
    insertAfter(paragraph);
    return paragraph;
  }
}

/// Creates a quote, applying any registered node replacement.
QuoteNode $createQuoteNode({bool shadowRoot = false}) =>
    $applyNodeReplacement(QuoteNode(shadowRoot: shadowRoot));

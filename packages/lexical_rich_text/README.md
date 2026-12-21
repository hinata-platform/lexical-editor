![lexical-editor](https://raw.githubusercontent.com/hinata-platform/lexical-editor/main/doc/banner.jpg)

# lexical_rich_text

Heading and quote nodes for [`lexical_core`](https://pub.dev/packages/lexical_core).
Pure Dart, no Flutter dependency.

![Three heading levels, every text format, a centred line and a quote](https://raw.githubusercontent.com/hinata-platform/lexical-editor/main/doc/screenshots/rich_text.png)

*Open this in the [live demo](https://hinata.ahmadre.com/lexical-editor/?sample=richText).*

```yaml
dependencies:
  lexical_rich_text: ^1.0.0
```

```dart
final editor = LexicalEditor(nodes: richTextNodes);

editor.update(() {
  $getRoot()
    ..append($createHeadingNode(HeadingTag.h2)..append($createTextNode('Bericht')))
    ..append($createQuoteNode()..append($createTextNode('Zitiert')));
}, discrete: true);
```

`HeadingNode` carries a `tag` of `h1`…`h6`; `HeadingTag.level` gives the
numeric level for styling. `QuoteNode` has no fields of its own — only the
element base shape.

Wire-compatible with `@lexical/rich-text` 0.48 to 0.54.

## Licence

MIT. Derived from Lexical, © Meta Platforms, Inc., also MIT. See `NOTICE`.

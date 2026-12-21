![lexical-editor](https://raw.githubusercontent.com/hinata-platform/lexical-editor/main/doc/banner.jpg)

# lexical_hashtag

Hashtag nodes for [`lexical_core`](https://pub.dev/packages/lexical_core).
Pure Dart.

![Hashtags in a paragraph and their nodes in the JSON](https://raw.githubusercontent.com/hinata-platform/lexical-editor/main/doc/screenshots/hashtags.png)

*Open this in the [live demo](https://hinata.ahmadre.com/lexical-editor/?sample=hashtags&panel=json).*

```yaml
dependencies:
  lexical_hashtag: ^1.0.0
```

```dart
final editor = LexicalEditor(nodes: hashtagNodes);

editor.update(() {
  $getRoot().append(
    $createParagraphNode()..append($createHashtagNode('#flutter')),
  );
}, discrete: true);
```

```dart
final editor = LexicalEditor(nodes: hashtagNodes);
registerHashtag(editor);   // finds `#flutter` as it is typed
```

Detection is a pair of transforms and both directions matter: text that
becomes a tag turns into one, and a tag that stops looking like one — the `#`
deleted, a word typed onto the end — turns back into text. A `#` only counts
at the start of a word, so `a#b` and the fragment in a URL are left alone, and
so is anything inside a code block.

A hashtag is a `TextNode` subclass with no extra fields — only its type string
differs on the wire. That alone makes it non-mergeable with the text around it,
which is exactly what a tag needs: it stays one addressable run instead of
dissolving into the sentence on the next normalization pass.

Wire-compatible with `@lexical/hashtag` 0.48 to 0.54.

## Hover and tap

A hashtag is worth rendering only if it leads somewhere. Pass its type to a
`LexicalInteraction` in `lexical_flutter` and hovering or tapping one reports
it, with its text and its bounds for anchoring a preview:

```dart
LexicalInteraction(
  types: const {'hashtag'},
  onTap: (hit) => search(hit.text),
)
```

## Licence

MIT. Derived from Lexical, © Meta Platforms, Inc., also MIT. See `NOTICE`.

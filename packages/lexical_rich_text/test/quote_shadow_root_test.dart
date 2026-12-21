import 'package:lexical_core/lexical_core.dart';
import 'package:lexical_rich_text/lexical_rich_text.dart';
import 'package:test/test.dart';

LexicalEditor _editor() => LexicalEditor(nodes: richTextNodes);

// Taken from the property corpus (`gen_property.mjs`), as written by real
// Lexical 0.54 for `$createQuoteNode({shadowRoot: true})` holding a paragraph.
const _shadowQuote = {
  'root': {
    'children': [
      {
        'children': [
          {
            'children': [
              {
                'detail': 0,
                'format': 0,
                'mode': 'normal',
                'style': '',
                'text': 'x',
                'type': 'text',
                'version': 1,
              },
            ],
            'direction': null,
            'format': '',
            'indent': 0,
            'textFormat': 0,
            'textStyle': '',
            'type': 'paragraph',
            'version': 1,
          },
        ],
        'direction': 'ltr',
        'format': '',
        'indent': 0,
        'shadowRoot': true,
        'type': 'quote',
        'version': 1,
      },
    ],
    'direction': null,
    'format': '',
    'indent': 0,
    'type': 'root',
    'version': 1,
  },
};

Map<String, Object?> _quoteJson(LexicalEditor editor) =>
    ((editor.editorState.toJson()['root']! as Map)['children']! as List).first
        as Map<String, Object?>;

void main() {
  test('a quote that holds blocks keeps its shadowRoot flag', () {
    final state = _editor().parseEditorState(_shadowQuote);
    expect(jsonFirstDifference(_shadowQuote, state.toJson()), isNull);
    state.read(() {
      final quote = $getRoot().getFirstChild()! as QuoteNode;
      expect(quote.isShadowRoot, isTrue);
      expect(quote.getFirstChild(), isA<ParagraphNode>());
    });
  });

  test('a plain quote writes no shadowRoot key', () {
    final editor = _editor();
    editor.update(() {
      $getRoot().append($createQuoteNode()..append($createTextNode('a')));
    }, discrete: true);
    expect(_quoteJson(editor).containsKey('shadowRoot'), isFalse);
    expect(
      editor.read(
        () => ($getRoot().getFirstChild()! as QuoteNode).isShadowRoot,
      ),
      isFalse,
    );
  });

  test('shadowRoot can be set and cleared', () {
    final editor = _editor();
    editor.update(() {
      $getRoot().append(
        $createQuoteNode(shadowRoot: true)
          ..append($createParagraphNode()..append($createTextNode('a'))),
      );
    }, discrete: true);
    expect(_quoteJson(editor)['shadowRoot'], isTrue);
    editor.update(() {
      ($getRoot().getFirstChild()! as QuoteNode).setIsShadowRoot(false);
    }, discrete: true);
    expect(_quoteJson(editor).containsKey('shadowRoot'), isFalse);
  });

  test('Backspace at the start of a block quote lifts its blocks out', () {
    // Upstream QuoteNode.collapseAtStart, 0.48 and 0.54: a shadow root quote
    // dissolves and its blocks become siblings instead of being merged into
    // one paragraph.
    final editor = _editor();
    editor.update(() {
      $getRoot().append(
        $createQuoteNode(shadowRoot: true)
          ..append($createParagraphNode()..append($createTextNode('a')))
          ..append($createParagraphNode()..append($createTextNode('b'))),
      );
    }, discrete: true);
    editor.update(() {
      ($getRoot().getFirstChild()! as QuoteNode).collapseAtStart();
    }, discrete: true);
    editor.read(() {
      final children = $getRoot().children.toList();
      expect(children.map((c) => c.type), ['paragraph', 'paragraph']);
      expect(children.map((c) => c.getTextContent()), ['a', 'b']);
    });
  });
}

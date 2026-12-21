// One document per package, so each part of the editor can be seen alone.
//
// The menu in the header loads them. Loading one is an ordinary update, so
// ⌘Z brings back whatever was there before. On the web `?sample=tables`
// opens the page on a sample, and `&panel=json` picks the tab beside it —
// which is how the screenshots in the READMEs are taken.
// material_ui and cupertino_ui need Flutter 3.47; this set supports 3.27.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';
import 'package:lexical_html/lexical_html.dart';
import 'package:lexical_markdown/lexical_markdown.dart';

import 'comments.dart';
import 'side_panel.dart';

/// The headings the menu groups the samples under.
enum SampleGroup {
  start('Start'),
  blocks('Blocks'),
  inline('Inline'),
  media('Media'),
  formats('Formats'),
  together('Together');

  const SampleGroup(this.label);

  /// The heading's text.
  final String label;
}

/// A document showing what one package does.
enum Sample {
  overview('Everything', 'lexical_editor_flutter', SampleGroup.start),
  richText('Headings and quotes', 'lexical_rich_text', SampleGroup.blocks),
  lists('Lists', 'lexical_list', SampleGroup.blocks),
  tables('Tables', 'lexical_table', SampleGroup.blocks),
  code('Code', 'lexical_code', SampleGroup.blocks),
  columns('Columns', 'lexical_layout', SampleGroup.blocks),
  links('Links', 'lexical_link', SampleGroup.inline),
  hashtags('Hashtags', 'lexical_hashtag', SampleGroup.inline),
  mentions('Mentions', 'lexical_mention', SampleGroup.inline),
  comments(
    'Comments',
    'lexical_mark',
    SampleGroup.inline,
    panel: Panel.comments,
  ),
  images('Images', 'lexical_image', SampleGroup.media),
  embeds('Embeds', 'lexical_embed', SampleGroup.media),
  markdown('Markdown', 'lexical_markdown', SampleGroup.formats),
  html('HTML', 'lexical_html', SampleGroup.formats, panel: Panel.html),
  file('.lexical file', 'lexical_file', SampleGroup.formats, panel: Panel.file),
  json('JSON', 'lexical_core', SampleGroup.formats, panel: Panel.json),
  collab('Two editors, one document', 'lexical_collab', SampleGroup.together);

  const Sample(
    this.title,
    this.package,
    this.group, {
    this.panel = Panel.markdown,
  });

  /// The menu item's text.
  final String title;

  /// The package the sample is about, shown beside the title.
  final String package;

  /// The heading the menu puts it under.
  final SampleGroup group;

  /// The tab beside the editor that shows it best.
  final Panel panel;

  /// The sample called [name], as `?sample=` spells it, or `null`.
  static Sample? byName(String? name) =>
      Sample.values.where((sample) => sample.name == name).firstOrNull;
}

/// Replaces the document with [sample].
///
/// Must be called inside an update. [comments] receives the threads the
/// comments sample opens; [markdown] is the set the markdown sample is
/// imported with, so tables and images in it come back as themselves.
void $loadSample(
  Sample sample, {
  required CommentStore comments,
  required MarkdownTransformers markdown,
}) {
  if (sample == Sample.markdown) {
    // Imported, not built: this is what lexical_markdown is for.
    $convertFromMarkdown(_markdownSample, transformers: markdown);
    $getRoot().append($createParagraphNode());
    return;
  }
  final root = $getRoot()..clear();
  if (sample == Sample.html) {
    root.append(
      $createHeadingNode(HeadingTag.h1)..append($createTextNode('From HTML')),
    );
    root.appendAll($generateNodesFromHtml(_htmlSample));
    return;
  }
  final blocks = switch (sample) {
    Sample.overview => _overview(),
    Sample.collab => _collab(),
    Sample.richText => _richText(),
    Sample.lists => _lists(),
    Sample.tables => _tables(),
    Sample.code => _code(),
    Sample.columns => _columns(),
    Sample.links => _links(),
    Sample.hashtags => _hashtags(),
    Sample.mentions => _mentions(),
    Sample.comments => _comments(comments),
    Sample.images => _images(),
    Sample.embeds => _embeds(),
    Sample.file || Sample.json => _model(),
    Sample.markdown || Sample.html => const <LexicalNode>[],
  };
  root
    ..appendAll(blocks)
    // Somewhere to keep typing below a table, an embed or a code block.
    ..append($createParagraphNode());
}

/// A heading and the paragraph under it, which every sample starts with.
List<LexicalNode> _intro(String title, String text) => [
  $createHeadingNode(HeadingTag.h1)..append($createTextNode(title)),
  _paragraph(text),
];

ParagraphNode _paragraph(String text) =>
    $createParagraphNode()..append($createTextNode(text));

TextNode _styled(String text, List<TextFormat> formats) =>
    $createTextNode(text)
      ..setFormat(formats.fold(0, (bits, format) => bits | format.bit));

List<LexicalNode> _overview() => [
  $createHeadingNode(HeadingTag.h1)
    ..append($createTextNode('Lexical, on Flutter')),
  $createParagraphNode()
    ..append($createTextNode('Type here. All of it is real: '))
    ..append(_styled('bold', [TextFormat.bold]))
    ..append($createTextNode(', '))
    ..append(_styled('italic', [TextFormat.italic]))
    ..append($createTextNode(', lists, quotes, code, tables.')),
  $createListNode(ListType.check)
    ..append(
      $createListItemNode(true)..append($createTextNode('Tab nests a list')),
    )
    ..append(
      $createListItemNode(false)
        ..append($createTextNode('Enter on an empty item leaves it')),
    ),
  $createQuoteNode()..append($createTextNode('A quotation — undo it with ⌘Z.')),
  // An image lives *inside* a paragraph, because upstream's is inline.
  // Drag its corners; the size is written once, when the drag ends.
  $createParagraphNode()..append(
    $createImageNode(
      src: 'https://picsum.photos/seed/lexical/900/600',
      altText: 'An example image',
      width: 420,
      height: 280,
    )..setCaptionText('Drag it by the corners'),
  ),
  // The runs inside this are not written here: the text goes in, and a
  // transform splits it into classified runs on every commit. Put the caret
  // in it and the bar over the document offers the other languages.
  $createCodeNode('dart')..append(
    $createTextNode(r'''void main() {
  final editor = createLexicalEditor();
  editor.update(() {
    $getRoot().append($createParagraphNode());
  }); // type in here — the colours follow
}'''),
  ),
  // A video is a block of its own — and in Lexical, "video" means YouTube.
  $createYouTubeNode('fq4N0hgOWzU'),
  // Put the caret in a cell and a second bar appears with everything that
  // can be done to a table — see table_actions.dart.
  _table(const [
    ['Package', 'What it does', 'Pure Dart'],
    ['lexical_table', 'Rows, columns, merges', 'yes'],
    ['lexical_embed', 'YouTube, tweets, Figma', 'no'],
  ]),
];

List<LexicalNode> _collab() => [
  ..._intro(
    'Write together',
    'Two editors, one document. Type on either side and the other follows.',
  ),
  $createListNode(ListType.check)
    ..append(
      $createListItemNode(true)..append($createTextNode('Agenda drafted')),
    )
    ..append(
      $createListItemNode(false)
        ..append($createTextNode('Both of you tick these off')),
    ),
];

List<LexicalNode> _richText() => [
  $createHeadingNode(HeadingTag.h1)..append($createTextNode('Headings')),
  $createHeadingNode(HeadingTag.h2)..append($createTextNode('Three levels')),
  $createHeadingNode(HeadingTag.h3)
    ..append($createTextNode('All of them in the toolbar')),
  $createParagraphNode()
    ..append(_styled('Bold', [TextFormat.bold]))
    ..append($createTextNode(', '))
    ..append(_styled('italic', [TextFormat.italic]))
    ..append($createTextNode(', '))
    ..append(_styled('underline', [TextFormat.underline]))
    ..append($createTextNode(', '))
    ..append(_styled('strikethrough', [TextFormat.strikethrough]))
    ..append($createTextNode(', '))
    ..append(_styled('inline code', [TextFormat.code]))
    ..append($createTextNode(' and '))
    ..append(_styled('highlight', [TextFormat.highlight]))
    ..append($createTextNode(' — and any of them together.')),
  _paragraph('A centred line, as Lexical web aligns it.')
    ..setFormat(ElementFormat.center),
  $createQuoteNode()..append(
    $createTextNode(
      'A quote is a block of its own. Enter inside it starts a new '
      'paragraph; Backspace at its start turns it back into one.',
    ),
  ),
];

List<LexicalNode> _lists() => [
  ..._intro('Lists', 'Tab nests an item, Shift-Tab lifts it out again.'),
  $createListNode(ListType.bullet)
    ..append($createListItemNode()..append($createTextNode('Bulleted')))
    ..append(
      $createListItemNode()..append(
        $createListNode(ListType.bullet)
          ..append($createListItemNode()..append($createTextNode('nested')))
          ..append(
            $createListItemNode()
              ..append($createTextNode('as deep as you like')),
          ),
      ),
    ),
  $createListNode(ListType.number)
    ..append($createListItemNode()..append($createTextNode('Numbered')))
    ..append(
      $createListItemNode()..append($createTextNode('counts on by itself')),
    ),
  $createListNode(ListType.check)
    ..append(
      $createListItemNode(true)
        ..append($createTextNode('A checklist — tap the box')),
    )
    ..append(
      $createListItemNode(false)
        ..append($createTextNode('Enter on an empty item leaves the list')),
    ),
];

List<LexicalNode> _tables() => [
  ..._intro(
    'Tables',
    'Tab walks the cells; drag across them to select a rectangle. With the '
        'caret in a cell, the bar above offers rows, columns and merges.',
  ),
  _table(
    const [
      ['Release', 'Platforms', 'Status'],
      ['1.10', 'iOS, Android, web', 'shipped'],
      ['1.11', 'macOS, Windows, Linux', 'shipped'],
      ['1.12', 'all six', 'in review'],
    ],
    highlight: (3, 2),
  ),
];

/// A table with a header row, filled with [rows].
///
/// The cell at [highlight], when given, gets a background colour — a field
/// Lexical web writes and the port keeps.
TableNode _table(List<List<String>> rows, {(int, int)? highlight}) {
  final table = $createTableNodeWithDimensions(
    rows.length,
    rows.first.length,
    includeHeaders: true,
  );
  final grid = $computeTableGrid(table);
  for (var row = 0; row < rows.length; row++) {
    for (var column = 0; column < rows[row].length; column++) {
      final cell = grid.at(row, column)?.cell;
      if (cell == null) continue;
      if (highlight == (row, column)) cell.setBackgroundColor('#fdf3d7');
      final paragraph = cell.getFirstChild();
      if (paragraph is ElementNode) {
        paragraph.append($createTextNode(rows[row][column]));
      }
    }
  }
  return table;
}

List<LexicalNode> _code() => [
  ..._intro(
    'Code',
    'Fifteen languages, highlighted as you type. Tab indents inside a block.',
  ),
  $createCodeNode('dart')..append(
    $createTextNode('''final editor = createLexicalEditor();
editor.registerUpdateListener((update) {
  print(update.editorState.toJson());
});'''),
  ),
  $createCodeNode('python')..append(
    $createTextNode('''def greet(name: str) -> str:
    # the same document, read on a server
    return f"Hello, {name}!"'''),
  ),
];

List<LexicalNode> _columns() {
  final layout = $createLayoutWithColumns('1fr 1fr');
  const columns = [
    ('Left', 'Columns hold any block — lists, quotes, code.'),
    ('Right', 'Each one grows with its content, side by side.'),
  ];
  var index = 0;
  for (final item in layout.children.whereType<ElementNode>()) {
    final (title, text) = columns[index++];
    final paragraph = item.getFirstChild();
    if (paragraph is ElementNode) {
      paragraph.append(_styled(title, [TextFormat.bold]));
    }
    item.append(_paragraph(text));
  }
  return [
    ..._intro(
      'Columns',
      'The playground’s layout container, with the same wire format.',
    ),
    layout,
  ];
}

List<LexicalNode> _links() => [
  ..._intro(
    'Links',
    'Select text and press the link button, or paste an address.',
  ),
  $createParagraphNode()
    ..append($createTextNode('Read the '))
    ..append(
      $createLinkNode('https://lexical.dev/docs/intro')
        ..append($createTextNode('Lexical documentation')),
    )
    ..append($createTextNode(' or the '))
    ..append(
      $createLinkNode('https://pub.dev/packages/lexical_editor_flutter')
        ..append($createTextNode('package on pub.dev')),
    )
    ..append($createTextNode('.')),
  $createParagraphNode()
    ..append(
      $createTextNode('Addresses typed out become links by themselves: '),
    )
    ..append(
      $createAutoLinkNode('https://github.com/hinata-platform/lexical-editor')
        ..append(
          $createTextNode('https://github.com/hinata-platform/lexical-editor'),
        ),
    ),
];

List<LexicalNode> _hashtags() => [
  ..._intro('Hashtags', 'Type # and a word; it turns into a tag as you type.'),
  $createParagraphNode()
    ..append($createTextNode('Release notes for '))
    ..append($createHashtagNode('#flutter'))
    ..append($createTextNode(' and '))
    ..append($createHashtagNode('#dart'))
    ..append($createTextNode(', tagged '))
    ..append($createHashtagNode('#richtext'))
    ..append($createTextNode('.')),
];

List<LexicalNode> _mentions() => [
  ..._intro(
    'Mentions',
    'Type @ and the people your app knows appear in a list.',
  ),
  $createParagraphNode()
    ..append(
      $createMentionNode(
        text: 'Mira Sørensen',
        mentionType: 'user',
        mentionId: 'u_2',
      ),
    )
    ..append($createTextNode(' reviews the draft, '))
    ..append(
      $createMentionNode(
        text: 'Jonas Weber',
        mentionType: 'user',
        mentionId: 'u_3',
      ),
    )
    ..append($createTextNode(' signs it off.')),
];

List<LexicalNode> _comments(CommentStore comments) {
  final first = comments.startThread();
  comments
    ..addComment(first, 'Mira', 'Can we say which release this is?')
    ..addComment(first, 'Jonas', 'Added the version to the title.');
  final second = comments.startThread();
  comments.addComment(second, 'Aylin', 'Link the migration guide here.');
  return [
    ..._intro(
      'Comments',
      'Select text and press the comment button. The document keeps only '
          'the thread’s id; the thread itself lives in your app.',
    ),
    $createParagraphNode()
      ..append($createTextNode('The '))
      ..append(
        $createMarkNode([first])
          ..append($createTextNode('release ships on Monday')),
      )
      ..append($createTextNode(', and '))
      ..append(
        $createMarkNode([second])
          ..append($createTextNode('old documents open unchanged')),
      )
      ..append($createTextNode('.')),
  ];
}

List<LexicalNode> _images() => [
  ..._intro('Images', 'Drag a corner to resize; tap the caption to edit it.'),
  $createParagraphNode()..append(
    $createImageNode(
      src: 'https://picsum.photos/seed/harbour/900/600',
      altText: 'Leaves against the light',
      width: 480,
      height: 320,
    )..setCaptionText('Sizes are kept in the document'),
  ),
];

List<LexicalNode> _embeds() => [
  ..._intro(
    'Embeds',
    'Paste a YouTube, X or Figma address and it becomes a block.',
  ),
  $createYouTubeNode('fq4N0hgOWzU'),
  _paragraph(
    'In a feed the card opens the video; in the editor it is a block you '
    'can move, copy and delete.',
  ),
];

List<LexicalNode> _model() => [
  ..._intro(
    'One model, many formats',
    'The editor state is a tree of nodes. Lexical web writes and reads '
        'exactly the same JSON.',
  ),
  $createListNode(ListType.bullet)
    ..append(
      $createListItemNode()..append($createTextNode('Text with formats')),
    )
    ..append(
      $createListItemNode()..append($createTextNode('Blocks and lists')),
    ),
];

const String _markdownSample = '''# From Markdown

Imported with `\$convertFromMarkdown`, exported again on the right as you type.

- **Bold**, *italic* and `code`
- [Links](https://lexical.dev) too

> Quotes, lists and fences all survive the round trip.

```dart
print('hello');
```
''';

const String _htmlSample = '''
<p>Pasted from a web page: <b>bold</b>, <i>italic</i> and
<a href="https://lexical.dev">a link</a>.</p>
<ul><li>Lists come along</li><li>as lists</li></ul>
<blockquote>So do quotes.</blockquote>
''';

/// The button in the header that opens the list of samples.
class SamplesMenu extends StatelessWidget {
  /// Shows the samples, with a check beside [current].
  const SamplesMenu({
    required this.current,
    required this.onSelected,
    super.key,
  });

  /// The sample on screen.
  final Sample current;

  /// Called with the sample the user picked.
  final ValueChanged<Sample> onSelected;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 620;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      menuChildren: [
        for (final group in SampleGroup.values) ...[
          if (group != SampleGroup.start) const Divider(height: 9),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              group.label.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                letterSpacing: 0.6,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          for (final sample in Sample.values.where((s) => s.group == group))
            MenuItemButton(
              onPressed: () => onSelected(sample),
              leadingIcon: SizedBox(
                width: 20,
                child: sample == current
                    ? const Icon(Icons.check, size: 18)
                    : null,
              ),
              trailingIcon: Padding(
                padding: const EdgeInsets.only(left: 24),
                child: Text(
                  sample.package,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontFamily: 'monospace'),
                ),
              ),
              child: Text(sample.title),
            ),
        ],
      ],
      builder: (context, controller, _) {
        void toggle() =>
            controller.isOpen ? controller.close() : controller.open();
        const style = ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(Colors.white),
          minimumSize: WidgetStatePropertyAll(Size(44, 44)),
        );
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: wide
              ? TextButton.icon(
                  style: style,
                  onPressed: toggle,
                  icon: const Icon(Icons.auto_stories_outlined, size: 18),
                  label: const Text('Samples'),
                )
              : IconButton(
                  style: style,
                  tooltip: 'Samples',
                  onPressed: toggle,
                  icon: const Icon(Icons.auto_stories_outlined),
                ),
        );
      },
    );
  }
}

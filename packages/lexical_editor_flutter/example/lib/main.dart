// A runnable editor with everything wired up.
//
//   cd packages/lexical_editor_flutter/example
//   flutter create .        # once, to add the platform folders
//   flutter run
//
// The whole editor is `createLexicalEditor()` plus `LexicalEditorField`. The
// rest of this file is a toolbar and a panel showing the document's markdown
// and JSON, so that what the model is doing stays visible while you type.
//
// Select some text and a second toolbar appears over it, with the link editor
// behind its link button — see selection_toolbar.dart. Its comment button
// opens a thread in the right-hand panel — see comments.dart. The image and
// media buttons are in insert_media.dart. Put the caret in a table cell and a
// bar of table actions appears — see table_actions.dart. Type `@` and the
// mention picker opens, over the list of people at the bottom of this file.
// Put it in a code block and the bar offers the language it is written in —
// see code_actions.dart.
// The panel on the right shows the document as markdown, as JSON, as HTML or
// as a .lexical file. The Samples menu in the header loads one document per
// package — see samples.dart.
import 'dart:convert';

// material_ui and cupertino_ui need Flutter 3.47; this set supports 3.27.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';
import 'package:lexical_file/lexical_file.dart';
import 'package:lexical_html/lexical_html.dart';
import 'package:lexical_markdown/lexical_markdown.dart';

import 'app_theme.dart';
import 'brand_header.dart';
import 'code_actions.dart';
import 'collab_demo.dart';
import 'comments.dart';
import 'editor_card.dart';
import 'editor_toolbar.dart';
import 'insert_media.dart';
import 'samples.dart';
import 'selection_toolbar.dart';
import 'side_panel.dart';
import 'table_actions.dart';

/// On the web, `?sample=tables&panel=json` opens the page on a sample and a
/// tab; anywhere else, and without them, it opens on the overview.
void main() {
  final query = Uri.base.queryParameters;
  runApp(
    ExampleApp(
      sample: Sample.byName(query['sample']) ?? Sample.overview,
      panel: Panel.values.where((p) => p.name == query['panel']).firstOrNull,
    ),
  );
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, this.sample = Sample.overview, this.panel});

  /// The document the page opens on.
  final Sample sample;

  /// The tab beside it; the sample's own when `null`.
  final Panel? panel;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'lexical_editor_flutter',
    debugShowCheckedModeBanner: false,
    theme: demoTheme(),
    home: EditorPage(sample: sample, panel: panel),
  );
}

class EditorPage extends StatefulWidget {
  const EditorPage({super.key, this.sample = Sample.overview, this.panel});

  /// The document the page opens on.
  final Sample sample;

  /// The tab beside it; the sample's own when `null`.
  final Panel? panel;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  // Every node type, the behaviour each of them needs, and undo.
  final LexicalEditor editor = createLexicalEditor();

  /// Reaches `LexicalEditableState` — where the selection's geometry lives,
  /// which is all a floating toolbar needs.
  final GlobalKey<LexicalEditableState> _editableKey =
      GlobalKey<LexicalEditableState>();
  final CommentStore comments = CommentStore();
  late Panel _panel = widget.panel ?? widget.sample.panel;
  late Sample _sample = widget.sample;

  @override
  void initState() {
    super.initState();
    // Before the field mounts, so history never sees it: the first ⌘Z has
    // nothing to undo rather than an empty page to go back to.
    editor.update(
      () => $loadSample(_sample, comments: comments, markdown: _transformers),
      discrete: true,
    );
  }

  /// Replaces the document with [sample], as one step ⌘Z can take back.
  void _load(Sample sample) {
    if (sample != Sample.collab) {
      editor.update(
        () => $loadSample(sample, comments: comments, markdown: _transformers),
      );
    }
    setState(() {
      _sample = sample;
      _panel = sample.panel;
    });
  }

  /// Marks the selection and opens a thread on it.
  ///
  /// The id is the only thing that reaches the document; the comment itself
  /// lives in [comments], which is why writing one does not change the
  /// document and resolving one does not leave anything behind.
  void _comment() {
    final id = comments.startThread();
    editor.dispatchCommand(addMarkCommand, id);
    setState(() => _panel = Panel.comments);
  }

  /// Turns every block the selection touches into [kind].
  ///
  /// Lists are the case worth reading: a list *item* is the block, so leaving
  /// a list replaces the list around it, and switching between bullet and
  /// numbered only changes the list's type. Replacing the item itself would
  /// leave a paragraph inside a list, which is not a shape any Lexical client
  /// knows what to do with.
  void _turnInto(BlockKind kind) {
    editor.update(() {
      final selection = $getSelection();
      if (selection is! RangeSelection) return;
      final wantedList = _listTypeOf(kind);

      for (final block in selection.getBlocks()) {
        final parent = block.getParent();
        final children = block.children.toList();

        if (block is ListItemNode && parent is ListNode) {
          if (wantedList != null) {
            parent.setListType(wantedList);
          } else {
            parent.replace(_createBlock(kind)..appendAll(children));
          }
          continue;
        }

        if (wantedList != null) {
          block.replace(
            $createListNode(wantedList)..append(
              $createListItemNode(wantedList == ListType.check ? false : null)
                ..appendAll(children),
            ),
          );
          continue;
        }

        block.replace(_createBlock(kind)..appendAll(children));
      }
    });
  }

  /// The list a block kind stands for, or `null` when it is not a list.
  ListType? _listTypeOf(BlockKind kind) => switch (kind) {
    BlockKind.bullet => ListType.bullet,
    BlockKind.numbered => ListType.number,
    BlockKind.check => ListType.check,
    _ => null,
  };

  /// Must be called inside an update.
  ElementNode _createBlock(BlockKind kind) => switch (kind) {
    BlockKind.h1 => $createHeadingNode(HeadingTag.h1),
    BlockKind.h2 => $createHeadingNode(HeadingTag.h2),
    BlockKind.h3 => $createHeadingNode(HeadingTag.h3),
    BlockKind.quote => $createQuoteNode(),
    // With a language, because a block without one is not highlighted at all
    // — and the bar over the document is where it gets changed.
    BlockKind.code => $createCodeNode('dart'),
    _ => $createParagraphNode(),
  };

  /// Markdown with the rules tables, images and embeds bring along.
  ///
  /// None of the three is part of the default set, and none is upstream
  /// either: the playground adds its own the same way. Without them an image
  /// and a video simply do not appear in the markdown — and a table appears
  /// as its cells, one per line, which reads like a document and is not one.
  MarkdownTransformers get _transformers => defaultMarkdownTransformers.extend(
    elements: [tableTransformer, ...embedTransformers],
    textMatches: [imageTransformer],
  );

  String get _markdown =>
      editor.read(() => $convertToMarkdown(transformers: _transformers));

  /// JSON for reading: what is written is the same data, indented.
  static const JsonEncoder _pretty = JsonEncoder.withIndent('  ');

  /// The document as HTML, one block to a line so it can be read.
  ///
  /// Whitespace between block elements renders as nothing, so what is copied
  /// is still the same document.
  String get _html => editor
      .read($generateHtmlFromNodes)
      .replaceAllMapped(
        RegExp('(</(?:p|h[1-6]|ul|ol|blockquote|pre|table|div)>)'),
        (match) => '${match[1]}\n',
      );

  /// The document as a `.lexical` file — what the playground's Export writes.
  String get _lexicalFile => serializedDocumentFromEditorState(
    editor.editorState,
    source: 'lexical_editor_flutter example',
  ).encode();

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width > 1040;
    final editorCard = EditorCard(
      editor: editor,
      toolbar: EditorToolbar(
        editor: editor,
        onBlock: _turnInto,
        onTable: () => editor.dispatchCommand(
          insertTableCommand,
          const TableShape(rows: 3, columns: 3),
        ),
        onImage: () => showInsertImageDialog(context, editor),
        onEmbed: () => showInsertEmbedDialog(context, editor),
      ),
      // Each appears only while the caret is inside what it acts on, so at
      // most one of them is ever visible.
      contextBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TableActions(editor: editor),
          CodeActions(editor: editor),
        ],
      ),
      child: SelectionToolbar(
        editor: editor,
        editableKey: _editableKey,
        onComment: _comment,
        child: LexicalEditorField(
          editor: editor,
          editableKey: _editableKey,
          autofocus: true,
          padding: const EdgeInsets.fromLTRB(26, 22, 26, 40),
          palette: const LexicalPalette(
            text: Palette.text,
            muted: Palette.muted,
            accent: Palette.accent,
            border: Palette.line,
            surface: Color(0xFFF6F8FB),
          ),
          // This example draws its own toolbar over the selection, so the
          // platform's cut/copy/paste menu would be a second overlay on the
          // same gesture.
          contextMenuBuilder: (_, _) => const SizedBox.shrink(),
          baseTextStyle: const TextStyle(
            fontSize: 16,
            height: 1.65,
            color: Palette.text,
          ),
          // Images and embeds are decorators: without a builder they draw
          // their text stand-in instead of themselves.
          decoratorBuilders: lexicalDecoratorBuilders(
            editor: editor,
            imageLimits: const ImageSizeLimits(minWidth: 120, maxWidth: 720),
            // No url_launcher in an example; a real application opens the
            // video here.
            onOpenEmbed: (kind, url) => ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('${kind.name}: $url'))),
          ),
          // Type `@` and the picker opens. A source is the only thing
          // mentions cannot have a default for: nothing but the application
          // knows who can be mentioned.
          mentions: LexicalMentions(source: CallbackMentionSource(_people)),
          // Links are tappable here too; the toolbar is what creates them.
          interaction: LexicalInteraction(
            types: interactiveNodeTypes,
            onTap: (hit) => ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${hit.type}: ${hit.json['url'] ?? hit.text}'),
              ),
            ),
          ),
        ),
      ),
    );

    // Rebuilt after every commit — and safely, which a bare update listener
    // calling setState would not be: a commit can land during a build.
    final panel = LexicalBuilder(
      editor: editor,
      builder: (context, state, _) => SidePanel(
        panel: _panel,
        onSelect: (value) => setState(() => _panel = value),
        text: switch (_panel) {
          Panel.markdown => _markdown,
          Panel.json => _pretty.convert(editor.toJson()),
          Panel.html => _html,
          Panel.file => _pretty.convert(jsonDecode(_lexicalFile)),
          Panel.comments => '',
        },
        comments: CommentsPanel(editor: editor, store: comments, author: 'You'),
      ),
    );

    return Scaffold(
      appBar: BrandAppBar(
        actions: [SamplesMenu(current: _sample, onSelected: _load)],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1320),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: width > 720 ? 24 : 12,
              vertical: 20,
            ),
            child: _sample == Sample.collab
                ? const CollabDemo()
                : wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 7, child: editorCard),
                      const SizedBox(width: 20),
                      Expanded(flex: 4, child: panel),
                    ],
                  )
                // Under a laptop's width the panel goes below the editor,
                // where it is still readable rather than 200 pixels wide.
                : Column(
                    children: [
                      Expanded(flex: 3, child: editorCard),
                      const SizedBox(height: 16),
                      Expanded(flex: 2, child: panel),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// The people `@` can find, standing in for a backend.
///
/// A real source calls one — that is why [MentionSource] is asynchronous and
/// why the controller debounces, drops stale answers and caches. Here it is a
/// list, so the example has no network to explain.
Future<List<MentionSuggestion>> _people(MentionQuery query) async {
  const everyone = [
    ('u_1', 'Rebar Ahmad', 'rebar@example.dev'),
    ('u_2', 'Mira Sørensen', 'mira@example.dev'),
    ('u_3', 'Jonas Weber', 'jonas@example.dev'),
    ('u_4', 'Aylin Kaya', 'aylin@example.dev'),
  ];
  final needle = query.text.toLowerCase();
  return [
    for (final (id, name, email) in everyone)
      if (name.toLowerCase().contains(needle))
        MentionSuggestion(
          id: id,
          label: name,
          mentionType: query.mentionType,
          subtitle: email,
        ),
  ].take(query.limit).toList();
}

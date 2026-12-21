// Two editors on one document, the way two people on two devices see it.
//
// The network is a pair of stream subscriptions: what one editor commits is
// handed to the other as bytes, exactly what a WebSocket would carry. Type in
// either and the other follows; the panel under each counts the updates it
// sent, so it is visible that only the change travels, not the document.
import 'dart:async';
import 'dart:typed_data';

// material_ui and cupertino_ui need Flutter 3.47; this set supports 3.27.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:lexical_collab/lexical_collab.dart';
import 'package:lexical_editor_flutter/lexical_editor_flutter.dart';
import 'package:lexical_markdown/lexical_markdown.dart';

import 'app_theme.dart';
import 'comments.dart';
import 'editor_card.dart';
import 'samples.dart';

/// The collaboration sample: two editors kept in step by `lexical_collab`.
class CollabDemo extends StatefulWidget {
  /// Starts both editors on the same short document.
  const CollabDemo({super.key});

  @override
  State<CollabDemo> createState() => _CollabDemoState();
}

class _CollabDemoState extends State<CollabDemo> {
  final LexicalEditor _mira = createLexicalEditor();
  final LexicalEditor _jonas = createLexicalEditor();
  late final LexicalCollab _miraSync = LexicalCollab(editor: _mira);
  late final LexicalCollab _jonasSync = LexicalCollab(editor: _jonas);
  final List<StreamSubscription<Uint8List>> _wires = [];
  int _miraSent = 0;
  int _jonasSent = 0;

  @override
  void initState() {
    super.initState();
    _mira.update(
      () => $loadSample(
        Sample.collab,
        comments: CommentStore(),
        markdown: defaultMarkdownTransformers,
      ),
      discrete: true,
    );
    // Mira starts the session with her document; Jonas joins it. Joining
    // takes the state first, so his empty editor does not push a blank
    // paragraph into the room.
    _miraSync.start();
    _jonasSync.join(_miraSync.encodeState());
    _wires
      ..add(
        _miraSync.updates.listen((bytes) {
          _jonasSync.applyRemoteUpdate(bytes);
          setState(() => _miraSent++);
        }),
      )
      ..add(
        _jonasSync.updates.listen((bytes) {
          _miraSync.applyRemoteUpdate(bytes);
          setState(() => _jonasSent++);
        }),
      );
  }

  @override
  void dispose() {
    for (final wire in _wires) {
      unawaited(wire.cancel());
    }
    _miraSync.dispose();
    _jonasSync.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mira = _Peer(
      name: 'Mira',
      device: 'iPad',
      editor: _mira,
      sent: _miraSent,
      autofocus: true,
    );
    final jonas = _Peer(
      name: 'Jonas',
      device: 'Mac',
      editor: _jonas,
      sent: _jonasSent,
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth > 860
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: mira),
                const SizedBox(width: 20),
                Expanded(child: jonas),
              ],
            )
          : Column(
              children: [
                Expanded(child: mira),
                const SizedBox(height: 16),
                Expanded(child: jonas),
              ],
            ),
    );
  }
}

/// One person's editor, with who it is and what it has sent.
class _Peer extends StatelessWidget {
  const _Peer({
    required this.name,
    required this.device,
    required this.editor,
    required this.sent,
    this.autofocus = false,
  });

  final String name;
  final String device;
  final LexicalEditor editor;
  final int sent;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => PanelCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: Palette.bar,
            border: Border(bottom: BorderSide(color: Palette.line)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: Palette.accent.withValues(alpha: 0.12),
                child: Text(
                  name[0],
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Palette.accent,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$name · $device',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Palette.text,
                ),
              ),
              const Spacer(),
              Text(
                sent == 1 ? '1 update sent' : '$sent updates sent',
                style: const TextStyle(fontSize: 12, color: Palette.muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: LexicalEditorField(
            editor: editor,
            autofocus: autofocus,
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 32),
            palette: const LexicalPalette(
              text: Palette.text,
              muted: Palette.muted,
              accent: Palette.accent,
              border: Palette.line,
              surface: Color(0xFFF6F8FB),
            ),
            baseTextStyle: const TextStyle(
              fontSize: 15,
              height: 1.6,
              color: Palette.text,
            ),
            decoratorBuilders: lexicalDecoratorBuilders(editor: editor),
          ),
        ),
      ],
    ),
  );
}

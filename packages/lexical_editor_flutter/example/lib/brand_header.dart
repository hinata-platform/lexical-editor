// The page's header, and the one part of this example that is only dressing.
//
// It exists because the example is also the published demo, and the first
// thing a visitor sees should say what they are looking at. Everything below
// it is the editor.
// material_ui and cupertino_ui need Flutter 3.47; this set supports 3.27.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The dark app bar with the project's mark, name and compatibility.
///
/// Sized like a normal [AppBar] so the page below it does not have to know
/// anything about it; the coloured hairline under it is the same one the
/// repository's banner ends with.
class BrandAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates the header, with [actions] on its right.
  const BrandAppBar({super.key, this.actions = const []});

  /// Buttons on the trailing edge.
  final List<Widget> actions;

  /// The ink the banner is drawn on.
  static const Color ink = Color(0xFF131119);

  /// The honey of the logo's hexagon; 8.0:1 against [ink].
  static const Color accent = Color(0xFFD9A032);

  static const double _bar = 60;
  static const double _hairline = 3;

  @override
  Size get preferredSize => const Size.fromHeight(_bar + _hairline);

  @override
  Widget build(BuildContext context) {
    // Below this the subtitle and the badge are dropped rather than squeezed:
    // a header that wraps is worse than a header that says less.
    final wide = MediaQuery.sizeOf(context).width > 620;
    return AppBar(
      toolbarHeight: _bar,
      backgroundColor: ink,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: 16,
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [ink, Color(0xFF1E1A26)],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
        ),
      ),
      title: Row(
        children: [
          // The mark is a hexagon on a transparent ground; it needs no clip.
          Image.asset(
            'assets/logo.png',
            width: 36,
            height: 36,
            filterQuality: FilterQuality.medium,
            semanticLabel: 'lexical-editor logo',
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'lexical_editor_flutter',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: Colors.white,
                  ),
                ),
                if (wide)
                  Text(
                    'Rich-text editing for Dart and Flutter',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.3,
                      color: Color(0xFFA8A6B3),
                    ),
                  ),
              ],
            ),
          ),
          if (wide) ...[const SizedBox(width: 14), const _CompatBadge()],
        ],
      ),
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(_hairline),
        child: _Hairline(),
      ),
    );
  }
}

/// The version of Lexical the wire format is verified against.
class _CompatBadge extends StatelessWidget {
  const _CompatBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: BrandAppBar.accent.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: BrandAppBar.accent.withValues(alpha: 0.42)),
    ),
    child: const Text(
      'compatible with Lexical 0.54',
      style: TextStyle(
        fontSize: 11,
        fontFamily: 'monospace',
        color: BrandAppBar.accent,
      ),
    ),
  );
}

/// The banner's honey light, three pixels of it.
class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 3,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0x00D9A032), BrandAppBar.accent, Color(0x00D9A032)],
          stops: [0, 0.6, 1],
        ),
      ),
    ),
  );
}

import 'package:flutter/material.dart';

/// Shows a consistent, theme-aware snack bar.
///
/// Behavior required across the app:
/// - Appears at the TOP of the screen (above the app bar / status bar).
/// - Occupies 80% of the screen width, centered.
/// - Rounded corners (~20px).
/// - Auto-dismisses after [duration] (default 4s).
/// - Respects the active color scheme (no hardcoded white background).
///
/// [action] (e.g. an "Undo" button) is rendered as a text button inside the
/// bar and dismisses it when tapped.
void showAppSnackBar(
  BuildContext context,
  String message, {
  SnackBarAction? action,
  Duration? duration,
  bool error = false,
  Color? backgroundColor,
}) {
  late final OverlayEntry entry;
  final screenWidth = MediaQuery.of(context).size.width;
  final width = screenWidth * 0.8;

  void close() {
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (_) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final resolvedBackground = backgroundColor ??
          (error ? scheme.errorContainer : scheme.inverseSurface);
      final foreground = backgroundColor != null
          ? (ThemeData.estimateBrightnessForColor(resolvedBackground) ==
                  Brightness.dark
              ? Colors.white
              : Colors.black)
          : (error ? scheme.onErrorContainer : scheme.onInverseSurface);

      return Positioned(
        top: MediaQuery.of(context).padding.top + 12,
        left: (screenWidth - width) / 2,
        width: width,
        child: Material(
          elevation: 6,
          borderRadius: BorderRadius.circular(20),
          color: resolvedBackground,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(color: foreground),
                  ),
                ),
                if (action != null)
                  TextButton(
                    onPressed: () {
                      action.onPressed();
                      close();
                    },
                    child: Text(
                      action.label,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Overlay.of(context, rootOverlay: true).insert(entry);
  Future.delayed(duration ?? const Duration(seconds: 4), close);
}

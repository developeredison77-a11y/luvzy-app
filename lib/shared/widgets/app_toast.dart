import 'dart:async';

import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';

enum AppToastType { error, success, info }

/// App-wide toast in the root overlay near the top of the screen. All user
/// feedback uses it; the app never shows SnackBars. A new toast replaces the
/// one showing.
abstract final class AppToast {
  static const displayDuration = Duration(milliseconds: 3000);

  static OverlayEntry? _current;
  static Object? _currentTag;

  static void error(BuildContext context, String message) =>
      show(context, message, type: AppToastType.error);

  static void success(BuildContext context, String message) =>
      show(context, message, type: AppToastType.success);

  static void info(BuildContext context, String message) =>
      show(context, message, type: AppToastType.info);

  static void show(
    BuildContext context,
    String message, {
    AppToastType type = AppToastType.info,
    VoidCallback? onTap,
    Object? tag,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null || message.trim().isEmpty) return;
    dismiss();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _AppToastView(
        message: message,
        type: type,
        onTap: onTap,
        onDismissed: () {
          if (_current == entry) dismiss();
        },
      ),
    );
    _current = entry;
    _currentTag = tag;
    overlay.insert(entry);
  }

  /// Removes the toast that is showing, if any.
  ///
  /// With [tag], only a toast shown with that tag is removed, so a screen can
  /// clear its own toast without touching another one.
  static void dismiss({Object? tag}) {
    if (tag != null && _currentTag != tag) return;
    final current = _current;
    _current = null;
    _currentTag = null;
    current?.remove();
  }
}

class _AppToastView extends StatefulWidget {
  const _AppToastView({
    required this.message,
    required this.type,
    required this.onDismissed,
    this.onTap,
  });

  final VoidCallback? onTap;
  final String message;
  final AppToastType type;
  final VoidCallback onDismissed;

  @override
  State<_AppToastView> createState() => _AppToastViewState();
}

class _AppToastViewState extends State<_AppToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  )..forward();
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(AppToast.displayDuration, _hide);
  }

  Future<void> _hide() async {
    _timer?.cancel();
    if (!mounted) return;
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  (IconData, Color) get _icon => switch (widget.type) {
    AppToastType.error => (Icons.error_rounded, Palette.danger),
    AppToastType.success => (Icons.check_circle_rounded, Palette.good),
    AppToastType.info => (Icons.info_rounded, Palette.violet),
  };

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor) = _icon;
    final colors = AppColors.of(context);
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: FadeTransition(
            opacity: _curve,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, -0.4),
                end: Offset.zero,
              ).animate(_curve),
              child: Center(
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(
                    liveRegion: true,
                    child: GestureDetector(
                      onTap: () {
                        widget.onTap?.call();
                        unawaited(_hide());
                      },
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 440),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceHigh,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.divider),
                          boxShadow: [
                            BoxShadow(
                              color: Palette.black.withValues(alpha: 0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: iconColor, size: 22),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.message,
                                style: Styles.quicksand14SemiBold.copyWith(
                                  color: colors.textPrimary,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

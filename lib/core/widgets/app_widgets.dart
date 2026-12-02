import 'package:flutter/material.dart';

import '../constants/app_tokens.dart';
import '../text/english_text.dart';

class PageScroll extends StatelessWidget {
  const PageScroll({
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 28),
    this.onRefresh,
    super.key,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry padding;

  /// When set, the page supports pull-to-refresh.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final max = constraints.maxWidth > 760 ? 720.0 : double.infinity;
      final refresh = onRefresh;
      final scroll = SingleChildScrollView(
        physics: refresh == null ? null : const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: padding,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: max),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
      if (refresh == null) return scroll;
      return RefreshIndicator(
        color: AppTokens.violet,
        onRefresh: refresh,
        child: scroll,
      );
    },
  );
}

/// Upper-cases small label text in English only. Other scripts have no case,
/// and forcing it breaks letters that join (Urdu) or form conjuncts (Indic).
String eyebrowCase(BuildContext context, String text) =>
    EnglishText.instance.isEnglish ? text.toUpperCase() : text;

/// Wide letter-spacing for small labels in English only; joined and conjunct
/// scripts need their letters left together.
double eyebrowLetterSpacing(BuildContext context, double english) =>
    EnglishText.instance.isEnglish ? english : 0;

class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    eyebrowCase(context, text),
    style: TextStyle(
      color: const Color(0xFFC2A0FF),
      fontSize: 10,
      fontWeight: FontWeight.w800,
      letterSpacing: eyebrowLetterSpacing(context, 1.8),
    ),
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.eyebrow,
    required this.title,
    this.subtitle,
    super.key,
  });
  final String eyebrow;
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Eyebrow(eyebrow),
        const SizedBox(height: 7),
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(subtitle!, style: const TextStyle(color: AppTokens.muted)),
        ],
      ],
    ),
  );
}

class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
    this.onTap,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.radius),
      child: Ink(
        padding: padding,
        decoration: BoxDecoration(
          color: gradient == null ? AppTokens.surface : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(AppTokens.radius),
          border: Border.all(color: AppTokens.line),
        ),
        child: child,
      ),
    ),
  );
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.compact = false,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool compact;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onPressed == null ? .5 : 1,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 18,
            vertical: compact ? 11 : 15,
          ),
          decoration: BoxDecoration(
            gradient: AppTokens.gradient,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class OutlineButton extends StatelessWidget {
  const OutlineButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onPressed,
    icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 48),
      foregroundColor: AppTokens.text,
      side: const BorderSide(color: AppTokens.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
    ),
  );
}

class StateNote extends StatelessWidget {
  const StateNote({
    required this.icon,
    required this.title,
    required this.message,
    this.color = AppTokens.violet,
    super.key,
  });
  final IconData icon;
  final String title;
  final String message;
  final Color color;
  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                message,
                style: const TextStyle(color: AppTokens.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    this.width,
    required this.height,
    this.radius = 10,
    super.key,
  });
  final double? width;
  final double height;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppTokens.surface3,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

void showLocalMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool?> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirm,
}) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    backgroundColor: AppTokens.surface2,
    title: Text(title),
    content: Text(message, style: const TextStyle(color: AppTokens.muted)),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: Text(confirm ?? 'Continue'),
      ),
    ],
  ),
);

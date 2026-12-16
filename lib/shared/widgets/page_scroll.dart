import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/app_dimens.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';

/// Scrollable page body, centered and width-limited on tablets, with
/// optional pull-to-refresh.
class PageScroll extends StatelessWidget {
  const PageScroll({
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(20, 14, 20, 28),
    this.onRefresh,
    super.key,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final refresh = onRefresh;
    final scroll = SingleChildScrollView(
      physics: refresh == null ? null : const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      // Room below the content for what floats over the page (the shell's
      // sticky random-call button reports its height as bottom padding).
      padding: padding.add(
        EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      ),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppDimens.maxContentWidth,
          ),
          // Own layer, so scrolling moves it instead of re-recording the page.
          child: RepaintBoundary(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      ),
    );
    if (refresh == null) return scroll;
    return RefreshIndicator(
      color: Palette.violet,
      onRefresh: refresh,
      child: scroll,
    );
  }
}

/// Whether small labels may be upper-cased and letter-spaced: English only.
/// Other scripts have no case, and spacing breaks conjuncts.
bool _isLatinCase(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'en';

/// Small upper-case label above a heading.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final latin = _isLatinCase(context);
    return Text(
      latin ? text.toUpperCase() : text,
      style: Styles.quicksandDynamic(
        size: 11,
        weight: FontWeight.w700,
        color: Palette.eyebrow,
        letterSpacing: latin ? 1.8 : 0,
      ),
    );
  }
}

/// Eyebrow, title and optional subtitle at the top of a page.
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
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(eyebrow),
          const SizedBox(height: 7),
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: TextStyle(color: AppColors.of(context).textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

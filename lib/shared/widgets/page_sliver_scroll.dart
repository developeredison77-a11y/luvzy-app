import 'package:flutter/material.dart';

import '../style/app_dimens.dart';
import '../style/palette.dart';
import 'entrance_animation.dart';

/// Builds the body slivers of a [PageSliverScroll] for a content column
/// [contentWidth] logical pixels wide.
typedef PageSliverBodyBuilder =
    List<Widget> Function(BuildContext context, double contentWidth);

/// [PageScroll] on slivers: the same framing (padding 20/14/20/28 plus the
/// bottom inset, content centred and limited to [AppDimens.maxContentWidth],
/// refresh, keyboard dismiss on drag), with a lazily built [body] so long
/// lists do not build every row at once.
///
/// [header] children sit in one column above the body. [body] returns slivers
/// for the content width, which lets a grid pick its column count.
class PageSliverScroll extends StatefulWidget {
  const PageSliverScroll({
    required this.body,
    this.header = const [],
    this.controller,
    this.storageKey,
    this.onRefresh,
    super.key,
  });

  final List<Widget> header;
  final PageSliverBodyBuilder body;
  final ScrollController? controller;
  final PageStorageKey<Object?>? storageKey;
  final Future<void> Function()? onRefresh;

  @override
  State<PageSliverScroll> createState() => _PageSliverScrollState();
}

class _PageSliverScrollState extends State<PageSliverScroll> {
  // Last built frame. A keyboard animation changes only the height, so the
  // slivers (and every visible card) are reused instead of rebuilt per frame.
  Widget? _built;
  PageSliverScroll? _builtFor;
  BoxConstraints? _builtConstraints;
  double? _builtBottom;

  Widget _frame(
    BuildContext context,
    BoxConstraints constraints,
    double bottom,
  ) {
    final widget = this.widget;
    final refresh = widget.onRefresh;
    // Same frame as PageScroll: 20 each side, wider screens centre a
    // maxContentWidth column.
    final side = ((constraints.maxWidth - AppDimens.maxContentWidth) / 2).clamp(
      AppDimens.pagePadding,
      double.infinity,
    );
    final contentWidth = constraints.maxWidth - side * 2;
    final scroll = CustomScrollView(
      key: widget.storageKey,
      controller: widget.controller,
      physics: refresh == null ? null : const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 14, side, bottom),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (widget.header.isNotEmpty)
                SliverToBoxAdapter(
                  // Own layer, so scrolling does not re-record the header.
                  child: RepaintBoundary(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.header,
                    ),
                  ),
                ),
              ...widget.body(context, contentWidth),
            ],
          ),
        ),
      ],
    );
    if (refresh == null) return scroll;
    return RefreshIndicator(
      color: Palette.violet,
      onRefresh: refresh,
      child: scroll,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = 28 + MediaQuery.paddingOf(context).bottom;
    return EntranceScope(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final last = _builtConstraints;
          final reuse =
              _built != null &&
              identical(_builtFor, widget) &&
              _builtBottom == bottom &&
              last != null &&
              last != constraints &&
              last.maxWidth == constraints.maxWidth;
          if (reuse) {
            _builtConstraints = constraints;
            return _built!;
          }
          final built = _frame(context, constraints, bottom);
          _built = built;
          _builtFor = widget;
          _builtConstraints = constraints;
          _builtBottom = bottom;
          return built;
        },
      ),
    );
  }
}

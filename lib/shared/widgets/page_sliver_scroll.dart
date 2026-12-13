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
class PageSliverScroll extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final refresh = onRefresh;
    final bottom = 28 + MediaQuery.paddingOf(context).bottom;
    return EntranceScope(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Same frame as PageScroll: 20 each side, wider screens centre a
          // maxContentWidth column.
          final side = ((constraints.maxWidth - AppDimens.maxContentWidth) / 2)
              .clamp(AppDimens.pagePadding, double.infinity);
          final contentWidth = constraints.maxWidth - side * 2;
          final scroll = CustomScrollView(
            key: storageKey,
            controller: controller,
            physics: refresh == null
                ? null
                : const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 14, side, bottom),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    if (header.isNotEmpty)
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: header,
                        ),
                      ),
                    ...body(context, contentWidth),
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
        },
      ),
    );
  }
}

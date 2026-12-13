import 'package:flutter/material.dart';

import '../entrance_animation.dart';

/// Builds the card at [index] of a profile card grid.
typedef ProfileCardBuilder = Widget Function(BuildContext context, int index);

/// A card with its entrance animation, keyed by the card's own key (the
/// member id) so a card animates in only the first time it is built. Cards
/// must have a stable key: a keyless card is shown without animation, as an
/// index id would wrongly be reused by other members after a filter change.
Widget _cell(BuildContext context, int index, ProfileCardBuilder builder) {
  final card = builder(context, index);
  final key = card.key;
  if (key == null) return card;
  return EntranceAnimation(id: key, index: index, child: card);
}

Widget _gridRow(
  BuildContext context, {
  required int row,
  required int columns,
  required int count,
  required double spacing,
  required ProfileCardBuilder builder,
}) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var c = 0; c < columns; c++) ...[
        if (c > 0) SizedBox(width: spacing),
        Expanded(
          child: row * columns + c < count
              ? _cell(context, row * columns + c, builder)
              : const SizedBox.shrink(),
        ),
      ],
    ],
  ),
);

/// Cards in rows of [columns] equal cells. Each row is as tall as its tallest
/// card (the others stretch), so cards with different detail lines line up.
/// For long lists use [SliverProfileCardGrid].
///
/// Give every card a stable key (its member id): the entrance animation is
/// tracked by it, and keyless cards are not animated.
class ProfileCardGrid extends StatelessWidget {
  const ProfileCardGrid({
    required this.columns,
    required this.count,
    required this.builder,
    this.spacing = 12,
    super.key,
  });

  final int columns;
  final int count;
  final ProfileCardBuilder builder;
  final double spacing;

  /// Cards across [width]: 4 from 900, 3 from 560, otherwise 2.
  static int columnsFor(double width) => width >= 900
      ? 4
      : width >= 560
      ? 3
      : 2;

  @override
  Widget build(BuildContext context) {
    final rows = (count / columns).ceil();
    return Column(
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) SizedBox(height: spacing),
          _gridRow(
            context,
            row: r,
            columns: columns,
            count: count,
            spacing: spacing,
            builder: builder,
          ),
        ],
      ],
    );
  }
}

/// [ProfileCardGrid] as a lazily built sliver.
class SliverProfileCardGrid extends StatelessWidget {
  const SliverProfileCardGrid({
    required this.columns,
    required this.count,
    required this.builder,
    this.spacing = 12,
    super.key,
  });

  final int columns;
  final int count;
  final ProfileCardBuilder builder;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = (count / columns).ceil();
    return SliverList.builder(
      itemCount: rows,
      itemBuilder: (context, row) => Padding(
        padding: EdgeInsets.only(top: row == 0 ? 0 : spacing),
        child: _gridRow(
          context,
          row: row,
          columns: columns,
          count: count,
          spacing: spacing,
          builder: builder,
        ),
      ),
    );
  }
}

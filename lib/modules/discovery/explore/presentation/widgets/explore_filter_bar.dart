import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/explore.dart';
import 'explore_more_filters_sheet.dart';

/// [f] with the given values replaced.
ExploreFilters exploreFiltersWith(
  ExploreFilters f, {
  String? query,
  String? city,
  String? interest,
  String? ageRange,
  List<String>? actions,
  ExploreSort? sort,
}) => ExploreFilters(
  query: query ?? f.query,
  city: city ?? f.city,
  interest: interest ?? f.interest,
  ageRange: ageRange ?? f.ageRange,
  actions: actions ?? f.actions,
  sort: sort ?? f.sort,
);

/// Explore's header controls: search with the "More filters" button, City and
/// Interest pickers, the "Online now" switch with "Clear All", the active
/// filter chips, and the result count with the sort menu.
class ExploreFilterBar extends StatelessWidget {
  const ExploreFilterBar({
    required this.searchController,
    required this.onSearchChanged,
    required this.filters,
    required this.onlineOnly,
    required this.cities,
    required this.interests,
    required this.total,
    required this.countLoading,
    required this.onFiltersChanged,
    required this.onOnlineChanged,
    required this.onClearAll,
    this.showMoreFilters = true,
    super.key,
  });

  /// False for a girl browsing boys: no age or "Available for" filters.
  final bool showMoreFilters;

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final ExploreFilters filters;
  final bool onlineOnly;

  /// Picker options, "All" first.
  final List<String> cities;
  final List<String> interests;

  /// Server total; null while it is not known.
  final int? total;

  /// Show a placeholder for the count while [total] is null.
  final bool countLoading;
  final ValueChanged<ExploreFilters> onFiltersChanged;
  final ValueChanged<bool> onOnlineChanged;
  final VoidCallback onClearAll;

  bool get _moreActive =>
      filters.ageRange != ExploreFilters.anyAge || filters.actions.isNotEmpty;

  bool get _anyActive =>
      onlineOnly ||
      _moreActive ||
      filters.query.trim().isNotEmpty ||
      filters.city != ExploreFilters.none ||
      filters.interest != ExploreFilters.none;

  Future<void> _openMore(BuildContext context) async {
    final result = await showMoreFiltersSheet(
      context,
      current: MoreFilters(
        ageRange: filters.ageRange,
        actions: filters.actions,
      ),
    );
    if (result == null) return;
    onFiltersChanged(
      exploreFiltersWith(
        filters,
        ageRange: result.ageRange,
        actions: result.actions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final chips = <Widget>[
      if (filters.city != ExploreFilters.none)
        _ActiveChip(
          icon: Icons.location_on_outlined,
          label: filters.city,
          onRemove: () => onFiltersChanged(
            exploreFiltersWith(filters, city: ExploreFilters.none),
          ),
        ),
      if (filters.interest != ExploreFilters.none)
        _ActiveChip(
          icon: Icons.favorite_border,
          label: filters.interest,
          onRemove: () => onFiltersChanged(
            exploreFiltersWith(filters, interest: ExploreFilters.none),
          ),
        ),
      if (filters.ageRange != ExploreFilters.anyAge)
        _ActiveChip(
          icon: Icons.cake_outlined,
          label: l10n.discoveryExploreAgeChip(filters.ageRange),
          onRemove: () => onFiltersChanged(
            exploreFiltersWith(filters, ageRange: ExploreFilters.anyAge),
          ),
        ),
      for (final action in filters.actions)
        _ActiveChip(
          icon: switch (action) {
            'video' => Icons.videocam_outlined,
            'audio' => Icons.mic_none,
            _ => LucideIcons.messageCircle,
          },
          label: exploreActionLabel(action),
          onRemove: () => onFiltersChanged(
            exploreFiltersWith(
              filters,
              actions: [
                for (final a in filters.actions)
                  if (a != action) a,
              ],
            ),
          ),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SearchBox(
          controller: searchController,
          onChanged: onSearchChanged,
          moreActive: _moreActive,
          onMore: showMoreFilters ? () => _openMore(context) : null,
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _PickerBox(
                  icon: Icons.location_on_outlined,
                  label: l10n.discoveryExploreCity,
                  value: filters.city,
                  options: cities,
                  onPicked: (v) =>
                      onFiltersChanged(exploreFiltersWith(filters, city: v)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PickerBox(
                  icon: Icons.favorite_border,
                  label: l10n.discoveryExploreInterest,
                  value: filters.interest,
                  options: interests,
                  onPicked: (v) => onFiltersChanged(
                    exploreFiltersWith(filters, interest: v),
                  ),
                ),
              ),
            ],
          ),
        ),
        // Room between the City/Interest boxes and the Online now row.
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            _OnlinePill(on: onlineOnly, onChanged: onOnlineChanged),
            if (_anyActive) _ClearAll(onTap: onClearAll),
          ],
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: chips),
        ],
        const SizedBox(height: 6),
        Divider(height: 1, thickness: 1, color: colors.divider),
        const SizedBox(height: 6),
        _CountRow(
          total: total,
          loading: countLoading,
          sort: filters.sort,
          onSort: (sort) =>
              onFiltersChanged(exploreFiltersWith(filters, sort: sort)),
        ),
      ],
    );
  }
}

BoxDecoration _boxDecoration({double radius = 20}) =>
    Glass.decoration(radius: radius, borderColor: Glass.fieldBorder);

class _SearchBox extends StatelessWidget {
  const _SearchBox({
    required this.controller,
    required this.onChanged,
    required this.moreActive,
    required this.onMore,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool moreActive;

  /// Null hides the "More filters" button.
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: _boxDecoration(radius: 22),
      child: Row(
        children: [
          const Padding(
            padding: EdgeInsets.only(left: 16),
            child: Icon(Icons.search, size: 24),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: Styles.quicksand15Medium,
              decoration: InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                hintText: l10n.discoveryExploreSearchHint,
                hintMaxLines: 1,
                hintStyle: Styles.quicksand14Medium.copyWith(
                  color: colors.textMuted,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          if (onMore != null) ...[
            Container(width: 1, height: 28, color: Palette.tintBorder),
            Semantics(
              button: true,
              label: l10n.discoveryExploreMoreFiltersLabel(moreActive),
              excludeSemantics: true,
              child: InkWell(
                onTap: onMore,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Icon(Icons.tune, size: 24, color: Palette.violet),
                      if (moreActive)
                        Positioned(
                          top: 12,
                          right: 11,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: Palette.pink,
                              shape: BoxShape.circle,
                              border: Border.all(color: Glass.fieldFill),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PickerBox extends StatelessWidget {
  const _PickerBox({
    required this.icon,
    required this.label,
    required this.value,
    required this.options,
    required this.onPicked,
  });

  final IconData icon;
  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onPicked;

  Future<void> _open(BuildContext context) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      // Above the shell, so the bottom bar and the sticky Start Random Call
      // button never cover the sheet's buttons.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) =>
          _OptionsSheet(title: label, value: value, options: options),
    );
    if (picked != null) onPicked(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final shown = value == ExploreFilters.none
        ? appText.discoveryExploreFilterAll
        : value;
    return Semantics(
      button: true,
      label: '$label, $shown',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _open(context),
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: _boxDecoration(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Icon(icon, size: 22, color: colors.textPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand12Medium.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      Text(
                        shown,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand15Bold.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down,
                  size: 24,
                  color: Palette.violet,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionsSheet extends StatelessWidget {
  const _OptionsSheet({
    required this.title,
    required this.value,
    required this.options,
  });

  final String title;
  final String value;
  final List<String> options;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: Styles.quicksand18Bold.copyWith(color: colors.textPrimary),
            ),
          ),
        ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.only(
              bottom: 12 + MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: options.length,
            itemBuilder: (context, i) {
              final option = options[i];
              final selected = option == value;
              return ListTile(
                selected: selected,
                selectedColor: Palette.violet,
                minTileHeight: 48,
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(
                  option == ExploreFilters.none
                      ? appText.discoveryExploreFilterAll
                      : option,
                  style: Styles.quicksand15Medium,
                ),
                trailing: selected ? const Icon(Icons.check) : null,
                onTap: () => Navigator.of(context).pop(option),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _OnlinePill extends StatelessWidget {
  const _OnlinePill({required this.on, required this.onChanged});

  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final text = appText.discoveryExploreOnlineNow;
    return Semantics(
      container: true,
      toggled: on,
      label: text,
      tooltip: appText.discoveryExploreOnlineTooltip,
      onTap: () => onChanged(!on),
      excludeSemantics: true,
      // The glow sits outside the Material, which clips its ink to the pill.
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          boxShadow: on ? Glass.glow(blur: 16) : null,
        ),
        child: Material(
          color: Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onChanged(!on),
            customBorder: const StadiumBorder(),
            child: Ink(
              decoration: BoxDecoration(
                gradient: on ? Palette.gradient : null,
                color: on ? null : Glass.pillFill,
                borderRadius: BorderRadius.circular(999),
                border: on ? null : Border.all(color: Glass.fieldBorder),
              ),
              padding: const EdgeInsetsDirectional.only(start: 16, end: 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.bolt,
                      size: 20,
                      color: on ? Palette.white : Palette.violet,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        text,
                        style: Styles.quicksand15SemiBold.copyWith(
                          color: on ? Palette.white : colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IgnorePointer(
                      child: Switch(
                        value: on,
                        onChanged: onChanged,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        thumbColor: const WidgetStatePropertyAll(Palette.white),
                        trackColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? Palette.violet
                              : colors.surfaceHigh,
                        ),
                        trackOutlineColor: const WidgetStatePropertyAll(
                          Colors.transparent,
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
    );
  }
}

class _ClearAll extends StatelessWidget {
  const _ClearAll({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: appText.discoveryExploreClearAll,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  appText.discoveryExploreClearAll,
                  style: Styles.quicksand15SemiBold.copyWith(
                    color: Palette.violet,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.highlight_off, size: 24, color: Palette.violet),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({
    required this.icon,
    required this.label,
    required this.onRemove,
  });

  final IconData icon;
  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      label: appText.discoveryExploreRemoveFilter(label),
      excludeSemantics: true,
      // The whole 48 dp box takes the tap; the ripple stays on the pill.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRemove,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: Material(
              color: Colors.transparent,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onRemove,
                customBorder: const StadiumBorder(),
                child: Ink(
                  decoration: Glass.decoration(radius: Glass.pillRadius),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 18, color: colors.textPrimary),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksand14SemiBold.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.close, size: 18, color: Palette.eyebrow),
                    ],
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

class _CountRow extends StatelessWidget {
  const _CountRow({
    required this.total,
    required this.loading,
    required this.sort,
    required this.onSort,
  });

  final int? total;
  final bool loading;
  final ExploreSort sort;
  final ValueChanged<ExploreSort> onSort;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    // While the count loads, the real "N people found" row is drawn with a
    // placeholder count as bones, so the sort menu wraps to the line it will.
    if (total != null) _lastTotal = total;
    final count = total ?? (loading ? (_lastTotal ?? _placeholderCount) : null);
    final bold = Styles.quicksand17Bold.copyWith(color: colors.textPrimary);
    Widget? found;
    if (count != null) {
      found = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.group, size: 24, color: Palette.violet),
          const SizedBox(width: 8),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.discoveryExplorePeopleCount(count),
                    style: bold,
                  ),
                  TextSpan(
                    text: ' ${l10n.discoveryExploreFoundSuffix}',
                    style: Styles.quicksand17Medium.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
              semanticsLabel: l10n.discoveryExplorePeopleFound(count),
            ),
          ),
        ],
      );
      // Silent: the card grid below announces Loading once for the page.
      if (total == null) found = PageSkeleton(label: '', child: found);
    }
    return Wrap(
      // Without a count the sort menu stays on the right.
      alignment: found == null ? WrapAlignment.end : WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        ?found,
        _SortMenu(sort: sort, onSelected: onSort),
      ],
    );
  }

  /// The count shown last, so a reload's placeholder has the width (and the
  /// line break) the loaded row will have.
  static int? _lastTotal;

  /// First load: a three digit count of the usual width. A wide one ("248")
  /// can push the sort menu to a second line the loaded row does not have.
  static const _placeholderCount = 100;
}

class _SortMenu extends StatefulWidget {
  const _SortMenu({required this.sort, required this.onSelected});

  final ExploreSort sort;
  final ValueChanged<ExploreSort> onSelected;

  @override
  State<_SortMenu> createState() => _SortMenuState();
}

class _SortMenuState extends State<_SortMenu> {
  final _menu = GlobalKey<PopupMenuButtonState<ExploreSort>>();

  static String _label(ExploreSort sort) => switch (sort) {
    ExploreSort.recommended => appText.discoveryExploreSortRecommended,
    ExploreSort.recent => appText.discoveryExploreSortRecent,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final sort = widget.sort;
    // The whole 48 dp box opens the menu; the ripple stays on the pill.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _menu.currentState?.showButtonMenu(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: Material(
            color: Colors.transparent,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: PopupMenuButton<ExploreSort>(
              key: _menu,
              tooltip: appText.discoveryExploreSortLabel(_label(sort)),
              initialValue: sort,
              color: Glass.sheetFill,
              position: PopupMenuPosition.under,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: Glass.border),
              ),
              onSelected: widget.onSelected,
              itemBuilder: (context) => [
                for (final option in ExploreSort.values)
                  PopupMenuItem(
                    value: option,
                    child: Text(
                      _label(option),
                      style: Styles.quicksand14SemiBold.copyWith(
                        color: option == sort
                            ? Palette.violet
                            : colors.textPrimary,
                      ),
                    ),
                  ),
              ],
              child: Ink(
                decoration: _boxDecoration(radius: 999),
                padding: const EdgeInsets.fromLTRB(16, 9, 10, 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _label(sort),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Styles.quicksand14SemiBold.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down,
                      size: 24,
                      color: Palette.violet,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

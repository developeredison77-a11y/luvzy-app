import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/explore.dart';

/// The age and "Available for" choices applied by [showMoreFiltersSheet].
class MoreFilters {
  const MoreFilters({required this.ageRange, required this.actions});

  final String ageRange;
  final List<String> actions;
}

/// Age ranges and call actions the server filters by, in display order.
const exploreAgeRanges = [ExploreFilters.anyAge, '18-24', '25-29', '30+'];
const exploreActions = ['video', 'audio', 'chat'];

/// Display text of an age range value.
String exploreAgeLabel(String range) =>
    range == ExploreFilters.anyAge ? appText.discoveryExploreAgeAny : range;

/// Display text of an action value.
String exploreActionLabel(String action) => switch (action) {
  'video' => appText.discoveryExploreActionVideo,
  'audio' => appText.discoveryExploreActionAudio,
  _ => appText.discoveryExploreActionChat,
};

/// Opens "More filters" with [current] selected. Returns the new choices
/// only when the viewer taps "Show results"; dismissing returns null.
Future<MoreFilters?> showMoreFiltersSheet(
  BuildContext context, {
  required MoreFilters current,
}) => showModalBottomSheet<MoreFilters>(
  context: context,
  // Above the shell, so the bottom bar and the sticky Start Random Call
  // button never cover the sheet's buttons.
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => _MoreFiltersSheet(current: current),
);

class _MoreFiltersSheet extends StatefulWidget {
  const _MoreFiltersSheet({required this.current});

  final MoreFilters current;

  @override
  State<_MoreFiltersSheet> createState() => _MoreFiltersSheetState();
}

class _MoreFiltersSheetState extends State<_MoreFiltersSheet> {
  late String _age = widget.current.ageRange;
  late List<String> _actions = [...widget.current.actions];

  void _toggle(String action, bool on) => setState(() {
    _actions = [
      for (final a in exploreActions)
        if (a == action ? on : _actions.contains(a)) a,
    ];
  });

  void _reset() => setState(() {
    _age = ExploreFilters.anyAge;
    _actions = [];
  });

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final heading = Styles.quicksand14Bold.copyWith(color: colors.textMuted);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        // Clear the keyboard or, when it is closed, the system navigation
        // bar, so "Show results" is never drawn underneath it.
        20 +
            math.max(
              MediaQuery.viewInsetsOf(context).bottom,
              MediaQuery.paddingOf(context).bottom,
            ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.discoveryExploreMoreFilters,
                    style: Styles.quicksand18Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
              TextButton(
                onPressed: _reset,
                style: TextButton.styleFrom(
                  foregroundColor: Palette.violet,
                  minimumSize: const Size(48, 48),
                ),
                child: Text(
                  l10n.discoveryExploreReset,
                  style: Styles.quicksand14Bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l10n.discoveryExploreAge, style: heading),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final range in exploreAgeRanges)
                ChoiceChip(
                  label: Text(exploreAgeLabel(range)),
                  selected: _age == range,
                  selectedColor: Palette.tint,
                  side: BorderSide(
                    color: _age == range ? Palette.tintBorder : colors.divider,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) => setState(() => _age = range),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(l10n.discoveryExploreAvailableFor, style: heading),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final action in exploreActions)
                FilterChip(
                  label: Text(exploreActionLabel(action)),
                  selected: _actions.contains(action),
                  selectedColor: Palette.tint,
                  side: BorderSide(
                    color: _actions.contains(action)
                        ? Palette.tintBorder
                        : colors.divider,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (on) => _toggle(action, on),
                ),
            ],
          ),
          const SizedBox(height: 20),
          GradientButton(
            label: l10n.discoveryExploreShowResults,
            onPressed: () => Navigator.of(
              context,
            ).pop(MoreFilters(ageRange: _age, actions: _actions)),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/stories_rail_bloc.dart';
import '../bloc/stories_rail_state.dart';

/// Shows [child] only while stories are switched on for the member.
///
/// A loaded rail that says stories are off hides the whole section; later
/// loading or failure states keep the last known answer until a loaded
/// state says otherwise, so the section does not flash back while a reload
/// is in flight.
class StoriesSectionVisibility extends StatelessWidget {
  const StoriesSectionVisibility({required this.child, super.key});

  final Widget child;

  static bool _lastKnownDisabled = false;

  /// Whether the home stories section is hidden for [state].
  static bool _hidden(StoriesRailState state) =>
      state is StoriesRailLoaded ? !state.settings.enabled : _lastKnownDisabled;

  @visibleForTesting
  static void resetMemory() => _lastKnownDisabled = false;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<StoriesRailBloc, StoriesRailState>(
        buildWhen: (a, b) => _hidden(a) != _hidden(b),
        builder: (context, state) {
          if (state is StoriesRailLoaded) {
            _lastKnownDisabled = !state.settings.enabled;
          }
          return _hidden(state) ? const SizedBox.shrink() : child;
        },
      );
}

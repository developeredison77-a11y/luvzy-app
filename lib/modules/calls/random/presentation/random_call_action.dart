import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/navigation/app_routes.dart';
import '../../domain/entities/call_record.dart' show CallType;
import '../../live_call/presentation/bloc/active_call_bloc.dart';
import '../../live_call/presentation/bloc/active_call_state.dart';

/// Whether the call flow is occupied (a call is being prepared, confirmed,
/// connected or running), so a new random call cannot start.
bool randomCallBusy(ActiveCallState state) =>
    state is ActiveCallPreparing ||
    state is ActiveCallAwaitingConfirmation ||
    state.isActive;

/// What a random-call control shows: whether the member may start one,
/// whether one is already being placed, and the guarded action.
class RandomCallView extends Equatable {
  const RandomCallView({
    required this.eligible,
    required this.busy,
    required this.start,
  });

  /// A signed-in caller (boy) may start random calls; hosts receive them.
  final bool eligible;

  /// A call is being prepared, confirmed, connected or running.
  final bool busy;

  /// Null when not [eligible] or [busy]; otherwise places one random call.
  final VoidCallback? start;

  @override
  List<Object?> get props => [eligible, busy, start];
}

/// The one random-call action every screen uses (Calls page, Home, the
/// shell's sticky button). It owns eligibility, busy state and the guarded
/// start; callers only draw [builder]'s view.
///
/// The member's role comes from [readRole], supplied by the composing screen
/// (no service lookup inside the widget). The server
/// still decides balance, availability and whether paid calls are on; its
/// message is shown by the app-scoped call flow.
class RandomCallAction extends StatefulWidget {
  const RandomCallAction({
    required this.builder,
    required this.readRole,
    super.key,
  });

  final Widget Function(BuildContext context, RandomCallView view) builder;

  /// The member's role (`boy`/`girl`), null when unknown.
  final String? Function() readRole;

  @override
  State<RandomCallAction> createState() => _RandomCallActionState();
}

class _RandomCallActionState extends State<RandomCallAction> {
  /// A start was dispatched in this frame; later taps are dropped until the
  /// next frame. Shared by every random-call control, so two of them tapped
  /// in one frame (banner and hero) still open the page once.
  static bool _dispatched = false;

  String? _role() => widget.readRole();

  void _start() {
    if (_dispatched) return;
    _dispatched = true;
    // Registered first, so a throwing push cannot leave the guard set.
    WidgetsBinding.instance.addPostFrameCallback((_) => _dispatched = false);
    WidgetsBinding.instance.ensureVisualUpdate();
    // The page runs the search and countdown, then places the call itself.
    context.push<void>('${AppRoutes.randomCall}?type=${CallType.video.name}');
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ActiveCallBloc, ActiveCallState>(
        builder: (context, state) {
          final eligible = _role() == 'boy';
          final busy = randomCallBusy(state);
          return widget.builder(
            context,
            RandomCallView(
              eligible: eligible,
              busy: busy,
              start: eligible && !busy ? _start : null,
            ),
          );
        },
      );
}

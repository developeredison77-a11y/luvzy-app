import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/call_target.dart';
import '../../live_call/presentation/bloc/active_call_bloc.dart';
import '../../live_call/presentation/bloc/active_call_state.dart';
import '../../live_call/presentation/start_call.dart';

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
  /// call bloc has moved on (it is busy from the next frame).
  bool _dispatched = false;

  String? _role() => widget.readRole();

  bool _busy(ActiveCallState state) =>
      state is ActiveCallPreparing ||
      state is ActiveCallAwaitingConfirmation ||
      state.isActive;

  void _start() {
    if (_dispatched) return;
    _dispatched = true;
    startCall(context, const StartCallRequest.random());
    WidgetsBinding.instance.addPostFrameCallback((_) => _dispatched = false);
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ActiveCallBloc, ActiveCallState>(
        builder: (context, state) {
          final eligible = _role() == 'boy';
          final busy = _busy(state);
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

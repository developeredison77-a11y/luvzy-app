import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/call_models.dart';
import '../state/call_controller.dart';
import 'call_flow.dart';
import 'call_visuals.dart';

/// Wraps the whole app: pauses incoming-call polling in the background and
/// shows the Accept/Decline sheet over any screen when a call is ringing.
class IncomingCallHost extends ConsumerStatefulWidget {
  const IncomingCallHost({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<IncomingCallHost> createState() => _IncomingCallHostState();
}

class _IncomingCallHostState extends ConsumerState<IncomingCallHost> {
  late final AppLifecycleListener _lifecycle;
  bool _responding = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        ref.read(appForegroundProvider.notifier).state =
            state == AppLifecycleState.resumed;
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _accept() async {
    if (_responding) return;
    setState(() => _responding = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final container = ProviderScope.containerOf(context);
    try {
      await runWithLiveCallScreen(
        container,
        ref.read(appRouterProvider),
        () => container.read(incomingCallProvider.notifier).accept(),
      );
    } on CallStartException catch (error) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _responding = false);
    }
  }

  Future<void> _decline() async {
    if (_responding) return;
    setState(() => _responding = true);
    try {
      await ref.read(incomingCallProvider.notifier).decline();
    } finally {
      if (mounted) setState(() => _responding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final incoming = ref.watch(incomingCallProvider);
    ref.listen<CallPayload?>(incomingCallProvider, (previous, next) {
      if (previous == null && next != null) {
        // A ring covers whatever was being typed: close the keyboard and stop
        // keystrokes reaching the field hidden behind the ring screen.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => FocusManager.instance.primaryFocus?.unfocus(),
        );
      }
    });
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (incoming != null)
          Positioned.fill(
            child: _IncomingCallSheet(
              call: incoming,
              busy: _responding,
              onAccept: _accept,
              onDecline: _decline,
            ),
          ),
      ],
    );
  }
}

/// Full-screen incoming-ring screen: blurred photo, pulsing avatar and two
/// large Decline / Accept buttons.
class _IncomingCallSheet extends StatelessWidget {
  const _IncomingCallSheet({
    required this.call,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
  });
  final CallPayload call;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final peer = call.peer;
    final l10n = EnglishText.instance;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: callOverlayStyle,
      // Full-screen: screen readers must not wander into the screen behind.
      child: BlockSemantics(
        child: Material(
          color: AppTokens.background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CallBackdrop(photoUrl: peer.photo),
              SafeArea(
                // Fallback if a keyboard is still up: keep the buttons above it.
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final compact = box.maxHeight < 520;
                      final avatar = math.max(
                        64.0,
                        math.min(
                          compact ? 100.0 : 190.0,
                          math.min(box.maxWidth * 0.42, box.maxHeight * 0.3),
                        ),
                      );
                      final button = compact ? 64.0 : 76.0;
                      return Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Column(
                            children: [
                              Expanded(
                                child: Semantics(
                                  liveRegion: true,
                                  label: l10n.t(
                                    call.isVideo
                                        ? 'calls.screen.incoming_video'
                                        : 'calls.screen.incoming_audio',
                                    {'name': peer.name},
                                  ),
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: Eyebrow(
                                          l10n.t(
                                            call.isVideo
                                                ? 'calls.incoming.eyebrow_video'
                                                : 'calls.incoming.eyebrow_audio',
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Center(
                                          child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: SizedBox(
                                              width: math.max(
                                                220.0,
                                                box.maxWidth - 40,
                                              ),
                                              child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  PulseAvatar(
                                                    name: peer.name,
                                                    photoUrl: peer.photo,
                                                    size: avatar,
                                                    avatarKey: const ValueKey(
                                                      'incoming-avatar',
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Text(
                                                    peer.age == null
                                                        ? peer.name
                                                        : '${peer.name}, ${peer.age}',
                                                    textAlign: TextAlign.center,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 30,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      shadows: [
                                                        Shadow(
                                                          blurRadius: 10,
                                                          color: Colors.black54,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(height: 10),
                                                  Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                        ),
                                                    child: Text(
                                                      l10n.t(
                                                        call.isVideo
                                                            ? 'calls.incoming.body_video'
                                                            : 'calls.incoming.body_audio',
                                                        {'name': peer.name},
                                                      ),
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: const TextStyle(
                                                        color: Colors.white70,
                                                        fontSize: 13,
                                                        height: 1.4,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  24,
                                  8,
                                  24,
                                  compact ? 14 : 32,
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 56,
                                  runSpacing: 12,
                                  children: [
                                    CallRoundButton(
                                      icon: Icons.call_end,
                                      label: 'Decline',
                                      semanticLabel: l10n.t(
                                        'calls.incoming.decline_semantic',
                                      ),
                                      background: callEndRed,
                                      size: button,
                                      onTap: busy ? null : onDecline,
                                    ),
                                    CallRoundButton(
                                      icon: call.isVideo
                                          ? Icons.videocam
                                          : Icons.call,
                                      label: 'Accept',
                                      semanticLabel: l10n.t(
                                        'calls.incoming.accept_semantic',
                                      ),
                                      background: callAcceptGreen,
                                      size: button,
                                      onTap: busy ? null : onAccept,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/call_record.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';

/// Full-screen incoming ring: blurred photo, pulsing avatar and two large
/// Decline / Accept buttons.
class IncomingCallView extends StatelessWidget {
  const IncomingCallView({
    required this.call,
    required this.onAccept,
    required this.onDecline,
    super.key,
  });

  final CallRecord call;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final peer = call.peer;
    final name = callPeerName(context, peer.name);
    final age = peer.age;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: callOverlayStyle,
      // Full-screen: screen readers must not wander into the screen behind.
      child: BlockSemantics(
        child: Material(
          color: Palette.background,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CallBackdrop(photoUrl: peer.photo),
              SafeArea(
                // Fallback if a keyboard is still up: keep the buttons above
                // it.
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
                                  label: call.isVideo
                                      ? l10n.callsScreenIncomingVideo(name)
                                      : l10n.callsScreenIncomingAudio(name),
                                  child: Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(top: 24),
                                        child: Eyebrow(
                                          call.isVideo
                                              ? l10n.callsIncomingEyebrowVideo
                                              : l10n.callsIncomingEyebrowAudio,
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
                                              child: _Caller(
                                                call: call,
                                                name: name,
                                                age: age,
                                                avatar: avatar,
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
                                      label: l10n.callsScreenDecline,
                                      semanticLabel:
                                          l10n.callsIncomingDeclineSemantic,
                                      background: callEndRed,
                                      size: button,
                                      onTap: onDecline,
                                    ),
                                    CallRoundButton(
                                      icon: call.isVideo
                                          ? Icons.videocam
                                          : Icons.call,
                                      label: l10n.callsScreenAccept,
                                      semanticLabel:
                                          l10n.callsIncomingAcceptSemantic,
                                      background: callAcceptGreen,
                                      size: button,
                                      onTap: onAccept,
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

class _Caller extends StatelessWidget {
  const _Caller({
    required this.call,
    required this.name,
    required this.age,
    required this.avatar,
  });

  final CallRecord call;
  final String name;
  final int? age;
  final double avatar;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final age = this.age;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PulseAvatar(
          name: name,
          photoUrl: call.peer.photo,
          size: avatar,
          avatarKey: const ValueKey('incoming-avatar'),
        ),
        const SizedBox(height: 8),
        Text(
          age == null ? name : '$name, $age',
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Styles.quicksandDynamic(size: 30, weight: FontWeight.w800)
              .copyWith(
                shadows: const [
                  Shadow(blurRadius: 10, color: Color(0x8A000000)),
                ],
              ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            call.isVideo
                ? l10n.callsIncomingBodyVideo(name)
                : l10n.callsIncomingBodyAudio(name),
            textAlign: TextAlign.center,
            style: Styles.quicksandDynamic(
              size: 13,
              height: 1.4,
              color: Palette.white.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }
}

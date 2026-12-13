import 'package:flutter/material.dart';

import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import 'call_visuals.dart';
import 'live_call_sections.dart';

/// The call inside a Picture-in-Picture window when there is no remote video
/// to show (audio call, camera off, still ringing, reconnecting, ended): the
/// peer's photo, name, a one-line status and a mic-off badge. Scales down to
/// fit any window size.
class CallPipCard extends StatelessWidget {
  const CallPipCard({
    required this.name,
    required this.photoUrl,
    required this.status,
    required this.muted,
    super.key,
  });

  final String name;
  final String? photoUrl;

  /// The call clock, or Ringing / Connecting / Reconnecting / Call ended.
  final String status;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        CallBackdrop(photoUrl: photoUrl),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    MemberAvatar(
                      name: name,
                      photoUrl: photoUrl,
                      size: 56,
                      border: true,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Styles.quicksandDynamic(
                        size: 16,
                        weight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            status,
                            key: const ValueKey('call-pip-status'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: callSecondaryText(13).copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        if (muted) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.mic_off,
                            key: ValueKey('call-pip-muted'),
                            color: Palette.white,
                            size: 16,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A small "running out of balance / time" pill over the remote video of a
/// Picture-in-Picture window.
class CallPipWarningPill extends StatelessWidget {
  const CallPipWarningPill({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('call-pip-warning'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Glass.pillFill,
        borderRadius: BorderRadius.circular(Glass.pillRadius),
        border: Border.all(color: Palette.gold),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Palette.gold,
            size: 14,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Styles.quicksandDynamic(size: 11, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

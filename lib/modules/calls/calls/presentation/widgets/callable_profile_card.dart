import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/entities/callable_profile.dart';
import '../../../live_call/presentation/start_call.dart';
import '../../../live_call/presentation/widgets/call_visuals.dart';

/// A host online now with her audio/video call buttons and rate.
class CallableProfileCard extends StatelessWidget {
  const CallableProfileCard({
    required this.profile,
    required this.enabled,
    super.key,
  });

  final CallableProfile profile;
  final bool enabled;

  void _call(BuildContext context, CallType type) {
    final video = type == CallType.video;
    final rate = video ? profile.videoRate : profile.audioRate;
    startCall(
      context,
      StartCallRequest(
        type: type,
        target: CallTarget.profile(profile.profileKey),
        peerName: callPeerName(context, profile.name),
        peerPhoto: profile.photo,
        peerAge: profile.age,
        rate: rate,
        free: rate == null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final name = callPeerName(context, profile.name);
    final age = profile.age;
    final rate = profile.videoRate ?? profile.audioRate;
    return AppCard(
      child: Row(
        children: [
          MemberAvatar(name: name, photoUrl: profile.photo, size: 45),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  age == null ? name : '$name, $age',
                  style: Styles.quicksandDynamic(weight: FontWeight.w800),
                ),
                Text(
                  rate == null
                      ? l10n.callsListFreeOnline
                      : l10n.callsListRateOnline(rate),
                  style: Styles.quicksand11.copyWith(
                    color: AppColors.of(context).textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (profile.audioAvailable)
            IconButton(
              onPressed: enabled ? () => _call(context, CallType.audio) : null,
              icon: const Icon(Icons.call_outlined, color: Palette.violet),
              tooltip: l10n.callsListAudioCall,
            ),
          if (profile.videoAvailable)
            IconButton(
              onPressed: enabled ? () => _call(context, CallType.video) : null,
              icon: const Icon(Icons.videocam_outlined, color: Palette.violet),
              tooltip: l10n.callsListVideoCall,
            ),
        ],
      ),
    );
  }
}

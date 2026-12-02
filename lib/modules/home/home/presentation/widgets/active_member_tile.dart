import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../discovery/domain/entities/active_profile.dart';

/// One member online now in the Home strip. A boy sees a Connect button, a
/// girl a button to send (or withdraw) interest. The avatar opens the
/// member's profile when the server gave an id.
class ActiveMemberTile extends StatelessWidget {
  const ActiveMemberTile({
    required this.profile,
    required this.forGirl,
    required this.interestPending,
    required this.onOpenProfile,
    required this.onInterest,
    required this.onConnect,
    super.key,
  });

  /// The strip is shown to a girl (interest) rather than a boy (calls).
  final bool forGirl;
  final ActiveProfile profile;
  final bool interestPending;

  /// Null when the member has no id to open.
  final VoidCallback? onOpenProfile;
  final VoidCallback onInterest;
  final VoidCallback onConnect;

  /// Coins per minute of the call Connect would place.
  int? get callRate =>
      profile.videoEnabled ? profile.videoRate : profile.audioRate;

  bool get canCall => profile.videoEnabled || profile.audioEnabled;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final age = profile.age;
    final title = age == null ? profile.name : '${profile.name}, $age';
    final rate = callRate;
    final status = forGirl || !canCall
        ? text.homeActiveOnlineNow
        : rate == null
        ? text.homeActiveFreeOnline
        : text.homeActiveRatePerMinute(rate);
    return SizedBox(
      width: 134,
      child: AppCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            InkWell(
              onTap: onOpenProfile,
              borderRadius: BorderRadius.circular(40),
              child: Stack(
                children: [
                  MemberAvatar(
                    name: profile.name,
                    photoUrl: profile.photoUrl,
                    size: 67,
                  ),
                  const PositionedDirectional(
                    end: 2,
                    bottom: 2,
                    child: CircleAvatar(
                      radius: 6,
                      backgroundColor: Palette.good,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Styles.quicksand12Bold.copyWith(color: colors.textPrimary),
            ),
            Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Styles.quicksand10.copyWith(color: colors.textMuted),
            ),
            const Spacer(),
            if (forGirl)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: interestPending ? null : onInterest,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 31),
                    foregroundColor: Palette.pink,
                    side: BorderSide(color: colors.divider),
                  ),
                  child: Text(
                    profile.interested
                        ? text.discoveryProfileUndoInterest
                        : text.discoveryProfileSendInterest,
                    style: Styles.quicksand10,
                  ),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: canCall ? onConnect : null,
                  icon: const Icon(Icons.videocam_outlined, size: 14),
                  label: Text(
                    text.homeActiveConnect,
                    style: Styles.quicksand10,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 31),
                    foregroundColor: Palette.violet,
                    side: BorderSide(color: colors.divider),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/call_target.dart';

/// Asks to confirm an outgoing call: who, audio or video, and how it is
/// charged (as the server's rates were given). True when confirmed.
Future<bool?> showCallConfirmSheet(
  BuildContext context,
  StartCallRequest request,
) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Glass.sheetFill,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(Glass.sheetRadius),
    ),
    side: BorderSide(color: Glass.border),
  ),
  builder: (context) => CallConfirmSheet(request: request),
);

class CallConfirmSheet extends StatelessWidget {
  const CallConfirmSheet({required this.request, super.key});

  final StartCallRequest request;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final video = request.isVideo;
    final name = request.peerName;
    final rate = request.rate;
    final balance = request.balance;
    final age = request.peerAge;
    final String billing;
    if (request.free) {
      billing = l10n.callsConfirmBillingFree;
    } else if (rate != null) {
      billing = balance != null
          ? l10n.callsConfirmBillingRateBalance(balance, rate)
          : l10n.callsConfirmBillingRate(rate);
    } else if (name != null) {
      billing = balance != null
          ? l10n.callsConfirmBillingNameBalance(balance, name)
          : l10n.callsConfirmBillingName(name);
    } else {
      billing = balance != null
          ? l10n.callsConfirmBillingRandomBalance(balance)
          : l10n.callsConfirmBillingRandom;
    }
    final muted = Styles.quicksand12.copyWith(color: colors.textMuted);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(
              video
                  ? l10n.callsConfirmEyebrowVideo
                  : l10n.callsConfirmEyebrowAudio,
            ),
            const SizedBox(height: 7),
            Text(
              name == null
                  ? l10n.callsConfirmTitleRandom
                  : l10n.callsConfirmTitleNamed(name),
              style: Styles.quicksandDynamic(size: 23, weight: FontWeight.w800),
            ),
            const SizedBox(height: 13),
            AppCard(
              child: Row(
                children: [
                  if (name == null)
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: Palette.surface3,
                      child: const Icon(Icons.shuffle, color: Palette.violet),
                    )
                  else
                    MemberAvatar(
                      name: name,
                      photoUrl: request.peerPhoto,
                      size: 48,
                    ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      name == null
                          ? l10n.callsConfirmBodyRandom
                          : (video
                                ? l10n.callsConfirmBodyVideo(
                                    age == null ? name : '$name, $age',
                                  )
                                : l10n.callsConfirmBodyAudio(
                                    age == null ? name : '$name, $age',
                                  )),
                      style: muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(billing, style: muted),
            const SizedBox(height: 15),
            Row(
              children: [
                Expanded(
                  child: AppOutlineButton(
                    label: l10n.commonActionCancel,
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GradientButton(
                    label: l10n.callsConfirmStart,
                    icon: video ? Icons.videocam : Icons.call,
                    onPressed: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

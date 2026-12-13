import 'dart:ui';

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../format/spotlight_formats.dart';

/// Shows who booked a reserved Spotlight day (initials, no photo). Pure
/// presentation of the already loaded calendar.
Future<void> showSpotlightBookerDialog(BuildContext context, SpotlightDay day) {
  final text = appText;
  final booker = day.bookedBy;
  final message = booker == null
      ? text.spotlightBookedByUnknown
      : booker.isYou
      ? text.spotlightBookedByYou
      : text.spotlightBookedByName(booker.name);
  final date = formatCalendarDate(text.localeName, day.date);
  return showDialog<void>(
    context: context,
    // One blur over the page behind the dialog; the dialog itself is glass.
    builder: (dialog) {
      final colors = AppColors.of(dialog);
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MemberAvatar(name: booker?.name ?? '', size: 64),
              const SizedBox(height: 12),
              Text(
                date,
                textAlign: TextAlign.center,
                style: Styles.quicksand16Bold.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textMuted),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(text.commonActionClose),
            ),
          ],
        ),
      );
    },
  );
}

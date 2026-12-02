import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/page_scroll.dart';

/// The top of the Home page: eyebrow and title on the start side, the
/// member's account type on the end side. The server fixes the account
/// type, so the switch is shown for reference and cannot be changed.
class HomeHeading extends StatelessWidget {
  const HomeHeading({required this.isGirl, super.key});

  final bool isGirl;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(text.homeHeaderEyebrow),
              const SizedBox(height: 5),
              Semantics(
                header: true,
                child: Text(
                  isGirl ? text.homeHeaderTitleGirl : text.homeHeaderTitleBoy,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              text.homeAccountLabel,
              style: Styles.quicksandDynamic(
                size: 10,
                weight: FontWeight.w800,
                color: AppColors.of(context).textDim,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 3),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: false, label: Text(text.homeAccountBoy)),
                ButtonSegment(value: true, label: Text(text.homeAccountGirl)),
              ],
              selected: {isGirl},
              onSelectionChanged: null,
            ),
          ],
        ),
      ],
    );
  }
}

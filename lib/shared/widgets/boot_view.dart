import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/palette.dart';
import 'app_header_base.dart';

/// Shown on `/boot` while the stored session is checked.
class BootView extends StatelessWidget {
  const BootView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Semantics(
        label: appText.commonLoading,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LuvzyWordmark(width: 160, height: 44),
            SizedBox(height: 28),
            SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Palette.violet,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

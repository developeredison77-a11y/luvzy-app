import 'package:flutter/material.dart';

import '../../../../../shared/style/text_styles.dart';

/// A round action button with a caption (Pass, Like, Call, Interest).
class CircleAction extends StatelessWidget {
  const CircleAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;

  /// Null disables the button (a request is in flight).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 64),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: color.withValues(alpha: .14),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(
                  icon,
                  color: onTap == null ? color.withValues(alpha: .4) : color,
                  size: 25,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Styles.quicksand11Bold.copyWith(color: color),
          ),
        ],
      ),
    ),
  );
}

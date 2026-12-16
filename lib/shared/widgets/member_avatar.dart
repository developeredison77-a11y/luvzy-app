import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'auth_network_image.dart';
import 'page_skeleton.dart';

String _initialOf(String name) {
  final trimmed = name.trim();
  return trimmed.isEmpty ? '' : trimmed.characters.first.toUpperCase();
}

/// The member's initial (or a person icon when the name is empty).
class _Initial extends StatelessWidget {
  const _Initial({required this.name, required this.size, this.color});

  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final initial = _initialOf(name);
    final color = this.color ?? AppColors.of(context).textPrimary;
    return Center(
      child: initial.isEmpty
          ? Icon(Icons.person_rounded, size: size, color: color)
          : Text(
              initial,
              style: Styles.quicksandDynamic(
                size: size,
                weight: FontWeight.w700,
                color: color,
              ),
            ),
    );
  }
}

/// Circular member photo (optional gradient ring) with the initial as
/// fallback. Photos served by the API get the member's token.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    required this.name,
    this.photoUrl,
    this.size = 54,
    this.border = false,
    super.key,
  });

  final String name;
  final String? photoUrl;
  final double size;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final initial = _Initial(name: name, size: size * .42);
    final url = photoUrl;
    return Semantics(
      label: appText.commonAvatarPhotoOf(name),
      image: true,
      excludeSemantics: true,
      child: SkeletonBone(
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(border ? 2 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: border ? Palette.gradient : null,
            color: border ? null : colors.surfaceHigh,
          ),
          child: ClipOval(
            child: ColoredBox(
              color: colors.surfaceHigh,
              child: url == null || url.isEmpty
                  ? initial
                  : AuthNetworkImage(
                      url: url,
                      fallback: initial,
                      // Decoded at the avatar's own size.
                      decodeSize: Size.square(size),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rectangular member photo for cards and headers, with the initial on the
/// surface color while it loads, when it fails or when there is none.
class MemberPhoto extends StatelessWidget {
  const MemberPhoto({
    required this.name,
    this.photoUrl,
    this.alignment = Alignment.center,
    super.key,
  });

  final String name;
  final String? photoUrl;

  /// Which part of the photo stays visible when it is cropped.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fallback = ColoredBox(
      color: colors.surfaceHigh,
      child: _Initial(name: name, size: 54, color: colors.textMuted),
    );
    final url = photoUrl;
    return Semantics(
      label: appText.commonAvatarPhotoOf(name),
      image: true,
      excludeSemantics: true,
      child: SkeletonBone(
        radius: 0,
        child: url == null || url.isEmpty
            ? fallback
            // Decoded at the box it is drawn in (a grid card, a header); an
            // unbounded side falls back to the screen.
            : LayoutBuilder(
                builder: (context, constraints) {
                  final screen = MediaQuery.sizeOf(context);
                  return AuthNetworkImage(
                    url: url,
                    fallback: fallback,
                    alignment: alignment,
                    fallbackWhileLoading: true,
                    decodeSize: Size(
                      constraints.hasBoundedWidth
                          ? constraints.maxWidth
                          : screen.width,
                      constraints.hasBoundedHeight
                          ? constraints.maxHeight
                          : screen.height,
                    ),
                  );
                },
              ),
      ),
    );
  }
}

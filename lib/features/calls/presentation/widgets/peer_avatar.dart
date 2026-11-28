import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../session/session_controller.dart';

/// Bearer header for backend-served photos (they require the member's token).
///
/// Recomputed whenever the session changes, so signing out and in as another
/// member never reuses the previous member's token.
final imageAuthHeadersProvider = FutureProvider<Map<String, String>>((ref) {
  ref.watch(
    sessionControllerProvider.select((session) => session.isAuthenticated),
  );
  return ref.watch(customerApiProvider).authHeaders();
});

/// Circular avatar (optional gradient ring, initial fallback) for members
/// whose photo is served by the API.
class PeerAvatar extends ConsumerWidget {
  const PeerAvatar({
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
  Widget build(BuildContext context, WidgetRef ref) {
    final headers = ref.watch(imageAuthHeadersProvider).valueOrNull;
    final url = photoUrl;
    final initial = Center(
      child: Text(
        name.isEmpty ? 'L' : name[0].toUpperCase(),
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * .42),
      ),
    );
    return Semantics(
      label: EnglishText.instance.t('common.avatar.photo_of', {'name': name}),
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(border ? 2 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: border ? AppTokens.gradient : null,
          color: border ? null : AppTokens.surface3,
        ),
        child: ClipOval(
          child: url == null || headers == null
              ? initial
              : Image.network(
                  url,
                  headers: ref
                      .read(customerApiProvider)
                      .authHeadersFor(url, headers),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => initial,
                ),
        ),
      ),
    );
  }
}

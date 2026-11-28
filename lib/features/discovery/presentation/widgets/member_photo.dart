import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/network/customer_api.dart';
import '../../../calls/presentation/widgets/peer_avatar.dart';

/// Rectangular photo for cards and headers. Photos are served by the API and
/// need the member's token; without a photo (or while it loads or fails) the
/// member's initial is shown on the surface colour.
class MemberPhoto extends ConsumerWidget {
  const MemberPhoto({required this.name, this.photoUrl, super.key});
  final String name;
  final String? photoUrl;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final headers = ref.watch(imageAuthHeadersProvider).valueOrNull;
    final url = photoUrl;
    final fallback = ColoredBox(
      color: AppTokens.surface3,
      child: Center(
        child: Text(
          name.isEmpty ? 'L' : name[0].toUpperCase(),
          style: const TextStyle(
            fontSize: 54,
            fontWeight: FontWeight.w800,
            color: AppTokens.muted,
          ),
        ),
      ),
    );
    if (url == null || headers == null) return fallback;
    return Image.network(
      url,
      headers: ref.read(customerApiProvider).authHeadersFor(url, headers),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : fallback,
    );
  }
}

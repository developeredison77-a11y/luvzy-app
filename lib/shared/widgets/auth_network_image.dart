import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api/media_auth.dart';

/// A network image served by the API. The member's token is sent only when
/// [url] is on the API origin ([MediaAuth]); `/api/` URLs are re-rooted on
/// the configured host. Shows [fallback] until the headers are known, when
/// loading fails and (with [fallbackWhileLoading]) while loading.
///
/// Needs a `RepositoryProvider<MediaAuth>` above it (provided by the app).
class AuthNetworkImage extends StatefulWidget {
  const AuthNetworkImage({
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallbackWhileLoading = false,
    super.key,
  });

  final String url;
  final Widget fallback;
  final BoxFit fit;

  /// Which part of the image stays visible when [fit] crops it.
  final AlignmentGeometry alignment;
  final bool fallbackWhileLoading;

  @override
  State<AuthNetworkImage> createState() => _AuthNetworkImageState();
}

class _AuthNetworkImageState extends State<AuthNetworkImage> {
  String? _resolved;
  Map<String, String>? _headers;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AuthNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url == widget.url) return;
    // Never show the previous member's photo while the new one resolves.
    _resolved = null;
    _headers = null;
    _load();
  }

  Future<void> _load() async {
    final media = context.read<MediaAuth>();
    final requested = widget.url;
    final resolved = media.resolve(requested);
    final headers = await media.headersFor(resolved);
    if (!mounted || widget.url != requested) return;
    setState(() {
      _resolved = resolved;
      _headers = headers;
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolved;
    final headers = _headers;
    if (url == null || headers == null) return widget.fallback;
    return Image.network(
      url,
      headers: headers,
      fit: widget.fit,
      alignment: widget.alignment,
      errorBuilder: (_, _, _) => widget.fallback,
      loadingBuilder: widget.fallbackWhileLoading
          ? (context, child, progress) =>
                progress == null ? child : widget.fallback
          : null,
    );
  }
}

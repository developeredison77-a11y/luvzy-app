import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Asks for the next page before the reader reaches the end of a list.
///
/// Calls [onLoadMore] when [enabled] and fewer than [threshold] pixels remain
/// past the viewport. Pass the list's [controller], or leave it out to listen
/// to the scroll notifications of [child]. Works for reversed lists too (a
/// chat thread): `extentAfter` always points toward the end of the list, the
/// older items there.
///
/// Checks run at most once per frame, after layout. They also run after
/// every rebuild while [enabled], so a first page that does not fill the
/// viewport keeps loading until it does. Set [enabled] to
/// `hasMore && !loadingMore && failure == null`; the bloc stays the authority
/// on duplicate requests. While disabled the trigger listens to nothing.
class LoadMoreTrigger extends StatefulWidget {
  const LoadMoreTrigger({
    required this.enabled,
    required this.onLoadMore,
    required this.child,
    this.controller,
    this.itemCount = 0,
    this.threshold = defaultThreshold,
    super.key,
  });

  static const defaultThreshold = 600.0;

  final bool enabled;
  final VoidCallback onLoadMore;
  final Widget child;
  final ScrollController? controller;

  /// Loaded item count. Kept for callers; any rebuild while [enabled]
  /// re-checks after the next frame.
  final int itemCount;
  final double threshold;

  @override
  State<LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<LoadMoreTrigger> {
  bool _scheduled = false;
  ScrollMetrics? _metrics;
  ScrollController? _attached;

  @override
  void initState() {
    super.initState();
    _attach();
    if (widget.enabled) _request();
  }

  @override
  void didUpdateWidget(LoadMoreTrigger old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller || old.enabled != widget.enabled) {
      _detach();
      _attach();
    }
    // Re-check after every rebuild while enabled, not only when [enabled] or
    // [itemCount] change: a page can land in the same frame as its loading
    // state (enabled never flips), or add rows a client-side filter hides
    // (the visible count stays put). Checks fold into one per frame.
    if (widget.enabled) _request();
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  void _attach() {
    final controller = widget.controller;
    if (controller == null || !widget.enabled) return;
    controller.addListener(_request);
    _attached = controller;
  }

  void _detach() {
    _attached?.removeListener(_request);
    _attached = null;
  }

  /// Queues one check for the end of this frame; more requests in the same
  /// frame fold into it.
  void _request() {
    if (_scheduled || !widget.enabled) return;
    _scheduled = true;
    final binding = SchedulerBinding.instance;
    binding.addPostFrameCallback((_) {
      _scheduled = false;
      if (mounted) _check();
    });
    binding.scheduleFrame();
  }

  void _check() {
    if (!widget.enabled) return;
    final controller = widget.controller;
    final ScrollMetrics? metrics;
    if (controller != null) {
      metrics = controller.hasClients ? controller.positions.first : null;
    } else {
      metrics = _metrics;
    }
    if (metrics == null) return;
    if (metrics.extentAfter < widget.threshold) widget.onLoadMore();
  }

  bool _onScroll(ScrollNotification notification) {
    if (widget.controller == null &&
        widget.enabled &&
        notification.depth == 0) {
      _metrics = notification.metrics;
      _request();
    }
    return false;
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    if (widget.controller == null &&
        widget.enabled &&
        notification.depth == 0) {
      _metrics = notification.metrics;
      _request();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.controller != null) return widget.child;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      ),
    );
  }
}

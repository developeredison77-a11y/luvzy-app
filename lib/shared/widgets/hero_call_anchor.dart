import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Lets the shell know whether the Home hero's "Start Random Call" button is
/// on screen. Nothing reads it since the Random Call button moved into the
/// bottom navigation (it no longer hides); kept for now. The shell owns
/// the [notifier] and exposes it with this scope; [HeroCallAnchor] writes it.
/// Pure presentation state: no bloc, use case or navigation is involved.
class HeroCallScope extends InheritedWidget {
  const HeroCallScope({
    required this.notifier,
    required super.child,
    super.key,
  });

  /// True while the hero button is inside the visible part of its scroll view.
  final ValueNotifier<bool> notifier;

  static ValueNotifier<bool>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<HeroCallScope>()?.notifier;

  @override
  bool updateShouldNotify(HeroCallScope oldWidget) =>
      notifier != oldWidget.notifier;
}

/// Marks its [child] as the Home hero's "Start Random Call" button. Measures
/// it against the enclosing scroll view only when that view scrolls (and
/// once after each layout change of this widget), and tells the nearest
/// [HeroCallScope] only when the answer flips. Without a scope it does
/// nothing.
class HeroCallAnchor extends StatefulWidget {
  const HeroCallAnchor({required this.child, super.key});

  final Widget child;

  @override
  State<HeroCallAnchor> createState() => _HeroCallAnchorState();
}

class _HeroCallAnchorState extends State<HeroCallAnchor> {
  ScrollPosition? _position;
  ValueNotifier<bool>? _notifier;
  bool _checkQueued = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _notifier = HeroCallScope.maybeOf(context);
    final position = Scrollable.maybeOf(context)?.position;
    if (!identical(position, _position)) {
      _position?.removeListener(_check);
      _position = position?..addListener(_check);
    }
    _queueCheck();
  }

  @override
  void didUpdateWidget(HeroCallAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    _queueCheck();
  }

  @override
  void dispose() {
    _position?.removeListener(_check);
    final notifier = _notifier;
    if (notifier != null && notifier.value) {
      // Never notify while the tree is being torn down.
      SchedulerBinding.instance.addPostFrameCallback((_) {
        notifier.value = false;
      });
    }
    super.dispose();
  }

  void _queueCheck() {
    if (_checkQueued) return;
    _checkQueued = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _checkQueued = false;
      if (mounted) _check();
    });
  }

  void _check() {
    final notifier = _notifier;
    final box = context.findRenderObject();
    final viewport = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (notifier == null ||
        box is! RenderBox ||
        viewport is! RenderBox ||
        !box.hasSize ||
        !viewport.hasSize ||
        !box.attached ||
        !viewport.attached) {
      return;
    }
    final top = box.localToGlobal(Offset.zero).dy;
    final viewTop = viewport.localToGlobal(Offset.zero).dy;
    final visible =
        top + box.size.height > viewTop && top < viewTop + viewport.size.height;
    if (notifier.value != visible) notifier.value = visible;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

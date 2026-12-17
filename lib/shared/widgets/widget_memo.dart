import 'package:flutter/widgets.dart';

/// Reuses a built widget while its inputs stay equal.
///
/// A list page rebuilds every visible row whenever its Bloc emits (the next
/// page starts or finishes loading, one member changes). Returning the very
/// same widget instance for a row whose inputs did not change lets Flutter
/// skip rebuilding that row, so a rebuild only costs the rows that changed.
///
/// [inputs] must hold everything the built widget reads that can change
/// (the entity, busy flags, the row index for staggered animations). Use
/// records or Equatable values so equal inputs compare equal. Callbacks may
/// capture values from [inputs] and stable objects (the page's Bloc, the
/// builder's context); they are reused together with the widget.
///
/// Keep one memo per list in the page's State and [clear] it when the list
/// is replaced wholesale (a new filter or scope) if its rows should not be
/// reused.
class WidgetMemo {
  WidgetMemo({this.maxEntries = 400});

  /// Entries kept before the memo starts over; only a guard against growth.
  final int maxEntries;

  final Map<Object, (Object?, Widget)> _entries = {};

  /// The widget last built for [key] if its inputs equal [inputs], else a
  /// fresh one from [build] (remembered for next time).
  Widget call(Object key, Object? inputs, Widget Function() build) {
    final cached = _entries[key];
    if (cached != null && cached.$1 == inputs) return cached.$2;
    if (cached == null && _entries.length >= maxEntries) _entries.clear();
    final widget = build();
    _entries[key] = (inputs, widget);
    return widget;
  }

  /// Forgets every remembered widget.
  void clear() => _entries.clear();
}

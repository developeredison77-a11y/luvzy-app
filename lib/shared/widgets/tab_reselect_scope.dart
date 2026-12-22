import 'package:flutter/widgets.dart';

/// Tells the page under the shell that the member tapped the tab they are
/// already on. The shell owns the [homeReselects] counter and bumps it when
/// Home is tapped while Home is showing; Home listens to re-check things
/// that may have changed meanwhile (the stories rail). Pure presentation
/// state: no bloc, use case or navigation is involved.
class TabReselectScope extends InheritedWidget {
  const TabReselectScope({
    required this.homeReselects,
    required super.child,
    super.key,
  });

  /// Counts the Home reselects; only changes matter, never the value.
  final ValueNotifier<int> homeReselects;

  static ValueNotifier<int>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<TabReselectScope>()?.homeReselects;

  @override
  bool updateShouldNotify(TabReselectScope oldWidget) =>
      homeReselects != oldWidget.homeReselects;
}

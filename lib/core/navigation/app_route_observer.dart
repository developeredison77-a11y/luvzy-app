import 'package:flutter/widgets.dart';

/// Lets a screen learn when another page is pushed over it or popped off it
/// (for example the call page, which must know it is covered). Registered on
/// the app router; one process-wide instance.
final appRouteObserver = RouteObserver<PageRoute<dynamic>>();

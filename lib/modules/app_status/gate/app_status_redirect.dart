import '../../../core/navigation/app_routes.dart';
import '../domain/entities/app_block.dart';
import 'presentation/bloc/app_status_state.dart';

/// Block screens, one per kind of block.
const appBlockRoutes = {
  AppRoutes.maintenance,
  AppRoutes.appMigration,
  AppRoutes.appUpdate,
};

/// The block screen for [block], or null for no block.
String? appBlockRoute(AppBlock block) => switch (block) {
  AppBlockMaintenance() => AppRoutes.maintenance,
  AppBlockMigration() => AppRoutes.appMigration,
  AppBlockForcedUpdate() => AppRoutes.appUpdate,
  AppBlockNone() || AppBlockOptionalUpdate() => null,
};

/// Where [location] (a path without query) should go for [state], or null
/// to leave it to the other redirects. Pure, so the whole table is
/// unit-tested.
///
/// Runs before the auth gate:
/// - Blocked: every page goes to the block screen; on the block screen
///   itself the answer is that location (the router stops there, so the auth
///   gate does not move it).
/// - Blocked while a call is in progress (deferred): nothing is redirected,
///   so a live call, an incoming ring or the page under them stays; a block
///   screen already open stays too.
/// - Not blocked: a block screen goes back to the start page (`boot`), where
///   the auth gate sends the member on.
String? appStatusRedirect(AppStatusState state, String location) {
  if (state case AppStatusBlocked(:final block, :final deferred)) {
    final route = appBlockRoute(block);
    if (route == null) return null;
    if (!deferred) return route;
    return appBlockRoutes.contains(location) ? location : null;
  }
  return appBlockRoutes.contains(location) ? AppRoutes.boot : null;
}

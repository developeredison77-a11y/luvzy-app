import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_block.dart';
import 'package:luvzy_app/modules/app_status/gate/app_status_redirect.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';

AppStatusBlocked _blocked(AppBlock block, {bool deferred = false}) =>
    AppStatusBlocked(block: block, deferred: deferred);

void main() {
  const maintenance = AppBlockMaintenance();
  const migration = AppBlockMigration();
  const forced = AppBlockForcedUpdate();

  group('blocked', () {
    test('every page goes to its block screen', () {
      for (final path in [
        AppRoutes.home,
        AppRoutes.welcome,
        AppRoutes.boot,
        AppRoutes.chats,
      ]) {
        expect(
          appStatusRedirect(_blocked(maintenance), path),
          AppRoutes.maintenance,
        );
        expect(
          appStatusRedirect(_blocked(migration), path),
          AppRoutes.appMigration,
        );
        expect(appStatusRedirect(_blocked(forced), path), AppRoutes.appUpdate);
      }
    });

    test('the block screen answers itself, so the router stops there', () {
      expect(
        appStatusRedirect(_blocked(maintenance), AppRoutes.maintenance),
        AppRoutes.maintenance,
      );
    });

    test('a live call is redirected too once no call is in progress', () {
      expect(
        appStatusRedirect(_blocked(forced), AppRoutes.liveCall),
        AppRoutes.appUpdate,
      );
    });
  });

  group('deferred by a call', () {
    test('nothing is redirected: live call and other pages stay', () {
      for (final path in [
        AppRoutes.liveCall,
        AppRoutes.home,
        AppRoutes.chats,
      ]) {
        expect(
          appStatusRedirect(_blocked(maintenance, deferred: true), path),
          isNull,
        );
      }
    });

    test('an open block screen stays', () {
      expect(
        appStatusRedirect(
          _blocked(migration, deferred: true),
          AppRoutes.appMigration,
        ),
        AppRoutes.appMigration,
      );
    });
  });

  group('not blocked', () {
    final states = <AppStatusState>[
      const AppStatusInitial(),
      const AppStatusClear(),
      const AppStatusOptionalUpdate(
        block: AppBlockOptionalUpdate(latestVersion: '2.0.0'),
      ),
    ];

    test('normal pages are left alone', () {
      for (final state in states) {
        for (final path in [
          AppRoutes.home,
          AppRoutes.liveCall,
          AppRoutes.boot,
        ]) {
          expect(appStatusRedirect(state, path), isNull);
        }
      }
    });

    test('a block screen returns to the start page', () {
      for (final state in states) {
        for (final path in appBlockRoutes) {
          expect(appStatusRedirect(state, path), AppRoutes.boot);
        }
      }
    });
  });
}

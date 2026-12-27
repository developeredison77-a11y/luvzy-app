import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/app_status/domain/app_block_policy.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_block.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';

AppStatus _status({
  MaintenanceStatus maintenance = const MaintenanceStatus.off(),
  MigrationStatus migration = const MigrationStatus.off(),
  UpdateStatus update = const UpdateStatus(),
}) => AppStatus(maintenance: maintenance, migration: migration, update: update);

const _maintenanceOn = MaintenanceStatus(
  enabled: true,
  title: 'Down',
  description: 'Back soon',
  restoreMessage: 'About 5 pm',
);
const _migrationOn = MigrationStatus(
  enabled: true,
  appName: 'LUVZY Plus',
  storeUrl: 'https://play.google.com/store/apps/details?id=in.luvzy.app',
);

void main() {
  test('no status or nothing set: no block', () {
    expect(decideAppBlock(null, '1.0.0'), const AppBlockNone());
    expect(decideAppBlock(_status(), '1.0.0'), const AppBlockNone());
  });

  group('precedence', () {
    final everything = _status(
      maintenance: _maintenanceOn,
      migration: _migrationOn,
      update: const UpdateStatus(
        latestVersion: '3.0.0',
        minimumVersion: '2.0.0',
        mode: UpdateMode.mandatory,
      ),
    );

    test('maintenance beats migration, forced and optional update', () {
      expect(
        decideAppBlock(everything, '1.0.0'),
        const AppBlockMaintenance(
          title: 'Down',
          description: 'Back soon',
          restoreMessage: 'About 5 pm',
        ),
      );
    });

    test('migration beats a forced update', () {
      final status = _status(
        migration: _migrationOn,
        update: const UpdateStatus(minimumVersion: '9.0.0'),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockMigration>());
    });

    test('forced update beats an optional one', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '3.0.0',
          minimumVersion: '2.0.0',
        ),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockForcedUpdate>());
    });
  });

  group('versions', () {
    test('installed below minimum_version: forced', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '1.0.10',
          minimumVersion: '1.0.10',
          storeUrl: 'https://play.google.com/x',
          message: 'Please update',
        ),
      );
      expect(
        decideAppBlock(status, '1.0.9'),
        const AppBlockForcedUpdate(
          requiredVersion: '1.0.10',
          storeUrl: 'https://play.google.com/x',
          message: 'Please update',
        ),
      );
      expect(decideAppBlock(status, '1.0.10'), const AppBlockNone());
    });

    test('mandatory mode uses latest_version as the minimum', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '2.0.0',
          minimumVersion: '1.0.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(decideAppBlock(status, '1.5.0'), isA<AppBlockForcedUpdate>());
      expect(decideAppBlock(status, '2.0.0'), const AppBlockNone());
    });

    test('mandatory without a latest version falls back to the minimum', () {
      final status = _status(
        update: const UpdateStatus(
          minimumVersion: '1.5.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(decideAppBlock(status, '1.4.9'), isA<AppBlockForcedUpdate>());
      expect(decideAppBlock(status, '1.5.0'), const AppBlockNone());
    });

    test('optional mode: older than latest is optional, not forced', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '1.0.10',
          storeUrl: 'https://play.google.com/x',
        ),
      );
      expect(
        decideAppBlock(status, '1.0.9'),
        const AppBlockOptionalUpdate(
          latestVersion: '1.0.10',
          storeUrl: 'https://play.google.com/x',
        ),
      );
      expect(decideAppBlock(status, '1.0.10'), const AppBlockNone());
      expect(decideAppBlock(status, '1.1.0'), const AppBlockNone());
    });

    test('an unknown installed or required version never blocks', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '2.0.0',
          minimumVersion: '2.0.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(decideAppBlock(status, null), const AppBlockNone());
      expect(decideAppBlock(status, 'debug'), const AppBlockNone());
      expect(
        decideAppBlock(
          _status(update: const UpdateStatus(minimumVersion: 'soon')),
          '1.0.0',
        ),
        const AppBlockNone(),
      );
    });
  });

  test('a disabled maintenance or migration does not block', () {
    final status = _status(
      maintenance: const MaintenanceStatus(enabled: false, title: 'x'),
      migration: const MigrationStatus(enabled: false, appName: 'y'),
    );
    expect(decideAppBlock(status, '1.0.0'), const AppBlockNone());
  });

  group('update switch', () {
    test('disabled: no forced and no optional update in either mode', () {
      for (final mode in UpdateMode.values) {
        final status = _status(
          update: UpdateStatus(
            enabled: false,
            latestVersion: '3.0.0',
            minimumVersion: '2.0.0',
            mode: mode,
          ),
        );
        expect(decideAppBlock(status, '1.0.0'), const AppBlockNone());
      }
    });

    test('disabled does not hide maintenance or migration', () {
      final status = _status(
        maintenance: _maintenanceOn,
        update: const UpdateStatus(enabled: false, latestVersion: '3.0.0'),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockMaintenance>());
    });

    test('enabled mandatory below latest is forced', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '2.0.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockForcedUpdate>());
    });

    test('enabled optional below latest is optional', () {
      final status = _status(
        update: const UpdateStatus(latestVersion: '2.0.0'),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockOptionalUpdate>());
    });

    test('enabled optional below the minimum is forced', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '3.0.0',
          minimumVersion: '2.0.0',
        ),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockForcedUpdate>());
    });
  });
}

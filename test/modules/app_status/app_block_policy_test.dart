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

    test('the update type decides: optional never blocks, even below the '
        'minimum', () {
      const update = UpdateStatus(
        latestVersion: '3.0.0',
        minimumVersion: '2.0.0',
      );
      expect(
        decideAppBlock(_status(update: update), '1.0.0'),
        const AppBlockOptionalUpdate(latestVersion: '3.0.0'),
      );
    });
  });

  group('versions', () {
    test('mandatory, installed below the version: forced', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '1.0.10',
          minimumVersion: '1.0.10',
          mode: UpdateMode.mandatory,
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

    test('enabled optional below the minimum is still only optional', () {
      final status = _status(
        update: const UpdateStatus(
          latestVersion: '3.0.0',
          minimumVersion: '2.0.0',
        ),
      );
      expect(decideAppBlock(status, '1.0.0'), isA<AppBlockOptionalUpdate>());
      expect(decideAppBlock(status, '2.5.0'), isA<AppBlockOptionalUpdate>());
      expect(decideAppBlock(status, '3.0.0'), const AppBlockNone());
    });

    test('optional with only a minimum version offers that version', () {
      final status = _status(
        update: const UpdateStatus(minimumVersion: '1.2.0', storeUrl: 'u'),
      );
      expect(
        decideAppBlock(status, '1.0.0'),
        const AppBlockOptionalUpdate(latestVersion: '1.2.0', storeUrl: 'u'),
      );
      expect(decideAppBlock(status, '1.2.0'), const AppBlockNone());
    });

    test('mandatory with only a minimum version blocks below it', () {
      final status = _status(
        update: const UpdateStatus(
          minimumVersion: '1.2.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(
        decideAppBlock(status, '1.0.0'),
        const AppBlockForcedUpdate(requiredVersion: '1.2.0'),
      );
    });

    test('disabled beats mandatory with only a minimum version', () {
      final status = _status(
        update: const UpdateStatus(
          enabled: false,
          minimumVersion: '1.2.0',
          mode: UpdateMode.mandatory,
        ),
      );
      expect(decideAppBlock(status, '1.0.0'), const AppBlockNone());
    });

    test('no version set: nothing in either mode', () {
      for (final mode in UpdateMode.values) {
        expect(
          decideAppBlock(_status(update: UpdateStatus(mode: mode)), '1.0.0'),
          const AppBlockNone(),
        );
      }
    });
  });
}

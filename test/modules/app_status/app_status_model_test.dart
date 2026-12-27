import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/app_status/data/models/app_status_model.dart';
import 'package:luvzy_app/modules/app_status/domain/entities/app_status.dart';

void main() {
  test('parses a full answer', () {
    final status = AppStatusModel.fromResponse({
      'data': {
        'android': {
          'maintenance': {
            'enabled': true,
            'title': ' Down ',
            'description': 'Soon',
            'restore_message': 'At 5',
          },
          'migration': {
            'enabled': true,
            'app_name': 'LUVZY Plus',
            'package_id': 'in.luvzy.plus',
            'store_url': 'https://play.google.com/store/apps/details?id=x',
            'title': 'Moved',
            'description': 'Install it',
          },
          'update': {
            'latest_version': '1.2.0',
            'minimum_version': '1.1.0',
            'mode': 'mandatory',
            'store_url': 'https://play.google.com/store/apps/details?id=y',
            'message': 'Update please',
          },
        },
        'website': {'ignored': true},
        'updated_at': '2026-12-24T10:00:00Z',
      },
    });
    expect(status, isNotNull);
    expect(status!.maintenance.enabled, isTrue);
    expect(status.maintenance.title, 'Down');
    expect(status.maintenance.restoreMessage, 'At 5');
    expect(status.migration.appName, 'LUVZY Plus');
    expect(status.migration.packageId, 'in.luvzy.plus');
    expect(status.update.mode, UpdateMode.mandatory);
    expect(status.update.latestVersion, '1.2.0');
    expect(status.update.minimumVersion, '1.1.0');
    expect(status.updatedAt, '2026-12-24T10:00:00Z');
  });

  test('missing sections and odd field types fall back to off / null', () {
    final status = AppStatusModel.fromResponse({
      'data': {
        'android': {
          'maintenance': {'enabled': 'yes', 'title': 5, 'description': ''},
          'migration': 'nope',
          'update': {
            'latest_version': 12,
            'minimum_version': '  ',
            'mode': 'whatever',
          },
        },
      },
    });
    expect(status, isNotNull);
    expect(status!.maintenance, const MaintenanceStatus(enabled: false));
    expect(status.migration, const MigrationStatus.off());
    expect(status.update, const UpdateStatus());
    expect(status.updatedAt, isNull);
  });

  test('an empty android object is an unblocked status', () {
    expect(
      AppStatusModel.fromResponse({
        'data': {'android': <String, Object?>{}},
      }),
      const AppStatus(),
    );
  });

  test('no readable data.android is null', () {
    expect(AppStatusModel.fromResponse({}), isNull);
    expect(AppStatusModel.fromResponse({'data': 'x'}), isNull);
    expect(
      AppStatusModel.fromResponse({
        'data': {'website': <String, Object?>{}},
      }),
      isNull,
    );
  });

  test('update.enabled: missing is true, false is parsed', () {
    AppStatus? parse(Map<String, Object?> update) =>
        AppStatusModel.fromResponse({
          'data': {
            'android': {'update': update},
          },
        });
    expect(parse({'latest_version': '1.2.0'})!.update.enabled, isTrue);
    expect(parse({'enabled': true})!.update.enabled, isTrue);
    final off = parse({
      'enabled': false,
      'latest_version': null,
      'minimum_version': null,
    })!;
    expect(off.update.enabled, isFalse);
    expect(off.update.latestVersion, isNull);
  });
}

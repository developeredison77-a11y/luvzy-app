// How the account payload's `communication` object is read: present, null
// and missing.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/data/models/account_model.dart';
import 'package:luvzy_app/modules/auth/domain/entities/communication_settings.dart';

Map<String, Object?> _user(
  String role, [
  Map<String, Object?> extra = const {},
]) => {'id': 1, 'name': 'Asha', 'profile_type': role, ...extra};

void main() {
  test('a girl reads the three switches', () {
    final account = AccountModel.fromJson(
      _user('girl', {
        'communication': {
          'video_call_enabled': false,
          'audio_call_enabled': true,
          'chat_enabled': false,
        },
      }),
    );
    expect(
      account.communication,
      const CommunicationSettings(videoCall: false, chat: false),
    );
    expect(account.communication!.anyOn, isTrue);
  });

  test('null for a boy', () {
    final account = AccountModel.fromJson(
      _user('boy', {'communication': null}),
    );
    expect(account.communication, isNull);
  });

  test('missing on an older backend means all on for a girl', () {
    final girl = AccountModel.fromJson(_user('girl'));
    expect(girl.communication, const CommunicationSettings());
    final nulled = AccountModel.fromJson(
      _user('girl', {'communication': null}),
    );
    expect(nulled.communication, const CommunicationSettings());
    expect(AccountModel.fromJson(_user('boy')).communication, isNull);
  });

  test('a missing key inside the object counts as on', () {
    final account = AccountModel.fromJson(
      _user('girl', {
        'communication': {'chat_enabled': false},
      }),
    );
    expect(account.communication, const CommunicationSettings(chat: false));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_logger.dart';

void main() {
  test('match tokens, profile keys and excluded keys are never printed', () {
    final body = ApiLogger.redactBody({
      'type': 'video',
      'match_token': 'secret-token',
      'profile_key': 'secret-key',
      'exclude': ['a'],
    });
    expect(body, {
      'type': 'video',
      'match_token': '***',
      'profile_key': '***',
      'exclude': '***',
    });
  });

  test('a profile key inside a photo URL is hidden in a response body', () {
    final redacted = ApiLogger.redactBody(
      '{"data":{"match":{"profile_key":"k1","photo":'
      '"https://x.test/api/v1/home/random-call-profiles/ENCRYPTEDKEY/photo?v=1"'
      '},"orbit":[{"photo":"/home/random-call-profiles/OTHERKEY/photo"}]}}',
    );
    expect(redacted, isNot(contains('ENCRYPTEDKEY')));
    expect(redacted, isNot(contains('OTHERKEY')));
    expect(redacted, contains('random-call-profiles/***/photo?v=1'));
  });
}

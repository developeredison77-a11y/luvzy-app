import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/realtime/realtime_resource.dart';

void main() {
  test('app_status is a known realtime resource', () {
    expect(RealtimeResource.fromWire('app_status'), RealtimeResource.appStatus);
    expect(RealtimeResource.fromWire('unknown_thing'), isNull);
  });
}

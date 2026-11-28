import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/presentation/widgets/peer_avatar.dart';
import 'package:luvzy_app/features/discovery/presentation/widgets/member_photo.dart';
import 'package:luvzy_app/features/session/session_controller.dart';

import 'support/fakes.dart';

Future<Map<String, String>> _imageHeaders(
  WidgetTester tester,
  Widget child,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        customerApiProvider.overrideWithValue(
          testApi(FakeTransport(), tokens: MemoryTokenStore('tok')),
        ),
        sessionControllerProvider.overrideWith(FixedSession.new),
      ],
      child: MaterialApp(
        home: Scaffold(body: SizedBox(width: 80, height: 80, child: child)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  final image = tester.widget<Image>(find.byType(Image));
  return (image.image as NetworkImage).headers ?? const {};
}

void main() {
  const apiPhoto = 'https://api.test/api/v1/home/profiles/9/photo';
  const foreignPhoto = 'https://cdn.example.com/a.png';

  testWidgets('PeerAvatar sends the token to the API host only', (
    tester,
  ) async {
    expect(
      await _imageHeaders(
        tester,
        const PeerAvatar(name: 'A', photoUrl: apiPhoto),
      ),
      containsPair('authorization', 'Bearer tok'),
    );
    expect(
      await _imageHeaders(
        tester,
        const PeerAvatar(name: 'A', photoUrl: foreignPhoto),
      ),
      isEmpty,
    );
  });

  testWidgets('MemberPhoto sends the token to the API host only', (
    tester,
  ) async {
    expect(
      await _imageHeaders(
        tester,
        const MemberPhoto(name: 'A', photoUrl: apiPhoto),
      ),
      containsPair('authorization', 'Bearer tok'),
    );
    expect(
      await _imageHeaders(
        tester,
        const MemberPhoto(name: 'A', photoUrl: foreignPhoto),
      ),
      isEmpty,
    );
  });
}

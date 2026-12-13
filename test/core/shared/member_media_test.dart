import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../helpers/pump_app.dart';

Future<Map<String, String>> _imageHeaders(
  WidgetTester tester,
  Widget child,
) async {
  await pumpApp(
    tester,
    SizedBox(width: 80, height: 80, child: child),
    mediaAuth: testMediaAuth(token: 'tok'),
  );
  await tester.pump();
  await tester.pump();
  final image = tester.widget<Image>(find.byType(Image));
  return (image.image as NetworkImage).headers ?? const {};
}

void main() {
  const apiPhoto = 'https://api.test/api/v1/home/profiles/9/photo';
  const foreignPhoto = 'https://cdn.example.com/a.png';

  testWidgets('MemberAvatar sends the token to the API host only', (
    tester,
  ) async {
    expect(
      await _imageHeaders(
        tester,
        const MemberAvatar(name: 'A', photoUrl: apiPhoto),
      ),
      containsPair('authorization', 'Bearer tok'),
    );
    expect(
      await _imageHeaders(
        tester,
        const MemberAvatar(name: 'A', photoUrl: foreignPhoto),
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

  testWidgets(
    'MemberAvatar loads the new versioned URL when an approved photo replaces the old one',
    (tester) async {
      const v1 = '$apiPhoto?v=aaaaaaaaaaaa';
      const v2 = '$apiPhoto?v=bbbbbbbbbbbb';
      final photoUrl = ValueNotifier<String>(v1);
      addTearDown(photoUrl.dispose);

      await pumpApp(
        tester,
        SizedBox(
          width: 80,
          height: 80,
          child: ValueListenableBuilder<String>(
            valueListenable: photoUrl,
            builder: (_, url, _) => MemberAvatar(name: 'A', photoUrl: url),
          ),
        ),
        mediaAuth: testMediaAuth(token: 'tok'),
      );
      await tester.pump();
      await tester.pump();
      String shownUrl() =>
          (tester.widget<Image>(find.byType(Image)).image as NetworkImage).url;
      expect(shownUrl(), v1);

      // The realtime refresh delivers the approved picture's new URL.
      photoUrl.value = v2;
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(shownUrl(), v2);
    },
  );
}

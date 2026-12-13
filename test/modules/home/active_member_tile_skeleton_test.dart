import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/active_member_tile.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_skeleton.dart';

/// The Active strip's tile skeleton draws the same action row as the loaded
/// tile: a girl sees boys' cards (interest pill + chat), a boy sees girls'
/// cards (heart + video, audio and chat).
void main() {
  ProfileCardSkeleton bones(WidgetTester tester) =>
      tester.widget<ProfileCardSkeleton>(find.byType(ProfileCardSkeleton));

  Future<void> pump(WidgetTester tester, {required bool forGirl}) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(child: ActiveMemberTileSkeleton(forGirl: forGirl)),
          ),
        ),
      );

  testWidgets('a girl viewer: Online pill, interest pill and chat', (
    tester,
  ) async {
    await pump(tester, forGirl: true);
    final skeleton = bones(tester);
    expect(skeleton.interest, isTrue);
    expect(skeleton.actionCount, 2);
    expect(skeleton.onlinePill, isTrue);
    expect(skeleton.favourite, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a boy viewer: Online pill, heart and three round buttons', (
    tester,
  ) async {
    await pump(tester, forGirl: false);
    final skeleton = bones(tester);
    expect(skeleton.interest, isFalse);
    expect(skeleton.actionCount, 3);
    expect(skeleton.onlinePill, isTrue);
    expect(skeleton.favourite, isTrue);
    expect(tester.takeException(), isNull);
  });
}

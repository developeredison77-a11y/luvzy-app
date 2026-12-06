import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/style/app_colors.dart';
import 'package:luvzy_app/shared/style/palette.dart';
import 'package:luvzy_app/shared/style/text_styles.dart';
import 'package:luvzy_app/shared/widgets/app_card.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';
import 'package:luvzy_app/shared/widgets/page_scroll.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('shared card and member avatar render with accessible content', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(
      tester,
      const Center(
        child: AppCard(
          child: Row(
            children: [
              MemberAvatar(name: 'Ananya', size: 44),
              SizedBox(width: 10),
              Text('Ananya, 26'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Ananya, 26'), findsOneWidget);
    expect(find.byType(MemberAvatar), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Photo of Ananya')), findsOneWidget);
    expect(Palette.background, const Color(0xFF090B18));
    final context = tester.element(find.byType(AppCard));
    expect(AppColors.of(context).background, Palette.background);
    expect(
      Theme.of(context).textTheme.bodyMedium?.fontFamily,
      Styles.quicksand,
    );
    semantics.dispose();
  });

  testWidgets('gradient button exposes its label and responds to taps', (
    tester,
  ) async {
    var tapped = false;
    await pumpApp(
      tester,
      Center(
        child: GradientButton(
          label: 'Continue',
          onPressed: () => tapped = true,
        ),
      ),
    );
    await tester.tap(find.text('Continue'));
    expect(tapped, isTrue);
  });

  testWidgets('AppToast shows one toast at a time and never a SnackBar', (
    tester,
  ) async {
    await pumpApp(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () {
            AppToast.error(context, 'First');
            AppToast.success(context, 'Second');
          },
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(AppToast.displayDuration);
    await tester.pumpAndSettle();
    expect(find.text('Second'), findsNothing);
  });

  group('AppToast tap and tagged dismiss', () {
    late BuildContext ctx;

    Future<void> pumpHost(WidgetTester tester) async {
      await pumpApp(
        tester,
        Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox();
          },
        ),
      );
    }

    tearDown(AppToast.dismiss);

    testWidgets('onTap invokes the callback and hides the toast', (
      tester,
    ) async {
      var taps = 0;
      await pumpHost(tester);
      AppToast.show(ctx, 'Tap me', onTap: () => taps++, tag: 'wallet');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Tap me'));
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(find.text('Tap me'), findsNothing);
    });

    testWidgets('dismiss(tag) removes only a toast with that tag', (
      tester,
    ) async {
      await pumpHost(tester);
      AppToast.show(ctx, 'Tagged', tag: 'a');
      await tester.pump(const Duration(milliseconds: 300));

      AppToast.dismiss(tag: 'b');
      await tester.pump();
      expect(find.text('Tagged'), findsOneWidget);

      AppToast.dismiss(tag: 'a');
      await tester.pump();
      expect(find.text('Tagged'), findsNothing);
    });

    testWidgets('dismiss(tag) leaves an untagged toast', (tester) async {
      await pumpHost(tester);
      AppToast.info(ctx, 'Plain');
      await tester.pump(const Duration(milliseconds: 300));
      AppToast.dismiss(tag: 'a');
      await tester.pump();
      expect(find.text('Plain'), findsOneWidget);
      await tester.pump(AppToast.displayDuration);
      await tester.pumpAndSettle();
    });

    testWidgets('untagged show and dismiss behave as before', (tester) async {
      await pumpHost(tester);
      AppToast.info(ctx, 'Plain');
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Plain'), findsOneWidget);
      AppToast.dismiss();
      await tester.pump();
      expect(find.text('Plain'), findsNothing);

      AppToast.show(ctx, 'Tagged', tag: 'a');
      await tester.pump(const Duration(milliseconds: 300));
      AppToast.dismiss();
      await tester.pump();
      expect(find.text('Tagged'), findsNothing);
    });
  });
  testWidgets('eyebrows are upper-cased in English only', (tester) async {
    await pumpApp(tester, const Eyebrow('Your space'));
    expect(find.text('YOUR SPACE'), findsOneWidget);
    await pumpApp(
      tester,
      const Eyebrow('നിങ്ങളുടെ ഇടം'),
      locale: const Locale('ml'),
    );
    expect(find.text('നിങ്ങളുടെ ഇടം'), findsOneWidget);
  });
}

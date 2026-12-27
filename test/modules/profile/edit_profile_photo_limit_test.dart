// A photo over the published size limit is refused with the limit in the toast.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/profile/domain/entities/profile_photo.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/bloc/edit_profile_event.dart';
import 'package:luvzy_app/modules/profile/edit_profile/presentation/pages/edit_profile_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    profileRoutes(kit, uploadLimits: uploadLimitsJson());
  });

  tearDown(() async {
    AppToast.dismiss();
    await profile.dispose();
    await kit.dispose();
  });

  testWidgets('a too-large photo toast reads "under 10 MB"', (tester) async {
    useTallScreen(tester);
    await pumpRouted(
      tester,
      mediaAuth: profile.mediaAuth,
      initial: AppRoutes.editProfile,
      routes: [
        GoRoute(
          path: AppRoutes.editProfile,
          builder: (context, state) => BlocProvider<EditProfileBloc>(
            create: (_) =>
                profile.editProfileBloc()..add(const EditProfileStarted()),
            child: Scaffold(
              body: EditProfilePage(
                pickPhoto: () async => const ProfilePhotoFile(
                  path: 'x',
                  filename: 'x.jpg',
                  length: 10 * 1024 * 1024 + 1,
                ),
              ),
            ),
          ),
        ),
        stubRoute(AppRoutes.myProfile, 'my-profile-stub'),
      ],
    );
    await tester.tap(find.text(appText.profileEditPhotoChange));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Choose a photo under 10 MB.'), findsOneWidget);
    await settleToasts(tester);
  });
}

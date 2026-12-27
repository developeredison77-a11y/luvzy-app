// The "Add a photo or video" hint lists the formats the server accepts, and
// the fallback list when an older server does not publish them.
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_event.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_bloc.dart';
import 'package:luvzy_app/modules/stories/create/presentation/pages/create_story_page.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_file.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/profile/profile_kit.dart' show uploadLimitsJson;
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
  });
  tearDown(() async {
    AppToast.dismiss();
    await stories.dispose();
    await kit.dispose();
  });

  // A too-large photo leaves the page on its drop view, where the hint is.
  Future<void> pumpDropView(
    WidgetTester tester,
    Map<String, Object?> settings,
  ) async {
    stories.replyStories(settings: settings);
    final dir = Directory.systemTemp.createTempSync('luvzy_hint');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps the file open a little longer.
      }
    });
    final path = '${dir.path}${Platform.pathSeparator}big.jpg';
    File(path).writeAsBytesSync(List.filled(2 * 1024 * 1024 + 1, 0));
    final picker = FakeStoryMediaPicker(
      StoryMediaFile(
        path: path,
        filename: 'big.jpg',
        kind: StoryMedia.image,
        sizeBytes: 2 * 1024 * 1024 + 1,
      ),
    );
    useTallScreen(tester);
    final router = await pumpRouted(
      tester,
      mediaAuth: stories.mediaAuth,
      initial: '/home',
      routes: [
        stubRoute('/home', 'home'),
        GoRoute(
          path: '/create',
          builder: (context, state) => BlocProvider<CreateStoryBloc>(
            create: (_) =>
                stories.createBloc(picker)
                  ..add(const CreateStoryStarted(openGallery: true)),
            child: const CreateStoryPage(),
          ),
        ),
      ],
    );
    // ignore: discarded_futures
    router.push<void>('/create');
    await tester.pumpAndSettle();
  }

  testWidgets('without published lists the hint names today\'s formats', (
    tester,
  ) async {
    await pumpDropView(tester, {
      'enabled': true,
      'max_image_bytes': 2 * 1024 * 1024,
    });
    expect(
      find.text('Photos: JPG, PNG or WebP. Videos: MP4 or WebM.'),
      findsOneWidget,
    );
  });

  testWidgets('with the server\'s lists the hint shows them, GIF and HEIC', (
    tester,
  ) async {
    await pumpDropView(tester, {
      'enabled': true,
      'max_image_bytes': 2 * 1024 * 1024,
      'upload_limits': uploadLimitsJson(maxImageBytes: 2 * 1024 * 1024),
    });
    expect(
      find.text('Photos: JPG, PNG, WebP, GIF or HEIC. Videos: MP4 or WebM.'),
      findsOneWidget,
    );
  });
}

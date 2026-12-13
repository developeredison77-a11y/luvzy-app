// Port of the grouping scenario of test/stories_test.dart (StoriesNotifier:
// groups other authors, followed first, own kept separate) at the domain
// level.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/stories/data/models/stories_models.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_group.dart';

import '../../fakes/stories/stories_kit.dart';

Story _story(
  int id,
  int authorId,
  String author, {
  bool mine = false,
  bool viewed = false,
  bool following = false,
  String status = 'approved',
}) => StoriesModels.story(
  storyJson(
    id,
    authorId,
    author,
    mine: mine,
    viewed: viewed,
    following: following,
    status: status,
  ),
);

void main() {
  test('groups other authors, puts favourites first and leaves own out', () {
    final groups = StoryGroup.fromFeed([
      _story(1, 9, 'Ana'),
      _story(2, 8, 'Mira', following: true, viewed: true),
      _story(3, 9, 'Ana'),
      _story(4, 1, 'Test User', mine: true),
    ]);
    expect(groups.map((g) => g.author.name), ['Mira', 'Ana']);
    expect(groups[1].stories.map((s) => s.id), [1, 3]);
    expect(groups[0].viewed, isTrue);
    expect(groups[1].viewed, isFalse);
    expect(groups[0].favourite, isTrue);
    expect(groups.any((g) => g.stories.any((s) => s.isMine)), isFalse);
  });

  test('a group counts as viewed only when every story was seen', () {
    final group = StoryGroup.fromFeed([
      _story(1, 9, 'Ana', viewed: true),
      _story(2, 9, 'Ana'),
    ]).single;
    expect(group.viewed, isFalse);
  });

  test('own live stories keep approved and pending, oldest first', () {
    final own = StoryGroup.ownLive([
      _story(5, 1, 'Me', mine: true),
      _story(4, 1, 'Me', mine: true, status: 'pending'),
      _story(3, 1, 'Me', mine: true, status: 'rejected'),
      _story(2, 1, 'Me', mine: true, status: 'expired'),
    ]);
    expect(own!.stories.map((s) => s.id), [4, 5]);
  });

  test('no live own story gives no group', () {
    expect(
      StoryGroup.ownLive([_story(2, 1, 'Me', mine: true, status: 'removed')]),
      isNull,
    );
    expect(StoryGroup.ownLive(const []), isNull);
  });
}

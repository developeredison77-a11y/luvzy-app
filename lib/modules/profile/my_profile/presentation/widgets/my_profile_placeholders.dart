import '../../../../ratings/domain/entities/host_rating.dart';
import '../../../domain/entities/my_profile.dart';
import '../../../domain/entities/profile_photo.dart';
import '../bloc/my_profile_state.dart';

/// Layout-only content for the My profile loading skeleton: the page draws its
/// real widgets with this profile and a `PageSkeleton` paints them as bones.
/// Nothing here is ever shown as content; it gives text the length real text
/// has. The photo URL is null, so no request is made.
abstract final class MyProfilePlaceholders {
  /// The shape of the profile the page drew last (which optional parts it
  /// has), so the next load's skeleton has the same lines. Only the shape is
  /// kept, none of the member's text.
  static ({bool bio, int interests, bool occupation, bool city, bool pending})?
  _shape;

  /// Called with the loaded page.
  static void remember(MyProfileLoaded state) {
    final profile = state.profile;
    _shape = (
      bio: profile.bio.isNotEmpty,
      interests: profile.interests.length,
      occupation: profile.occupation.isNotEmpty,
      city: profile.city.isNotEmpty,
      pending: state.photoReview == PhotoReview.pending,
    );
  }

  static const _interests = [
    'Travel',
    'Music',
    'Photography',
    'Cooking',
    'Movies',
    'Fitness',
    'Reading',
    'Dancing',
  ];

  /// The loaded page of a host ([girl]) or a boy: the last drawn shape, else
  /// a complete profile.
  static MyProfileLoaded loaded({required bool girl}) {
    final shape = _shape;
    final interests = shape?.interests ?? 4;
    return MyProfileLoaded(
      profile: MyProfile(
        id: 0,
        name: 'Aadhya Nair',
        role: girl ? MyProfile.roleGirl : 'boy',
        dateOfBirth: DateTime(2000, 6, 15),
        city: shape == null || shape.city ? 'Bengaluru' : '',
        bio: shape == null || shape.bio
            ? 'Coffee, long walks and old Hindi songs. I love travelling to '
                  'small towns, trying street food and good conversations.'
            : '',
        occupation: shape == null || shape.occupation ? 'Product designer' : '',
        interests: [
          for (var i = 0; i < interests; i++) _interests[i % _interests.length],
        ],
      ),
      photoReview: shape?.pending == true
          ? PhotoReview.pending
          : PhotoReview.approved,
      online: true,
      ratings: girl
          ? const RatingsSummary(
              average: 4.5,
              total: 12,
              distribution: {1: 0, 2: 0, 3: 1, 4: 4, 5: 7},
            )
          : null,
    );
  }
}

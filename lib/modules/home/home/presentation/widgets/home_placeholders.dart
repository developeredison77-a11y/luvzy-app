import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/entities/member_profile.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../../../../host_plans/domain/entities/host_plan.dart';
import '../../../../spotlight/domain/entities/featured_member.dart';
import '../../../../spotlight/domain/entities/spotlight_settings.dart';
import '../../../../wallet/domain/entities/coin_package.dart';
import '../../../domain/entities/home_promo.dart';
import '../../../domain/entities/home_spotlight.dart';

/// Layout-only content for Home's loading skeletons: the sections draw their
/// real widgets with these values and a page skeleton paints them as bones.
/// This is not mock data: nothing here is ever shown as content, it only
/// gives text the length real text has (names, cities, counts, a bio), so
/// every bone has the width and height of the loaded line.
///
/// Photo URLs are null, so no request is made.
abstract final class HomePlaceholders {
  static const _names = ['Aadhya Nair', 'Meera', 'Kavya Iyer', 'Diya', 'Naina'];
  static const _cities = ['Mumbai', 'Delhi', 'Pune', 'Kochi', 'Jaipur'];

  /// A two digit count, the usual length of "members online".
  static const count = 12;

  /// Members online, as many as fill a wide phone's strip.
  static ActiveProfiles active() => ActiveProfiles(
    online: count,
    profiles: [
      for (var i = 0; i < 4; i++)
        ActiveProfile(
          profileKey: 'placeholder-$i',
          id: -(i + 1),
          name: _names[i],
          age: 22 + i * 2,
          videoEnabled: true,
          audioEnabled: true,
          chatEnabled: true,
          verified: i != 1,
        ),
    ],
  );

  /// The newest likes: two rows of the two column grid.
  static ReceivedLikesPage likes() => ReceivedLikesPage(
    currentPage: 1,
    lastPage: 1,
    total: count,
    items: [
      for (var i = 0; i < 4; i++)
        ReceivedLike(
          likedYou: true,
          interestedInYou: false,
          likedBack: false,
          receivedAt: DateTime.now().subtract(const Duration(hours: 1)),
          profile: MemberProfile(
            id: -(i + 1),
            name: _names[i],
            age: 22 + i * 2,
            city: _cities[i],
            online: i.isEven,
            verified: i != 1,
          ),
        ),
    ],
  );

  /// A boy's coin packs, as many as the card shows, each with a badge and a
  /// price of real length, so the loading card matches.
  static List<CoinPackage> coinPacks() => [
    for (var i = 0; i < 3; i++)
      CoinPackage(
        id: -(i + 1),
        code: 'placeholder-$i',
        name: 'Pack',
        coins: 500 * (i + 1),
        bonusCoins: 0,
        totalCoins: 500 * (i + 1),
        priceMinor: 49900 * (i + 1),
        currency: 'INR',
        label: 'Popular',
      ),
  ];

  /// A girl's plan rates, shaped like a real plan so the loading card matches.
  static HomePlanRatesPromo planRates() => const HomePlanRatesPromo(
    planName: 'Friendly',
    earnings: HostPlanEarnings(
      chatPackage: 200,
      audioMinute: 400,
      videoMinute: 600,
    ),
    chatMessageLimit: 20,
  );

  /// Today's featured member with a bio and interests; a boy can also book.
  static HomeSpotlight spotlight({required bool forGirl}) => HomeSpotlight(
    today: DateTime.now().toIso8601String().substring(0, 10),
    featured: const FeaturedMember(
      id: -1,
      bookingReference: 'placeholder',
      name: 'Aadhya Nair',
      age: 25,
      city: 'Bengaluru',
      bio: 'Coffee, long walks and old Hindi songs. I love good conversations.',
      online: true,
      verified: true,
      dates: [],
      interests: ['Travel', 'Music', 'Cooking'],
    ),
    settings: SpotlightSettings(
      enabled: true,
      visible: true,
      pricing: SpotlightPricing(
        oneDay: 0,
        threeDay: 0,
        sevenDay: 0,
        customPerDay: 0,
      ),
      minimumDays: 1,
      maximumDays: 7,
      advanceDays: 30,
      timezone: 'Asia/Kolkata',
      cancellationPolicy: '',
      canBook: !forGirl,
    ),
  );
}

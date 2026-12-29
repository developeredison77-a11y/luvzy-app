import 'package:luvzy_app/core/api/dio_api_client.dart' show clientPlatformName;
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_active_profiles.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_member_detail.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_active_profile_like.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_member_interested.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/home/domain/usecases/get_home_likes.dart';
import 'package:luvzy_app/modules/home/domain/usecases/get_home_promo.dart';
import 'package:luvzy_app/modules/home/domain/usecases/get_home_spotlight.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/host_plans/data/datasources/host_plans_remote_data_source.dart';
import 'package:luvzy_app/modules/host_plans/data/repositories/host_plans_repository_impl.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_current_host_plan.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_profile_changes.dart';
import 'package:luvzy_app/modules/spotlight/data/datasources/spotlight_remote_data_source.dart';
import 'package:luvzy_app/modules/spotlight/data/repositories/spotlight_repository_impl.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_current_spotlight.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_availability.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_bookings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/get_spotlight_settings.dart';
import 'package:luvzy_app/modules/spotlight/domain/usecases/watch_spotlight_changes.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/query_play_products.dart';

import '../core/fake_http_adapter.dart';
import '../discovery/discovery_kit.dart';
import '../shell/shell_kit.dart';
import '../stories/stories_kit.dart';
import '../support/module_test_kit.dart';
import '../wallet/wallet_kit.dart';

/// One member online now as `GET /home/active-profiles` sends it.
Map<String, Object?> activeJson(
  String key, {
  int? id,
  String name = 'Ana',
  int? age = 24,
  bool video = true,
  bool audio = true,
  bool chat = true,
  bool paid = true,
  int? videoRate = 9,
  int? audioRate = 15,
  bool liked = false,
  bool verified = true,
}) => {
  'profile_key': key,
  if (id != null) 'id': id,
  'name': name,
  'age': age,
  'photo': null,
  'liked': liked,
  'interested': false,
  'video_call_enabled': video,
  'audio_call_enabled': audio,
  'chat_enabled': chat,
  'is_paid_host': paid,
  'coins_per_minute_video': videoRate,
  'coins_per_minute_audio': audioRate,
  'verified': verified,
};

/// Today's featured member as `GET /spotlight/current` sends it.
Map<String, Object?> featuredJson({
  int id = 5,
  String name = 'Riya',
  bool online = true,
  List<String> interests = const ['Music', 'Travel', 'Food', 'Hiking'],
}) => {
  'id': id,
  'booking_reference': 'SPL-1',
  'name': name,
  'age': 25,
  'city': 'Goa',
  'bio': 'Sunsets and long walks.',
  'work': 'Designer',
  'interests': interests,
  'online': online,
  'verified': true,
  'photo': null,
  'dates': ['2026-12-03'],
};

/// A coin pack as `GET /wallet/packages` sends it ([label]: the admin's
/// promotional badge).
Map<String, Object?> packJson(
  int id,
  int coins,
  int priceMinor, {
  String? label,
  String? playProductId,
}) => {
  'play_product_id': playProductId,
  'id': id,
  'code': 'pack-$id',
  'name': 'Pack $id',
  'coins': coins,
  'bonus_coins': 0,
  'total_coins': coins,
  'price_minor': priceMinor,
  'currency': 'INR',
  'label': label,
};

/// A host plan as `GET /host/plans/current` sends it under `plan`.
Map<String, Object?> hostPlanJson({
  String name = 'Gold',
  int video = 600,
  int audio = 400,
  int chat = 150,
  int messages = 10,
}) => {
  'id': 2,
  'name': name,
  'slug': name.toLowerCase(),
  'is_default': false,
  'chat_message_limit': messages,
  'chat_coins_per_package': 5,
  'audio_coins_per_minute': 10,
  'video_coins_per_minute': 20,
  'earnings_paise': {
    'chat_package': chat,
    'audio_minute': audio,
    'video_minute': video,
  },
};

/// A Spotlight booking as `GET /spotlight/bookings` sends it.
Map<String, Object?> bookingJson(
  List<String> dates, {
  String status = 'confirmed',
}) => {
  'reference': 'SPL-9',
  'dates': dates,
  'day_count': dates.length,
  'package': 'one_day',
  'coins_charged': 40,
  'status': status,
  'payment_status': 'paid',
  'created_at': '2026-12-01T10:00:00+00:00',
};

/// The fixed "now" of the Home tests (today is 2026-12-03).
final homeNow = DateTime.utc(2026, 12, 3, 10);

/// The Home page wired over [kit]'s fake API and realtime hub: the shell
/// kit's account and unread chats, and the real discovery, spotlight and
/// chat repositories, plus the stories kit for the rail. The fake server
/// answers from the public fields, so a test changes them and pushes the
/// realtime update that makes the page reload.
class HomeKit {
  HomeKit(this.kit, {String role = 'boy', this.checkoutEnabled = false})
    : shell = ShellKit(kit, role: role),
      stories = StoriesKit(kit) {
    discovery = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    spotlight = SpotlightRepositoryImpl(
      SpotlightRemoteDataSource(kit.api),
      kit.hub,
    );
    hostPlans = HostPlansRepositoryImpl(
      HostPlansRemoteDataSource(kit.api),
      kit.hub,
    );
    stories.replyStories();
    kit.adapter
      ..on('GET', '/wallet', (_) {
        return FakeResponse.json(200, {
          'data': {
            'balance': shell.balance,
            'payments': {
              'enabled': paymentsEnabled,
              if (playBillingEnabled) ...{
                'platform': 'android',
                'play_billing': {
                  'enabled': true,
                  'obfuscated_account_id': 'acc',
                },
              },
            },
          },
        });
      })
      ..on('GET', '/wallet/packages', (_) {
        return FakeResponse.json(200, {'data': packs});
      })
      ..on('GET', '/host/plans/current', (_) {
        if (hostPlanStatus != 200) {
          return FakeResponse.json(hostPlanStatus, {'message': 'No.'});
        }
        return FakeResponse.json(200, {
          'data': {'plan': hostPlan, 'change_interval_days': 7},
        });
      })
      ..on('GET', '/home/active-profiles', (_) {
        if (failActive != null) return failActive!;
        return FakeResponse.json(200, {'data': active, 'online_count': online});
      })
      ..on('GET', '/home/likes-received', (_) {
        if (failLikes != null) return failLikes!;
        return FakeResponse.json(200, {
          'data': likes,
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'total': likesTotal ?? likes.length,
          },
        });
      })
      ..on('GET', '/spotlight/current', (_) {
        if (failFeatured) {
          return FakeResponse.json(500, {'message': 'Boom.'});
        }
        return FakeResponse.json(200, {'data': featured});
      })
      ..on('GET', '/spotlight', (_) {
        if (failSettings) {
          return FakeResponse.json(500, {'message': 'Boom.'});
        }
        return FakeResponse.json(200, {
          'enabled': spotlightEnabled,
          'visible': spotlightVisible,
          'can_book': canBook,
          'timezone': 'Asia/Kolkata',
          'minimum_days': 1,
          'maximum_days': 7,
          'advance_days': 30,
          'cancellation_policy': '',
          'pricing': {
            'one_day': 40,
            'three_day': 100,
            'seven_day': 200,
            'custom_per_day': 40,
          },
        });
      })
      ..on('GET', '/spotlight/bookings', (_) {
        return FakeResponse.json(200, {'data': bookings});
      })
      ..on('GET', '/spotlight/availability', (_) {
        return FakeResponse.json(200, {
          'data': [
            {'date': '2026-12-02', 'status': 'past'},
            {'date': '2026-12-03', 'status': 'reserved'},
            {'date': '2026-12-04', 'status': 'available'},
          ],
        });
      })
      ..on('GET', '/home/profiles/5', (_) {
        return FakeResponse.json(200, {
          'data': memberJson(5, 'Riya', role: roleOfFeatured),
          'liked': featuredLiked,
          'interest_sent': featuredInterestSent,
        });
      })
      ..on('PUT', '/home/interactions/5', (request) {
        if (failInteraction) {
          return FakeResponse.json(403, {'message': 'Not allowed.'});
        }
        return FakeResponse.json(200, {'active': request.json['active']});
      });
    for (final key in const ['k1', 'k2']) {
      kit.adapter.on('PUT', '/home/active-profiles/$key/like', (request) {
        if (failLike) {
          return FakeResponse.json(403, {'message': 'Not allowed.'});
        }
        return FakeResponse.json(200, {'active': request.json['active']});
      });
    }
  }

  final ModuleTestKit kit;
  final ShellKit shell;
  final StoriesKit stories;
  late final DiscoveryRepositoryImpl discovery;
  late final SpotlightRepositoryImpl spotlight;
  late final HostPlansRepositoryImpl hostPlans;

  /// The build's in-app checkout switch (the boy's promo needs it on).
  final bool checkoutEnabled;

  /// What the promo reads: the payments state, the coin packs, and the
  /// girl's current plan (null: none) or the status refusing it.
  bool paymentsEnabled = true;

  /// The server sells through Google Play (Android).
  bool playBillingEnabled = false;
  List<Map<String, Object?>> packs = [];
  Map<String, Object?>? hostPlan;
  int hostPlanStatus = 200;

  /// The members online now.
  List<Map<String, Object?>> active = [activeJson('k1', id: 9)];
  int online = 7;

  /// The members who liked the viewer, and the total the server reports
  /// (the list length when null).
  List<Map<String, Object?>> likes = [likeJson(21, 'Mira')];
  int? likesTotal;

  /// Today's featured member (null: nobody), and the viewer's own
  /// Spotlight state.
  Map<String, Object?>? featured;
  String roleOfFeatured = 'boy';
  bool featuredLiked = false;
  bool featuredInterestSent = false;
  List<Map<String, Object?>> bookings = [];
  bool spotlightEnabled = true;
  bool spotlightVisible = true;
  bool canBook = true;

  /// When set, the matching request answers this instead.
  FakeResponse? failActive;
  FakeResponse? failLikes;
  bool failFeatured = false;
  bool failSettings = false;
  bool failLike = false;
  bool failInteraction = false;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  /// Google Play as the Home page asks it for prices.
  final play = FakePlayBilling();

  /// The promo use case as the Home page wires it.
  GetHomePromo get promo => GetHomePromo(
    wallet: GetWalletSummary(shell.wallet),
    packages: GetCoinPackages(shell.wallet),
    currentPlan: GetCurrentHostPlan(hostPlans),
    checkoutEnabled: checkoutEnabled,
    platformName: clientPlatformName,
  );

  HomeBloc homeBloc({
    AppLifecycle? lifecycle,
    bool Function()? reopenPending,
  }) => HomeBloc(
    lifecycle: lifecycle,
    reopenPending: reopenPending,
    queryPlayProducts: QueryPlayProducts(play, userChoiceEnabled: () => false),
    getMyProfile: shell.profile.getMyProfile,
    watchProfileChanges: WatchProfileChanges(shell.profile.repository),
    getActiveProfiles: GetActiveProfiles(discovery),
    setLike: SetActiveProfileLike(discovery),
    watchDiscoveryChanges: WatchDiscoveryChanges(discovery),
    getLikes: GetHomeLikes(discovery),
    getPromo: promo,
    getSpotlight: GetHomeSpotlight(
      current: GetCurrentSpotlight(spotlight),
      settings: GetSpotlightSettings(spotlight),
      bookings: GetSpotlightBookings(spotlight),
      availability: GetSpotlightAvailability(spotlight),
      now: () => homeNow,
    ),
    watchSpotlightChanges: WatchSpotlightChanges(spotlight),
    getMemberDetail: GetMemberDetail(discovery),
    setMemberInterested: SetMemberInterested(discovery),
  );

  StoriesRailBloc railBloc() => stories.railBloc();

  Future<void> dispose() async {
    await stories.dispose();
    await shell.dispose();
  }
}

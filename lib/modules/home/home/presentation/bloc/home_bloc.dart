import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../../../../core/errors/failure.dart';
import '../../../../../core/lifecycle/app_lifecycle.dart';
import '../../../../discovery/domain/entities/active_profile.dart';
import '../../../../discovery/domain/entities/member_profile.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../../../../discovery/domain/usecases/get_active_profiles.dart';
import '../../../../discovery/domain/usecases/get_member_detail.dart';
import '../../../../discovery/domain/usecases/set_active_profile_like.dart';
import '../../../../discovery/domain/usecases/set_member_interested.dart';
import '../../../../discovery/domain/usecases/watch_discovery_changes.dart';
import '../../../../profile/domain/entities/my_profile.dart';
import '../../../../profile/domain/usecases/get_my_profile.dart';
import '../../../../profile/domain/usecases/watch_profile_changes.dart';
import '../../../../wallet/domain/entities/coin_package.dart';
import '../../../../wallet/domain/entities/payments_info.dart';
import '../../../../wallet/domain/entities/play_checkout.dart';
import '../../../../wallet/domain/services/play_billing.dart';
import '../../../../wallet/domain/usecases/query_play_products.dart';
import '../../../../spotlight/domain/entities/featured_member.dart';
import '../../../../spotlight/domain/usecases/watch_spotlight_changes.dart';
import '../../../domain/entities/home_promo.dart';
import '../../../domain/entities/home_spotlight.dart';
import '../../../domain/usecases/get_home_likes.dart';
import '../../../domain/usecases/get_home_promo.dart';
import '../../../domain/usecases/get_home_spotlight.dart';
import 'home_event.dart';
import 'home_state.dart';

/// The Home page: the member's profile (name and role) and, each loading,
/// failing and refreshing on its own, the members online now, who liked the
/// member, the Spotlight and the promo card (coin packs or plan rates; read
/// when the page loads and on pull to refresh, never on realtime hints).
/// Follows realtime changes. A section keeps its last content when a background reload
/// fails.
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({
    required GetMyProfile getMyProfile,
    required WatchProfileChanges watchProfileChanges,
    required GetActiveProfiles getActiveProfiles,
    required SetActiveProfileLike setLike,
    required WatchDiscoveryChanges watchDiscoveryChanges,
    required GetHomeLikes getLikes,
    required GetHomePromo getPromo,
    required GetHomeSpotlight getSpotlight,
    required WatchSpotlightChanges watchSpotlightChanges,
    required GetMemberDetail getMemberDetail,
    required SetMemberInterested setMemberInterested,
    AppLifecycle? lifecycle,
    bool Function()? reopenPending,
    QueryPlayProducts? queryPlayProducts,
    bool playSupported = true,
    String Function() platformName = clientPlatformName,
  }) : _lifecycle = lifecycle,
       _queryPlayProducts = queryPlayProducts,
       _playSupported = playSupported,
       _platformName = platformName,
       _reopenPending = reopenPending,
       _getMyProfile = getMyProfile,
       _watchProfileChanges = watchProfileChanges,
       _getActiveProfiles = getActiveProfiles,
       _setLike = setLike,
       _watchDiscoveryChanges = watchDiscoveryChanges,
       _getLikes = getLikes,
       _getPromo = getPromo,
       _getSpotlight = getSpotlight,
       _watchSpotlightChanges = watchSpotlightChanges,
       _getMemberDetail = getMemberDetail,
       _setMemberInterested = setMemberInterested,
       super(const HomeInitial()) {
    on<HomeStarted>(_onStarted);
    on<HomeRefreshRequested>(_onRefresh);
    on<HomeActiveRetried>(_onActiveRetried);
    on<HomeActiveRefreshRequested>((event, emit) => _loadActive(emit));
    on<HomeLikesRetried>(_onLikesRetried);
    on<HomeLikesRefreshRequested>((event, emit) => _loadLikes(emit));
    on<HomePromoRetried>(_onPromoRetried);
    on<HomePromoRefreshRequested>((event, emit) => _loadPromo(emit));
    on<HomeSpotlightRefreshRequested>((event, emit) => _loadSpotlight(emit));
    on<HomeFeaturedInterestRefreshRequested>(
      (event, emit) => _loadFeaturedInterest(emit, refresh: true),
    );
    on<HomeProfileRefreshRequested>(
      (event, emit) => _loadProfile(emit, refresh: true),
    );
    on<HomeLikeToggled>(_onLike);
    on<HomeFeaturedInterestToggled>(_onFeaturedInterest);
  }

  final GetMyProfile _getMyProfile;
  final WatchProfileChanges _watchProfileChanges;
  final GetActiveProfiles _getActiveProfiles;
  final SetActiveProfileLike _setLike;
  final WatchDiscoveryChanges _watchDiscoveryChanges;
  final GetHomeLikes _getLikes;
  final GetHomePromo _getPromo;
  final GetHomeSpotlight _getSpotlight;
  final WatchSpotlightChanges _watchSpotlightChanges;
  final GetMemberDetail _getMemberDetail;
  final SetMemberInterested _setMemberInterested;
  final AppLifecycle? _lifecycle;

  /// Whether the hub will announce a reconnect that reloads every watcher
  /// (it closed the socket in the background); null: never.
  final bool Function()? _reopenPending;

  final QueryPlayProducts? _queryPlayProducts;

  /// False for a sideloaded Razorpay test build.
  final bool _playSupported;
  final String Function() _platformName;
  Map<String, PlayProduct> _playProducts = const {};

  /// The Home strip shows at most this many members (the website's
  /// carousel limit); the online count stays the full one.
  static const _activeStripLimit = 20;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  bool _started = false;

  // Sections a hint reached while the app was in the background.
  bool _profileStale = false;
  bool _discoveryStale = false;
  bool _spotlightStale = false;

  // The page model; every emit builds a new state from it.
  MyProfile? _profile;
  Failure? _profileFailure;
  HomeSection<ActiveProfiles> _active = const HomeSectionLoading();
  HomeSection<ReceivedLikesPage> _likes = const HomeSectionLoading();
  HomeSection<HomePromo> _promo = const HomeSectionLoading();

  /// The role ([MyProfile.isGirl]) the promo was last requested for; null
  /// before the first request.
  bool? _promoForGirl;
  HomeSection<HomeSpotlight> _spotlight = const HomeSectionLoading();
  Set<String> _pending = const {};
  MemberDetail? _featuredDetail;
  int? _featuredDetailFor;
  int? _featuredDetailFailedFor;
  bool _featuredBusy = false;
  final Map<String, int> _generations = {};

  HomeLoaded _model() {
    final featured = _currentFeatured();
    final detail = featured != null && _featuredDetailFor == featured.id
        ? _featuredDetail
        : null;
    return HomeLoaded(
      profile: _profile!,
      active: _active,
      likes: _likes,
      promo: _promo,
      spotlight: _spotlight,
      pendingLikes: _pending,
      featuredInterested: detail != null
          ? detail.liked || detail.interestSent
          : featured != null && _featuredDetailFailedFor == featured.id
          ? false
          : null,
      featuredInterestBusy: _featuredBusy,
      play: _playPacks == null ? null : PlayCheckout(_playProducts),
    );
  }

  /// The promo's coin packs when Google Play sells them, else null.
  List<CoinPackage>? get _playPacks {
    final section = _promo;
    if (section is! HomeSectionReady<HomePromo>) return null;
    final promo = section.value;
    if (promo is! HomeCoinPacksPromo ||
        !isPlayPurchase(
          platform: promo.platform ?? _platformName(),
          playSupported: _playSupported,
          playBilling: promo.playBilling,
        )) {
      return null;
    }
    return promo.packs;
  }

  /// Shows the model: the page once the profile is known, the failure when
  /// it could not be loaded, otherwise nothing changes (still loading).
  void _emitModel(Emitter<HomeState> emit) {
    if (isClosed) return;
    final failure = _profileFailure;
    if (_profile != null) {
      emit(_model());
    } else if (failure != null) {
      emit(HomeFailure(failure));
    }
  }

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    if (_started) return;
    _started = true;
    _subscriptions
      ..add(
        _watchProfileChanges().listen((_) {
          if (_inBackground) {
            _profileStale = true;
          } else {
            _reloadProfile();
          }
        }),
      )
      ..add(
        _watchDiscoveryChanges().listen((_) {
          if (_inBackground) {
            _discoveryStale = true;
          } else {
            _reloadDiscovery();
          }
        }),
      )
      ..add(
        _watchSpotlightChanges().listen((_) {
          if (_inBackground) {
            _spotlightStale = true;
          } else {
            _reloadSpotlight();
          }
        }),
      );
    // In the background a hint only marks its section stale; coming back
    // reloads each stale section once.
    final lifecycle = _lifecycle;
    if (lifecycle != null) {
      _subscriptions.add(
        lifecycle.changes.listen((foreground) {
          if (foreground) _refreshStale();
        }),
      );
    }
    emit(const HomeLoading());
    final girlHint = event.girlHint;
    await Future.wait([
      _loadAll(emit, refresh: false),
      // The role the app already holds: the promo starts with the other
      // sections; the profile re-requests it only if the role differs.
      if (girlHint != null) _loadPromo(emit, girl: girlHint),
    ]);
  }

  bool get _inBackground => !(_lifecycle?.isForeground ?? true);

  void _reloadProfile() {
    _profileStale = false;
    add(const HomeProfileRefreshRequested());
  }

  /// The online strip, the likes and the featured member's interest state.
  void _reloadDiscovery() {
    _discoveryStale = false;
    add(const HomeActiveRefreshRequested());
    add(const HomeLikesRefreshRequested());
    add(const HomeFeaturedInterestRefreshRequested());
  }

  void _reloadSpotlight() {
    _spotlightStale = false;
    add(const HomeSpotlightRefreshRequested());
  }

  /// Back in the foreground: reloads the sections a hint made stale, once.
  /// While the hub still has to reopen the socket it closed in the
  /// background, nothing reloads here: the reconnect it announces reloads
  /// every watcher, and a hint or reconnect that arrives later clears the
  /// marks the same way. Otherwise (socket live, down, or never opened) the
  /// stale sections reload now.
  void _refreshStale() {
    if (isClosed || (_reopenPending?.call() ?? false)) return;
    if (_profileStale) _reloadProfile();
    if (_discoveryStale) _reloadDiscovery();
    if (_spotlightStale) _reloadSpotlight();
  }

  Future<void> _loadAll(Emitter<HomeState> emit, {required bool refresh}) =>
      Future.wait([
        _loadProfile(emit, refresh: refresh),
        _loadActive(emit),
        _loadLikes(emit),
        _loadSpotlight(emit),
        // A first load reads the promo once the profile gives the role.
        if (refresh && _profile != null) _loadPromo(emit),
      ]);

  Future<void> _onRefresh(
    HomeRefreshRequested event,
    Emitter<HomeState> emit,
  ) async {
    try {
      if (_profile == null) {
        _profileFailure = null;
        emit(const HomeLoading());
      }
      await _loadAll(emit, refresh: true);
    } finally {
      final done = event.done;
      if (done != null && !done.isCompleted) done.complete();
    }
  }

  /// Runs one section's [fetch]; only the newest request for [key] writes.
  /// A failed reload keeps what was loaded, a failed first load shows the
  /// failure.
  Future<void> _section<T>(
    String key,
    Emitter<HomeState> emit, {
    required Future<T> Function() fetch,
    required HomeSection<T> Function() read,
    required void Function(HomeSection<T> section) write,
  }) async {
    final generation = (_generations[key] ?? 0) + 1;
    _generations[key] = generation;
    try {
      final value = await fetch();
      if (generation != _generations[key] || isClosed) return;
      write(HomeSectionReady(value));
    } on Failure catch (failure) {
      if (generation != _generations[key] || isClosed) return;
      if (read() is HomeSectionReady<T>) return;
      write(HomeSectionFailed(failure));
    }
    _emitModel(emit);
  }

  /// Home shows the name, photo and role only, which are account fields:
  /// the heavy `GET /home` details are never read. [refresh] reads the
  /// account from the server; otherwise the cached one is used.
  Future<void> _loadProfile(
    Emitter<HomeState> emit, {
    required bool refresh,
  }) async {
    final generation = (_generations['profile'] ?? 0) + 1;
    _generations['profile'] = generation;
    try {
      final profile = await _getMyProfile(refresh: refresh, details: false);
      if (generation != _generations['profile'] || isClosed) return;
      final hadProfile = _profile != null;
      _profile = profile;
      _profileFailure = null;
      _emitModel(emit);
      // A late first profile makes the role known: the featured member's
      // interest state can load now.
      if (!hadProfile) {
        await Future.wait([
          _loadFeaturedInterest(emit),
          // Already requested for this role (the start hint): not again.
          if (_promoForGirl != profile.isGirl) _loadPromo(emit),
        ]);
      }
    } on Failure catch (failure) {
      if (generation != _generations['profile'] || isClosed) return;
      // A failed background reload keeps the page on screen.
      if (_profile == null) {
        _profileFailure = failure;
        _emitModel(emit);
      }
    }
  }

  Future<void> _onActiveRetried(
    HomeActiveRetried event,
    Emitter<HomeState> emit,
  ) async {
    _active = const HomeSectionLoading();
    _emitModel(emit);
    await _loadActive(emit);
  }

  Future<void> _loadActive(Emitter<HomeState> emit) => _section<ActiveProfiles>(
    'active',
    emit,
    fetch: () => _getActiveProfiles(limit: _activeStripLimit),
    read: () => _active,
    write: (section) => _active = section,
  );

  Future<void> _onLikesRetried(
    HomeLikesRetried event,
    Emitter<HomeState> emit,
  ) async {
    _likes = const HomeSectionLoading();
    _emitModel(emit);
    await _loadLikes(emit);
  }

  Future<void> _loadLikes(Emitter<HomeState> emit) =>
      _section<ReceivedLikesPage>(
        'likes',
        emit,
        fetch: _getLikes.call,
        read: () => _likes,
        write: (section) => _likes = section,
      );

  Future<void> _onPromoRetried(
    HomePromoRetried event,
    Emitter<HomeState> emit,
  ) async {
    _promo = const HomeSectionLoading();
    _emitModel(emit);
    await _loadPromo(emit);
  }

  /// The promo card: needs the role, from the profile or, on the first load,
  /// from [girl] (the account the app already holds).
  Future<void> _loadPromo(Emitter<HomeState> emit, {bool? girl}) async {
    final forGirl = girl ?? _profile?.isGirl;
    if (forGirl == null) return;
    // A promo loaded for the other role must not stay on screen.
    if (_promoForGirl != null && _promoForGirl != forGirl) {
      _promo = const HomeSectionLoading();
    }
    _promoForGirl = forGirl;
    await _section<HomePromo>(
      'promo',
      emit,
      fetch: () => _getPromo(girl: forGirl),
      read: () => _promo,
      write: (section) => _promo = section,
    );
    await _loadPlayProducts(emit);
  }

  /// Play's prices of the promo's packs; none when Play cannot say.
  Future<void> _loadPlayProducts(Emitter<HomeState> emit) async {
    final query = _queryPlayProducts;
    final packs = _playPacks;
    if (query == null || packs == null || packs.isEmpty) return;
    final generation = (_generations['play'] ?? 0) + 1;
    _generations['play'] = generation;
    Map<String, PlayProduct> products;
    try {
      products = await query([
        for (final pack in packs)
          if (pack.playProductId case final id? when id.isNotEmpty) id,
      ]);
    } on Exception {
      products = const {};
    }
    if (generation != _generations['play'] || isClosed) return;
    _playProducts = products;
    _emitModel(emit);
  }

  Future<void> _loadSpotlight(Emitter<HomeState> emit) async {
    await _section<HomeSpotlight>(
      'spotlight',
      emit,
      fetch: _getSpotlight.call,
      read: () => _spotlight,
      write: (section) => _spotlight = section,
    );
    await _loadFeaturedInterest(emit);
  }

  FeaturedMember? _currentFeatured() {
    final section = _spotlight;
    return section is HomeSectionReady<HomeSpotlight>
        ? section.value.featured
        : null;
  }

  /// A girl sees today's featured boy with her own interest state.
  /// [refresh] reads it again even when it is already known.
  Future<void> _loadFeaturedInterest(
    Emitter<HomeState> emit, {
    bool refresh = false,
  }) async {
    final profile = _profile;
    final section = _spotlight;
    final featured = _currentFeatured();
    if (profile == null || section is HomeSectionLoading<HomeSpotlight>) {
      return;
    }
    if (!profile.isGirl || featured == null) {
      if (_featuredDetail != null || _featuredDetailFailedFor != null) {
        _featuredDetail = null;
        _featuredDetailFor = null;
        _featuredDetailFailedFor = null;
        _emitModel(emit);
      }
      return;
    }
    final known = _featuredDetailFor == featured.id && _featuredDetail != null;
    // A toggle in flight owns the state until its answer arrives.
    if (known && (!refresh || _featuredBusy)) return;
    // Another member is featured now: drop the old one's state first.
    if (!known &&
        (_featuredDetail != null || _featuredDetailFailedFor != null)) {
      _featuredDetail = null;
      _featuredDetailFor = null;
      _featuredDetailFailedFor = null;
      _emitModel(emit);
    }
    try {
      final detail = await _getMemberDetail(featured.id);
      if (isClosed || _currentFeatured()?.id != featured.id) return;
      // A toggle started meanwhile: its answer is newer than this read.
      if (known && _featuredBusy) return;
      _featuredDetail = detail;
      _featuredDetailFor = featured.id;
      _featuredDetailFailedFor = null;
      _emitModel(emit);
    } on Failure {
      if (isClosed || _currentFeatured()?.id != featured.id) return;
      // A failed re-read keeps the state already shown.
      if (known) return;
      // The button starts as "Send interest".
      _featuredDetailFailedFor = featured.id;
      _emitModel(emit);
    }
  }

  Future<void> _onLike(HomeLikeToggled event, Emitter<HomeState> emit) async {
    final person = event.profile;
    final key = person.profileKey;
    final section = _active;
    if (_profile == null ||
        section is! HomeSectionReady<ActiveProfiles> ||
        _pending.contains(key)) {
      return;
    }
    final liked = !person.liked;
    _pending = {..._pending, key};
    _active = HomeSectionReady(_withLiked(section.value, key, liked));
    _emitModel(emit);
    try {
      await _setLike(key, active: liked);
    } on Failure catch (failure) {
      _pending = _without(_pending, key);
      final current = _active;
      if (current is HomeSectionReady<ActiveProfiles>) {
        _active = HomeSectionReady(_withLiked(current.value, key, !liked));
      }
      if (!isClosed) emit(HomeActionFailed(from: _model(), failure: failure));
      return;
    }
    _pending = _without(_pending, key);
    if (isClosed) return;
    // A girl's heart is an interest in a boy, a boy's a like of a girl; the
    // page words the toast by the viewer's role.
    emit(HomeInterestSet(from: _model(), name: person.name, interested: liked));
  }

  Future<void> _onFeaturedInterest(
    HomeFeaturedInterestToggled event,
    Emitter<HomeState> emit,
  ) async {
    final featured = _currentFeatured();
    if (_profile == null || featured == null || _featuredBusy) return;
    final known = _featuredDetailFor == featured.id ? _featuredDetail : null;
    if (known == null && _featuredDetailFailedFor != featured.id) return;
    // Without a detail the member starts as not interested: the featured
    // card is a boy's, so the state is an interest.
    final before =
        known ??
        MemberDetail(
          profile: MemberProfile(id: featured.id, name: featured.name),
          liked: false,
          interestSent: false,
        );
    final interested = !(before.liked || before.interestSent);
    final member = before.profile;
    _featuredBusy = true;
    _featuredDetail = _detailWith(before, interested);
    _featuredDetailFor = featured.id;
    _emitModel(emit);
    try {
      await _setMemberInterested(
        member,
        liked: before.liked,
        interestSent: before.interestSent,
        interested: interested,
      );
    } on Failure catch (failure) {
      // Roll back only while this member is still featured: a spotlight
      // change during the request already loaded the new member's detail.
      if (_featuredDetailFor == featured.id) {
        _featuredDetail = known;
        _featuredDetailFor = known == null ? null : featured.id;
      }
      _featuredBusy = false;
      if (!isClosed) emit(HomeActionFailed(from: _model(), failure: failure));
      return;
    }
    _featuredBusy = false;
    if (!isClosed) {
      emit(
        HomeInterestSet(
          from: _model(),
          name: member.name,
          interested: interested,
        ),
      );
    }
  }

  static MemberDetail _detailWith(MemberDetail detail, bool interested) {
    final girl = detail.profile.isGirl;
    return MemberDetail(
      profile: detail.profile,
      liked: interested && girl,
      interestSent: interested && !girl,
    );
  }

  static ActiveProfiles _withLiked(
    ActiveProfiles list,
    String key,
    bool liked,
  ) => ActiveProfiles(
    online: list.online,
    profiles: [
      for (final p in list.profiles)
        p.profileKey == key
            ? ActiveProfile(
                profileKey: p.profileKey,
                id: p.id,
                name: p.name,
                age: p.age,
                photoUrl: p.photoUrl,
                liked: liked,
                interested: p.interested,
                videoEnabled: p.videoEnabled,
                audioEnabled: p.audioEnabled,
                chatEnabled: p.chatEnabled,
                videoRate: p.videoRate,
                audioRate: p.audioRate,
                isPaidHost: p.isPaidHost,
                verified: p.verified,
              )
            : p,
    ],
  );

  static Set<String> _without(Set<String> keys, String key) => {
    for (final item in keys)
      if (item != key) item,
  };

  @override
  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    return super.close();
  }
}

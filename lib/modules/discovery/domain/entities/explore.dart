import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';
import 'member_profile.dart';

/// Which member list `GET /home/explore` serves (the website's scopes).
enum ExploreScope {
  /// Everyone eligible: Discover and Explore.
  all(perPage: 24),

  /// Explore's "Online now" (`online_only`).
  online(perPage: 24),

  /// The dedicated Online now page (`online_only`, 24 per page).
  onlineNow(perPage: 24),

  /// People the viewer liked or showed interest in (`favorites_only`): the
  /// "You liked" tab of Matches.
  liked(perPage: 20),

  /// Matches: both members like each other (`mutual_only`).
  mutual(perPage: 24);

  const ExploreScope({required this.perPage});

  final int perPage;
}

/// How an explore list is ordered.
enum ExploreSort {
  /// The admin display order (the server default).
  recommended,

  /// Newest members first.
  recent,
}

/// Search and filter values of an explore list. [city] and [interest] use
/// [none] for "no filter"; [ageRange] uses [anyAge].
class ExploreFilters extends Equatable {
  const ExploreFilters({
    this.query = '',
    this.city = none,
    this.interest = none,
    this.ageRange = anyAge,
    this.actions = const [],
    this.sort = ExploreSort.recommended,
  });

  static const none = 'All';
  static const anyAge = 'any';

  final String query;
  final String city;
  final String interest;
  final String ageRange;
  final List<String> actions;
  final ExploreSort sort;

  @override
  List<Object?> get props => [query, city, interest, ageRange, actions, sort];
}

/// One page of an explore list with the filter choices the server offers.
class MembersPage extends Equatable implements Paged<MemberProfile> {
  const MembersPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    this.cities = const [],
    this.interests = const [],
  });

  @override
  final List<MemberProfile> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int total;
  final List<String> cities;
  final List<String> interests;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [
    items,
    currentPage,
    lastPage,
    total,
    cities,
    interests,
  ];
}

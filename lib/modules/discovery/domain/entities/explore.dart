import 'package:equatable/equatable.dart';

import 'member_profile.dart';

/// Which member list `GET /home/explore` serves (the website's scopes).
enum ExploreScope {
  /// Everyone eligible: Discover and Explore.
  all(perPage: 8),

  /// Explore's "Online now" (`online_only`).
  online(perPage: 8),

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

/// Search and filter values of an explore list. [city] and [interest] use
/// [none] for "no filter"; [ageRange] uses [anyAge].
class ExploreFilters extends Equatable {
  const ExploreFilters({
    this.query = '',
    this.city = none,
    this.interest = none,
    this.ageRange = anyAge,
    this.actions = const [],
  });

  static const none = 'All';
  static const anyAge = 'any';

  final String query;
  final String city;
  final String interest;
  final String ageRange;
  final List<String> actions;

  @override
  List<Object?> get props => [query, city, interest, ageRange, actions];
}

/// One page of an explore list with the filter choices the server offers.
class MembersPage extends Equatable {
  const MembersPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    this.cities = const [],
    this.interests = const [],
  });

  final List<MemberProfile> items;
  final int currentPage;
  final int lastPage;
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

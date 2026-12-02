import 'package:equatable/equatable.dart';

/// The member featured in the Spotlight today (`GET /spotlight/current`),
/// shown on Home to the other gender.
class FeaturedMember extends Equatable {
  const FeaturedMember({
    required this.id,
    required this.bookingReference,
    required this.name,
    required this.city,
    required this.bio,
    required this.online,
    required this.verified,
    required this.dates,
    this.age,
    this.work,
    this.photoUrl,
    this.interests = const [],
  });

  final int id;
  final String bookingReference;
  final String name;
  final int? age;
  final String city;
  final String bio;
  final String? work;
  final List<String> interests;
  final bool online;
  final bool verified;

  /// The photo's address, already on the API origin (needs the bearer
  /// token: load it with `MemberPhoto` / `AuthNetworkImage`).
  final String? photoUrl;
  final List<String> dates;

  @override
  List<Object?> get props => [
    id,
    bookingReference,
    name,
    age,
    city,
    bio,
    work,
    interests,
    online,
    verified,
    photoUrl,
    dates,
  ];
}

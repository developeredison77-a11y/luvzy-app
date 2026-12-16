import 'package:flutter/material.dart';

import '../../domain/entities/member_profile.dart';
import '../../domain/entities/received_like.dart';
import '../../online/presentation/widgets/online_card.dart';

/// Layout-only content for the discovery loading skeletons: the pages draw
/// their real widgets with these members and a `PageSkeleton` paints them as
/// bones. This is not mock data: nothing here is ever shown as content, it
/// only gives text the length real text has (names, ages, cities, bios, chip
/// labels), so every bone has the width and height of the loaded line.
///
/// The photo URL is always null, so no request is made.
abstract final class DiscoveryPlaceholders {
  static const _names = [
    'Aadhya Nair',
    'Meera',
    'Kavya Iyer',
    'Diya',
    'Ishita Rao',
    'Naina',
    'Tanvi Shah',
    'Riya',
  ];
  static const _cities = [
    'Mumbai',
    'Delhi',
    'Pune',
    'Kochi',
    'Jaipur',
    'Surat',
  ];

  /// The profile page's member: a verified member with a work line, a city,
  /// a three-line bio and a handful of interests.
  static const profile = MemberProfile(
    id: 0,
    name: 'Aadhya Nair',
    age: 27,
    city: 'Bengaluru',
    work: 'Product designer',
    bio:
        'Coffee, long walks and old Hindi songs. I love travelling to small '
        'towns, trying street food and good conversations that last past '
        'midnight.',
    interests: ['Travel', 'Music', 'Photography', 'Cooking', 'Yoga'],
    verified: true,
    role: MemberProfile.roleGirl,
  );

  /// [count] members for a card grid. [girl] is the role the viewer sees
  /// (boys see girls and the other way round), which decides the actions the
  /// real card shows. Every other one is online.
  static List<MemberProfile> members(int count, {required bool girl}) => [
    for (var i = 0; i < count; i++)
      MemberProfile(
        id: -(i + 1),
        name: _names[i % _names.length],
        age: 21 + (i * 3) % 11,
        city: _cities[i % _cities.length],
        online: i.isEven,
        verified: i % 3 != 1,
        role: girl ? MemberProfile.roleGirl : 'boy',
      ),
  ];

  /// The real [OnlineCard] (Explore, Online now) of the placeholder member
  /// at [index]. [girl] is the role of the members shown; [online] forces the
  /// Online badge (the Online now page), null follows the placeholder.
  static Widget onlineCard(int index, {required bool girl, bool? online}) {
    final member = members(index + 1, girl: girl)[index];
    return OnlineCard(
      member: member,
      online: online ?? member.online,
      busy: false,
      onOpen: _none,
      onToggleInterest: _none,
    );
  }

  /// A received like for the Liked you page; every third is a like back.
  static ReceivedLike like(int index, {required bool girl}) => ReceivedLike(
    profile: members(index + 1, girl: girl)[index],
    likedYou: true,
    interestedInYou: false,
    likedBack: index % 3 == 2,
    receivedAt: DateTime(2026, 12, 1 + index),
  );

  static void _none() {}
}

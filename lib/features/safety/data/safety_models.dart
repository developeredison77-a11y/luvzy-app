import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

/// Categories `POST /safety/reports` accepts (the value sent to the API),
/// with the text key of each label.
const memberReportCategories = [
  ('spam', 'stories.report.spam'),
  ('harassment', 'stories.report.harassment'),
  ('impersonation', 'safety.report.category.impersonation'),
  ('inappropriate_content', 'safety.report.category.inappropriate_content'),
  ('other', 'stories.report.other'),
];

/// Longest `details` text the backend accepts.
const memberReportDetailsLimit = 1000;

/// Longest account-closure `reason` the backend accepts.
const accountClosureReasonLimit = 500;

/// The word the member must type to close the account.
const accountClosureConfirmation = 'DELETE';

@immutable
class BlockedMember {
  const BlockedMember({
    required this.id,
    required this.name,
    this.age,
    this.photo,
    this.blockedAt,
  });

  factory BlockedMember.fromJson(
    Object? json, {
    String Function(String url)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return BlockedMember(
      id: asInt(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      age: asIntOrNull(map['age']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
      blockedAt: asDate(map['blocked_at']),
    );
  }

  final int id;
  final String name;
  final int? age;
  final String? photo;
  final DateTime? blockedAt;

  String get title => age == null ? name : '$name, $age';
}

@immutable
class BlockedPage {
  const BlockedPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
  final List<BlockedMember> items;
  final int currentPage;
  final int lastPage;
  final int total;
}

@immutable
class ReportResult {
  const ReportResult({
    required this.id,
    required this.duplicate,
    required this.blocked,
  });
  final int id;

  /// An open report for the same member and category already existed (the
  /// server answered 200 instead of 201).
  final bool duplicate;

  /// The member is now blocked (the report asked for it).
  final bool blocked;
}

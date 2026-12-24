import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

/// One member who opened the owner's story.
class StoryViewer extends Equatable {
  const StoryViewer({
    required this.id,
    required this.memberId,
    required this.name,
    this.photoUrl,
    this.viewedAt,
    this.reaction,
  });

  /// Stable key of the view row.
  final int id;
  final int memberId;
  final String name;
  final String? photoUrl;
  final DateTime? viewedAt;

  /// The emoji the member reacted with, if any.
  final String? reaction;

  @override
  List<Object?> get props => [id, memberId, name, photoUrl, viewedAt, reaction];
}

/// One page of story viewers, newest first.
class StoryViewersPage extends Equatable implements Paged<StoryViewer> {
  const StoryViewersPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  @override
  final List<StoryViewer> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int total;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [items, currentPage, lastPage, total];
}

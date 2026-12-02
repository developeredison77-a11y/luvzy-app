import 'package:equatable/equatable.dart';

/// Where a paged list stands.
class PageInfo extends Equatable {
  const PageInfo({required this.currentPage, required this.lastPage});

  final int currentPage;
  final int lastPage;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [currentPage, lastPage];
}

/// One page of a server list.
class PagedResult<T> extends Equatable {
  const PagedResult({required this.items, required this.page});

  final List<T> items;
  final PageInfo page;

  @override
  List<Object?> get props => [items, page];
}

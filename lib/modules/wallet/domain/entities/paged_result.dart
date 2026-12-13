import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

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
class PagedResult<T> extends Equatable implements Paged<T> {
  const PagedResult({required this.items, required this.page});

  @override
  final List<T> items;
  final PageInfo page;

  @override
  int get currentPage => page.currentPage;

  @override
  int get lastPage => page.lastPage;

  /// The wallet endpoints are read without their total.
  @override
  int? get total => null;

  @override
  List<Object?> get props => [items, page];
}

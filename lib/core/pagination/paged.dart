/// One server page of a paginated list, as the [Paginator] needs to see it.
///
/// Data-layer page entities (for example a members page or a blocked-members
/// page) implement this interface so a bloc can hand them straight to a
/// `Paginator` without mapping.
abstract interface class Paged<T> {
  /// Rows on this page, in server order.
  List<T> get items;

  /// 1-based number of this page, as reported by the server.
  int get currentPage;

  /// 1-based number of the last page, as reported by the server.
  int get lastPage;

  /// Total rows across all pages, or `null` when the server does not say.
  int? get total;
}

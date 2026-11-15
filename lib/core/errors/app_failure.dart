sealed class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;
}

final class LocalStorageFailure extends AppFailure {
  const LocalStorageFailure(super.message);
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure(super.message);
}

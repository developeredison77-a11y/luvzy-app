import '../repositories/wallet_repository.dart';

/// Live wallet updates: fires when the balance or the coin history may have
/// changed (realtime `wallet` and `calls`).
class WatchWalletChanges {
  const WatchWalletChanges(this._repository);

  final WalletRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}

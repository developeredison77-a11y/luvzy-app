import '../repositories/chat_repository.dart';

/// Fires when the server says chats changed (new message, read receipt,
/// block), or after a socket reconnect. Reload what you show.
class WatchChatChanges {
  const WatchChatChanges(this._repository);

  final ChatRepository _repository;

  /// With [withWallet] it also fires when the wallet changed.
  Stream<void> call({bool withWallet = false}) =>
      _repository.watchChanges(withWallet: withWallet);

  /// Whether the live connection is up now.
  bool get isLive => _repository.isLive;
}

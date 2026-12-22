import '../../../../core/errors/failure.dart';
import '../repositories/profile_repository.dart';

/// Sets the member's presence (`PATCH /home/presence`): girls choose,
/// boys are always online server-side. Returns the presence the server
/// applied.
///
/// Going online first runs [beforeOnline] (the device re-posts its push
/// state). When the server refuses with `ring_device_required` the device
/// state is posted again with [refreshDevice] and the request is repeated
/// once; a second refusal is thrown.
class SetPresence {
  const SetPresence(this._repository, {this.beforeOnline, this.refreshDevice});

  final ProfileRepository _repository;
  final Future<void> Function()? beforeOnline;
  final Future<void> Function()? refreshDevice;

  /// The server's `code` when a girl has no phone that can ring.
  static const ringDeviceRequired = 'ring_device_required';

  Future<bool> call(bool online) async {
    if (online) await _safely(beforeOnline);
    try {
      return await _repository.setPresence(online);
    } on Failure catch (failure) {
      if (!online || failure.code != ringDeviceRequired) rethrow;
      await _safely(refreshDevice);
      return _repository.setPresence(online);
    }
  }

  Future<void> _safely(Future<void> Function()? step) async {
    try {
      await step?.call();
    } on Object {
      // The device post never decides the presence request itself.
    }
  }
}

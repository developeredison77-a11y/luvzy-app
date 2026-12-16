import 'dart:async';
import 'dart:io';

import '../../../../core/api/api_exception.dart';
import '../../../../core/api/api_upload.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../../auth/data/models/account_model.dart';
import '../../../auth/domain/entities/communication_settings.dart';
import '../../domain/entities/my_profile.dart';
import '../../domain/entities/profile_photo.dart';
import '../../domain/entities/profile_update.dart';
import '../../domain/entities/stale_communication_settings.dart';
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_data_source.dart';
import '../models/profile_models.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote, this._realtime);

  final ProfileRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final _presence = StreamController<bool>.broadcast();

  Future<ProfileDetails>? _loadingDetails;

  /// Bumped by every write, own realtime hint and session end. A request is
  /// shared only with calls that start in the same epoch, so nobody joins a
  /// request that began before a change.
  int _epoch = 0;
  int _loadingEpoch = 0;

  /// Calls made while a request runs share it, unless something changed
  /// since it started; the next call after it ends hits the network again.
  @override
  Future<ProfileDetails> details() {
    final running = _loadingDetails;
    if (running != null && _loadingEpoch == _epoch) return running;
    final future = guardApi(
      () async => ProfileDetailsModel.fromHome(await _remote.home()),
    );
    _loadingDetails = future;
    _loadingEpoch = _epoch;
    return future.whenComplete(() {
      if (identical(_loadingDetails, future)) _loadingDetails = null;
    });
  }

  /// The session ended: no pending request may answer the next member.
  void sessionEnded() {
    _epoch++;
    _loadingDetails = null;
  }

  /// Runs a write and marks every request that started before it stale.
  Future<T> _written<T>(Future<T> Function() write) async {
    try {
      return await write();
    } finally {
      _epoch++;
    }
  }

  @override
  Future<void> update(ProfileUpdate update) => guardApi(
    () => _written(() => _remote.updateProfile(profileUpdateBody(update))),
  );

  @override
  Future<bool> setPresence(bool online) => guardApi(
    () => _written(() async {
      final json = await _remote.setPresence(online);
      _epoch++;
      final applied = json.containsKey('online')
          ? asBool(json['online'])
          : online;
      if (!_presence.isClosed) _presence.add(applied);
      return applied;
    }),
  );

  @override
  Future<CommunicationSettings> setCommunication(
    CommunicationSettings settings, {
    CommunicationSettings? expected,
  }) => guardApi(
    () => _written(() async {
      final Map<String, Object?> json;
      try {
        json = await _remote.setCommunication(
          AccountModel.communicationBody(settings, expected: expected),
        );
      } on ApiException catch (error) {
        final current = error.data['communication'];
        if (error.kind == ApiErrorKind.conflict &&
            error.code == StaleCommunicationSettings.staleCode &&
            current is Map) {
          throw StaleCommunicationSettings(
            current: AccountModel.communicationFromJson(current),
            statusCode: error.statusCode,
            serverMessage: error.serverMessage,
          );
        }
        rethrow;
      }
      return json['communication'] is Map
          ? AccountModel.communicationFromJson(json['communication'])
          : settings;
    }),
  );

  @override
  Future<ProfilePhotoStatus> photoStatus() => guardApi(
    () async => ProfilePhotoStatusModel.fromJson(await _remote.photoStatus()),
  );

  @override
  Future<PhotoReview> uploadPhoto(ProfilePhotoFile file) async {
    final ApiUpload upload;
    try {
      upload = await ApiUpload.file(
        field: 'profile_image',
        path: file.path,
        filename: file.filename,
      );
    } on FileSystemException {
      throw const Failure(FailureKind.storage);
    }
    return guardApi(
      () => _written(
        () async => ProfilePhotoStatusModel.uploadOutcome(
          await _remote.uploadPhoto(upload),
        ),
      ),
    );
  }

  @override
  Stream<void> watchChanges() => _realtime
      .changesOf(const {
        RealtimeResource.profile,
        RealtimeResource.presence,
      }, ownChannelOnly: true)
      .map((event) {
        // Before listeners refetch: the hint made older requests stale.
        _epoch++;
        return event;
      });

  @override
  Stream<bool> watchPresence() => _presence.stream;

  @override
  Stream<void> watchAutoOffline() =>
      _realtime.updatesOf(const {RealtimeResource.hostAutoOffline});

  Future<void> dispose() => _presence.close();
}

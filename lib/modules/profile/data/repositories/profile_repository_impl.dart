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
import '../../domain/repositories/profile_repository.dart';
import '../datasources/profile_remote_data_source.dart';
import '../models/profile_models.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._remote, this._realtime);

  final ProfileRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final _presence = StreamController<bool>.broadcast();

  @override
  Future<ProfileDetails> details() =>
      guardApi(() async => ProfileDetailsModel.fromHome(await _remote.home()));

  @override
  Future<void> update(ProfileUpdate update) =>
      guardApi(() => _remote.updateProfile(profileUpdateBody(update)));

  @override
  Future<bool> setPresence(bool online) => guardApi(() async {
    final json = await _remote.setPresence(online);
    final applied = json.containsKey('online')
        ? asBool(json['online'])
        : online;
    if (!_presence.isClosed) _presence.add(applied);
    return applied;
  });

  @override
  Future<CommunicationSettings> setCommunication(
    CommunicationSettings settings,
  ) => guardApi(() async {
    final json = await _remote.setCommunication(
      AccountModel.communicationBody(settings),
    );
    return json['communication'] is Map
        ? AccountModel.communicationFromJson(json['communication'])
        : settings;
  });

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
      () async => ProfilePhotoStatusModel.uploadOutcome(
        await _remote.uploadPhoto(upload),
      ),
    );
  }

  @override
  Stream<void> watchChanges() => _realtime.changesOf(const {
    RealtimeResource.profile,
    RealtimeResource.presence,
  });

  @override
  Stream<bool> watchPresence() => _presence.stream;

  Future<void> dispose() => _presence.close();
}

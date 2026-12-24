import '../../../../core/api/api_exception.dart';
import '../../../../core/app_info/app_info.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../domain/entities/app_status.dart';
import '../../domain/repositories/app_status_repository.dart';
import '../datasources/app_status_remote_data_source.dart';
import '../models/app_status_model.dart';

class AppStatusRepositoryImpl implements AppStatusRepository {
  const AppStatusRepositoryImpl({
    required AppStatusRemoteDataSource remote,
    required RealtimeHub realtime,
    required Stream<void> hints,
    required AppInfo appInfo,
  }) : _remote = remote,
       _realtime = realtime,
       _hints = hints,
       _appInfo = appInfo;

  final AppStatusRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final Stream<void> _hints;
  final AppInfo _appInfo;

  @override
  Future<AppStatus> fetch() => guardApi(() async {
    final status = AppStatusModel.fromResponse(await _remote.status());
    if (status == null) throw const ApiException(ApiErrorKind.badResponse);
    return status;
  });

  @override
  Stream<void> watchRealtimeChanges() =>
      _realtime.changesOf(const {RealtimeResource.appStatus});

  @override
  Stream<void> watchHints() => _hints;

  @override
  Future<String?> installedVersion() => _appInfo.installedVersion();

  @override
  Future<bool> openStore(String url) => _appInfo.openStore(url);
}

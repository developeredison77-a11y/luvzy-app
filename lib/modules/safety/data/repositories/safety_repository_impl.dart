import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/account_closure.dart';
import '../../domain/entities/blocked_member.dart';
import '../../domain/entities/member_report.dart';
import '../../domain/repositories/safety_repository.dart';
import '../datasources/safety_remote_data_source.dart';
import '../models/safety_models.dart';

class SafetyRepositoryImpl implements SafetyRepository {
  const SafetyRepositoryImpl(this._remote, this._realtime);

  final SafetyRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<BlockedMembersPage> blockedMembers({
    required int page,
    required int perPage,
  }) => guardApi(() async {
    final json = await _remote.blocked(page: page, perPage: perPage);
    return BlockedMembersPageModel.fromJson(json);
  });

  @override
  Future<void> block(int userId, BlockScope scope) =>
      guardApi(() => _remote.block(userId, scope.wireName));

  @override
  Future<void> unblock(int userId, BlockScope scope) => guardApi(
    () => _remote.unblock(userId, chatOnly: scope == BlockScope.chat),
  );

  @override
  Future<ReportResult> report(MemberReport report) => guardApi(() async {
    final json = await _remote.report(reportBody(report));
    return ReportResultModel.fromJson(json);
  });

  @override
  Future<String?> closeAccount({String reason = ''}) async {
    final text = reason.trim();
    // The server also pushes a session end to this device; hold it back so the
    // delete page can finish and show its confirmation.
    final json = await _remote.holdSessionEnd(() async {
      final answer = await guardApi(
        () => _remote.closeAccount({
          'confirmation': AccountClosure.confirmationWord,
          if (text.isNotEmpty) 'reason': text,
        }),
      );
      // The server revoked every token; drop the local one too.
      await _remote.clearToken();
      return answer;
    });
    return asStringOrNull(json['message']);
  }

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.safety});
}

import '../entities/member_report.dart';
import '../repositories/safety_repository.dart';

/// Reports a member to the LUVZY team, optionally blocking them too.
class ReportMember {
  const ReportMember(this._repository);

  final SafetyRepository _repository;

  Future<ReportResult> call(MemberReport report) => _repository.report(report);
}

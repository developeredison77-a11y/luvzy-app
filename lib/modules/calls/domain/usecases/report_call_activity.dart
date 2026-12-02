import '../entities/call_activity.dart';
import '../repositories/call_repository.dart';

class ReportCallActivity {
  const ReportCallActivity(this._repository);

  final CallRepository _repository;

  void call(CallActivity activity) => _repository.reportActivity(activity);
}

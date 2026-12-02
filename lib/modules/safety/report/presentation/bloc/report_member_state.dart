import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/member_report.dart';

/// Every state carries the member's choices so far.
sealed class ReportMemberState extends Equatable {
  const ReportMemberState({this.category, this.alsoBlock = false});

  /// Null until the member picks one.
  final ReportCategory? category;
  final bool alsoBlock;

  bool get canSend => category != null;

  @override
  List<Object?> get props => [category, alsoBlock];
}

final class ReportEditing extends ReportMemberState {
  const ReportEditing({super.category, super.alsoBlock});
}

final class ReportSending extends ReportMemberState {
  const ReportSending({required super.category, required super.alsoBlock});

  @override
  bool get canSend => false;
}

/// The server refused (for example 429 or a 422 field message). The sheet
/// stays open so the member can try again.
final class ReportFailed extends ReportMemberState {
  const ReportFailed(
    this.failure, {
    required super.category,
    required super.alsoBlock,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

final class ReportSent extends ReportMemberState {
  const ReportSent(
    this.result, {
    required super.category,
    required super.alsoBlock,
  });

  final ReportResult result;

  @override
  bool get canSend => false;

  @override
  List<Object?> get props => [...super.props, result];
}

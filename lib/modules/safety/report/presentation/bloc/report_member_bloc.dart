import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/member_report.dart';
import '../../../domain/usecases/report_member.dart';
import 'report_member_event.dart';
import 'report_member_state.dart';

/// The report sheet: category, optional details, "also block", send.
class ReportMemberBloc extends Bloc<ReportMemberEvent, ReportMemberState> {
  ReportMemberBloc({required ReportMember reportMember})
    : _reportMember = reportMember,
      super(const ReportEditing()) {
    on<ReportCategorySelected>(_onCategory);
    on<ReportAlsoBlockChanged>(_onAlsoBlock);
    on<ReportSubmitted>(_onSubmitted);
  }

  final ReportMember _reportMember;

  bool get _locked => state is ReportSending || state is ReportSent;

  void _onCategory(
    ReportCategorySelected event,
    Emitter<ReportMemberState> emit,
  ) {
    if (_locked) return;
    emit(ReportEditing(category: event.category, alsoBlock: state.alsoBlock));
  }

  void _onAlsoBlock(
    ReportAlsoBlockChanged event,
    Emitter<ReportMemberState> emit,
  ) {
    if (_locked) return;
    emit(ReportEditing(category: state.category, alsoBlock: event.block));
  }

  Future<void> _onSubmitted(
    ReportSubmitted event,
    Emitter<ReportMemberState> emit,
  ) async {
    final category = state.category;
    if (_locked || category == null) return;
    final alsoBlock = state.alsoBlock;
    emit(ReportSending(category: category, alsoBlock: alsoBlock));
    try {
      final result = await _reportMember(
        MemberReport(
          userId: event.userId,
          category: category,
          details: event.details,
          block: alsoBlock,
          blockScope: alsoBlock ? event.blockScope : null,
          conversationId: event.conversationId,
          messageIds: event.messageIds,
          source: event.source,
          callId: event.callId,
          storyCommentId: event.storyCommentId,
        ),
      );
      emit(ReportSent(result, category: category, alsoBlock: alsoBlock));
    } on Failure catch (failure) {
      emit(ReportFailed(failure, category: category, alsoBlock: alsoBlock));
    }
  }
}

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/usecases/get_faq.dart';
import 'help_event.dart';
import 'help_state.dart';

/// Help & FAQ: loads the server's FAQ and filters it by topic and search.
class HelpBloc extends Bloc<HelpEvent, HelpState> {
  HelpBloc({required GetFaq getFaq})
    : _getFaq = getFaq,
      super(const HelpInitial()) {
    on<HelpStarted>(_onLoad);
    on<HelpRetried>(_onLoad);
    on<HelpCategorySelected>(_onCategory);
    on<HelpQueryChanged>(_onQuery);
  }

  final GetFaq _getFaq;

  Future<void> _onLoad(HelpEvent event, Emitter<HelpState> emit) async {
    if (state is HelpLoading) return;
    emit(const HelpLoading());
    try {
      emit(HelpLoaded(await _getFaq()));
    } on Failure catch (failure) {
      emit(HelpFailure(failure));
    }
  }

  void _onCategory(HelpCategorySelected event, Emitter<HelpState> emit) {
    final current = state;
    if (current is! HelpLoaded) return;
    final known = current.document.categories.any(
      (category) => category.id == event.categoryId,
    );
    emit(
      HelpLoaded(
        current.document,
        categoryId: known ? event.categoryId : null,
        query: current.query,
      ),
    );
  }

  void _onQuery(HelpQueryChanged event, Emitter<HelpState> emit) {
    final current = state;
    if (current is! HelpLoaded) return;
    emit(
      HelpLoaded(
        current.document,
        categoryId: current.categoryId,
        query: event.query,
      ),
    );
  }
}

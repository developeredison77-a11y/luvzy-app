import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/registration.dart';
import '../../../domain/usecases/register_account.dart';
import 'setup_event.dart';
import 'setup_state.dart';

/// Saves the optional first-profile step after registration.
class SetupBloc extends Bloc<SetupEvent, SetupState> {
  SetupBloc({required CompleteProfileSetup completeProfileSetup})
    : _completeProfileSetup = completeProfileSetup,
      super(const SetupInitial()) {
    on<SetupSubmitted>(_onSubmitted);
  }

  final CompleteProfileSetup _completeProfileSetup;

  Future<void> _onSubmitted(
    SetupSubmitted event,
    Emitter<SetupState> emit,
  ) async {
    if (state is SetupSaving || state is SetupSaved) return;
    emit(const SetupSaving());
    try {
      await _completeProfileSetup(
        ProfileSetup(
          dateOfBirth: event.dateOfBirth,
          bio: event.bio,
          interests: event.interests,
        ),
      );
      emit(const SetupSaved());
    } on Object catch (error) {
      emit(SetupFailure(Failure.from(error)));
    }
  }
}

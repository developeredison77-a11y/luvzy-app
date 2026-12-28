import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../profile/edit_profile/presentation/widgets/date_of_birth_field.dart';
import '../../../gate/presentation/bloc/auth_gate_bloc.dart';
import '../../../gate/presentation/bloc/auth_gate_event.dart';
import '../bloc/age_gate_bloc.dart';
import '../bloc/age_gate_event.dart';
import '../bloc/age_gate_state.dart';
import '../widgets/age_gate_exits.dart';

/// Blocking: a member without a confirmed date of birth gives it here, once.
/// There is no "Later". The field starts empty (never a saved placeholder).
/// While the team reviews the date, the form gives way to the server's message
/// and pulling down reads the account again.
class ConfirmDateOfBirthPage extends StatefulWidget {
  const ConfirmDateOfBirthPage({super.key});

  @override
  State<ConfirmDateOfBirthPage> createState() => _ConfirmDateOfBirthPageState();
}

class _ConfirmDateOfBirthPageState extends State<ConfirmDateOfBirthPage> {
  DateTime? _dateOfBirth;

  void _onState(BuildContext context, AgeGateState state) {
    final l10n = appText;
    switch (state) {
      case AgeGateFailure(:final failure?)
          when failure.fieldError('date_of_birth') == null:
        AppToast.error(context, l10n.failureMessage(failure));
      case AgeGateSignOutRefused():
        AppToast.error(context, l10n.signOutInCallToast);
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<AgeGateBloc, AgeGateState>(
          listener: _onState,
          builder: (context, state) {
            final bloc = context.read<AgeGateBloc>();
            final saving = state is AgeGateSaving;
            final busy = saving || state is AgeGateSigningOut;
            final error = switch (state) {
              AgeGateFailure(:final dateError?) => l10n.dateOfBirthError(
                dateError,
              ),
              AgeGateFailure(:final failure?) => failure.fieldError(
                'date_of_birth',
              ),
              _ => null,
            };
            final review = state.review;
            return PageScroll(
              onRefresh: review == null
                  ? null
                  : () async => context.read<AuthGateBloc>().add(
                      const AuthGateRefreshRequested(),
                    ),
              children: [
                PageHeading(
                  eyebrow: l10n.ageGateConfirmEyebrow,
                  title: l10n.ageGateConfirmTitle,
                  subtitle: review == null
                      ? l10n.ageGateConfirmSubtitle
                      : l10n.failureMessage(review),
                ),
                if (review == null) ...[
                  DateOfBirthField(
                    value: _dateOfBirth,
                    errorText: error,
                    enabled: !busy,
                    onChanged: (value) {
                      setState(() => _dateOfBirth = value);
                      bloc.add(const AgeGateDateEdited());
                    },
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: saving
                        ? l10n.commonSaving
                        : l10n.ageGateConfirmAction,
                    busy: saving,
                    onPressed: busy
                        ? null
                        : () => bloc.add(AgeGateDateSubmitted(_dateOfBirth)),
                  ),
                  const SizedBox(height: 26),
                ],
                const AgeGateExits(),
              ],
            );
          },
        ),
      ),
    );
  }
}

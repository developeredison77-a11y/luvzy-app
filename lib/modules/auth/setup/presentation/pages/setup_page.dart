import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/validation/validators.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/registration.dart';
import '../../../domain/usecases/get_current_account.dart';
import '../bloc/setup_bloc.dart';
import '../bloc/setup_event.dart';
import '../bloc/setup_state.dart';

/// The optional first-profile step after registration: date of birth, a
/// short introduction and interests. "Skip for now" goes straight Home.
class SetupPage extends StatefulWidget {
  const SetupPage({this.getCurrentAccount, super.key});

  /// Reads the date of birth given at registration so it is not asked twice.
  final GetCurrentAccount? getCurrentAccount;

  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final _bio = TextEditingController();
  final Set<String> _interests = {};
  DateTime? _dateOfBirth;
  DateOfBirthError? _dobError;

  /// The member picked a date since the last save attempt: the server's
  /// date-of-birth message no longer applies to it.
  bool _dobEdited = false;

  @override
  void initState() {
    super.initState();
    _prefillDateOfBirth();
  }

  Future<void> _prefillDateOfBirth() async {
    final load = widget.getCurrentAccount;
    if (load == null) return;
    try {
      final account = await load();
      final known = account.dateOfBirth;
      if (!mounted || known == null || _dateOfBirth != null) return;
      setState(() => _dateOfBirth = known);
    } on Object {
      // The member can still pick the date by hand.
    }
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final latest = DateTime(now.year - AccountAge.minimum, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      // As at sign-up: 1 January, 25 years ago, calendar only (no typing).
      initialDate: _dateOfBirth ?? DateTime(now.year - 25, 1, 1),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      firstDate: DateTime(now.year - AccountAge.maximum),
      lastDate: latest,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dateOfBirth = picked;
      _dobError = null;
      _dobEdited = true;
    });
  }

  void _submit() {
    _dobEdited = false;
    final error = validateAdultDate(_dateOfBirth);
    final dateOfBirth = _dateOfBirth;
    if (error != null || dateOfBirth == null) {
      setState(() => _dobError = error ?? DateOfBirthError.required);
      return;
    }
    context.read<SetupBloc>().add(
      SetupSubmitted(
        dateOfBirth: dateOfBirth,
        bio: _bio.text,
        interests: [
          for (final value in SetupInterests.values)
            if (_interests.contains(value)) value,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<SetupBloc, SetupState>(
          listenWhen: (previous, current) => previous is SetupSaving,
          listener: (context, state) {
            switch (state) {
              case SetupSaved():
                context.go(AppRoutes.home);
              case SetupFailure(:final failure, :final dateOfBirthError)
                  when dateOfBirthError == null:
                AppToast.error(context, l10n.failureMessage(failure));
              default:
                break;
            }
          },
          builder: (context, state) {
            final busy = state is SetupSaving || state is SetupSaved;
            final dob = _dateOfBirth;
            final dobError = switch ((_dobError, state)) {
              (final DateOfBirthError local?, _) => l10n.dateOfBirthError(
                local,
              ),
              (_, SetupFailure(:final dateOfBirthError?)) when !_dobEdited =>
                dateOfBirthError,
              _ => null,
            };
            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.authSetupEyebrow,
                  title: l10n.authSetupTitle,
                  subtitle: l10n.authSetupSubtitle,
                ),
                InkWell(
                  onTap: busy ? null : _pickDate,
                  borderRadius: BorderRadius.circular(15),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.authSetupDobLabel,
                      errorText: dobError,
                      suffixIcon: const Icon(Icons.calendar_today_rounded),
                    ),
                    child: Text(
                      dob == null
                          ? l10n.authSetupDobChoose
                          : DateFormat.yMMMd(l10n.localeName).format(dob),
                      style: Styles.quicksand15.copyWith(
                        color: dob == null
                            ? colors.textDim
                            : colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _bio,
                  enabled: !busy,
                  maxLength: 500,
                  maxLines: 4,
                  minLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.authSetupIntroLabel,
                    hintText: l10n.authSetupIntroHint,
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.authSetupInterests, style: Styles.quicksand15Bold),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final value in SetupInterests.values)
                      FilterChip(
                        label: Text(_interestLabel(l10n, value)),
                        selected: _interests.contains(value),
                        selectedColor: Palette.purple.withValues(alpha: .35),
                        onSelected: busy
                            ? null
                            : (selected) => setState(
                                () => selected
                                    ? _interests.add(value)
                                    : _interests.remove(value),
                              ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                GradientButton(
                  label: busy ? l10n.commonSaving : l10n.authSetupStart,
                  busy: busy,
                  onPressed: busy ? null : _submit,
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: busy ? null : () => context.go(AppRoutes.home),
                    child: Text(l10n.authSetupSkip),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  static String _interestLabel(AppText l10n, String value) => switch (value) {
    'Travel' => l10n.authSetupInterestTravel,
    'Coffee' => l10n.authSetupInterestCoffee,
    'Music' => l10n.authSetupInterestMusic,
    'Art' => l10n.authSetupInterestArt,
    'Food' => l10n.authSetupInterestFood,
    'Books' => l10n.authSetupInterestBooks,
    'Fitness' => l10n.authSetupInterestFitness,
    _ => value,
  };
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/validation/validators.dart';
import '../../../../profile/edit_profile/presentation/widgets/date_of_birth_field.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/account.dart';
import '../../../domain/entities/otp.dart';
import '../bloc/register_bloc.dart';
import '../bloc/register_event.dart';
import '../bloc/register_state.dart';

/// What the registration page needs (route `extra`, from the OTP page).
class RegisterArgs {
  const RegisterArgs({
    required this.phone,
    required this.challengeId,
    required this.registrationToken,
  });

  /// E.164 phone number that was verified.
  final String phone;
  final String challengeId;
  final String registrationToken;
}

/// Create the account: name, free-text city, account type, date of birth and
/// the 18+ / Terms consent. Laravel's field errors are shown under their
/// fields.
class RegisterPage extends StatefulWidget {
  const RegisterPage({required this.phone, super.key});

  /// E.164 phone number that was verified.
  final String phone;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController(text: Account.defaultCity);
  final _referral = TextEditingController();
  final _fields = EditedFields();
  String _accountType = Account.roleGirl;
  // Starts on the latest 18+ date (today - 18 years); the member can change it.
  DateTime? _dateOfBirth = AccountAge.latestBirthDate();
  DateOfBirthError? _dobError;
  bool _adultConsent = false;
  bool _termsAccepted = false;
  bool _notifications = true;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _referral.dispose();
    super.dispose();
  }

  void _edited(String field) {
    _fields.edited(field);
    context.read<RegisterBloc>().add(RegisterFieldEdited(field));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    _fields.reset();
    final referral = _referral.text.trim().toUpperCase();
    final formValid = _form.currentState?.validate() ?? false;
    final dateOfBirth = _dateOfBirth;
    final dobError = validateAdultDate(dateOfBirth);
    setState(() => _dobError = dobError);
    if (!formValid || dobError != null || dateOfBirth == null) return;
    context.read<RegisterBloc>().add(
      RegisterSubmitted(
        name: _name.text.trim(),
        city: _city.text.trim(),
        accountType: _accountType,
        dateOfBirth: dateOfBirth,
        adultConsent: _adultConsent,
        termsAccepted: _termsAccepted,
        notificationsEnabled: _notifications,
        referralCode: _accountType == Account.roleBoy && referral.isNotEmpty
            ? referral
            : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<RegisterBloc, RegisterState>(
          // Only a new answer, not a field error being cleared.
          listenWhen: (previous, current) =>
              previous is RegisterSubmitting && current is RegisterFailure,
          listener: (context, state) {
            if (state is RegisterFailure && state.fieldErrors.isEmpty) {
              AppToast.error(context, l10n.failureMessage(state.failure));
            }
          },
          builder: (context, state) {
            final busy =
                state is RegisterSubmitting || state is RegisterSuccess;
            final errors = state.fieldErrors;
            String? error(String field) {
              final messages = errors[field];
              return messages == null || messages.isEmpty
                  ? null
                  : messages.first;
            }

            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.authEyebrowConnectionStartsHere,
                  title: l10n.registrationFormSubmit,
                  subtitle: l10n.registrationFormSubtitle,
                ),
                Text(
                  l10n.registrationFormPhoneVerified(
                    IndianPhone.national(widget.phone),
                  ),
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: 14),
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        key: _fields.key('name'),
                        controller: _name,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        decoration: InputDecoration(
                          labelText: l10n.registrationFormFullName,
                          errorText: error('name'),
                        ),
                        validator: _fields.guard('name', (value) {
                          final problem = validateName(value ?? '');
                          return problem == null
                              ? null
                              : l10n.nameError(problem);
                        }),
                        onChanged: (_) => _edited('name'),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        key: _fields.key('city'),
                        controller: _city,
                        enabled: !busy,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.addressCity],
                        decoration: InputDecoration(
                          labelText: l10n.registrationFormCity,
                          errorText: error('city'),
                        ),
                        validator: _fields.guard(
                          'city',
                          (value) => (value ?? '').trim().length < 2
                              ? l10n.registrationFormCityRequired
                              : null,
                        ),
                        onChanged: (_) => _edited('city'),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        l10n.registrationFormProfileType,
                        style: Styles.quicksand13SemiBold.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        segments: [
                          ButtonSegment(
                            value: Account.roleBoy,
                            label: Text(l10n.registrationFormBoy),
                          ),
                          ButtonSegment(
                            value: Account.roleGirl,
                            label: Text(l10n.registrationFormGirl),
                          ),
                        ],
                        selected: {_accountType},
                        onSelectionChanged: busy
                            ? null
                            : (value) {
                                setState(() {
                                  _accountType = value.first;
                                  // The code is for boys only.
                                  if (_accountType != Account.roleBoy) {
                                    _referral.clear();
                                  }
                                });
                                _edited('account_type');
                                _edited('referral_code');
                              },
                      ),
                      if (error('account_type') case final message?)
                        _FieldError(message),
                      if (_accountType == Account.roleBoy) ...[
                        const SizedBox(height: 14),
                        TextFormField(
                          key: _fields.key('referral_code'),
                          controller: _referral,
                          enabled: !busy,
                          textCapitalization: TextCapitalization.characters,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          inputFormatters: [
                            LengthLimitingTextInputFormatter(32),
                            const _UpperCaseFormatter(),
                          ],
                          decoration: InputDecoration(
                            labelText: l10n.registrationFormReferralCode,
                            errorText: error('referral_code'),
                          ),
                          onChanged: (_) => _edited('referral_code'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      DateOfBirthField(
                        value: _dateOfBirth,
                        enabled: !busy,
                        errorText: _dobError == null
                            ? error('date_of_birth')
                            : l10n.dateOfBirthError(_dobError!),
                        onChanged: (value) {
                          setState(() {
                            _dateOfBirth = value;
                            _dobError = null;
                          });
                          _edited('date_of_birth');
                        },
                      ),
                      const SizedBox(height: 12),
                      // Read the Terms and the Privacy Policy first; both
                      // checkboxes then sit together below them.
                      Wrap(
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => context.push(AppRoutes.terms),
                            child: Text(l10n.registrationFormReadTerms),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => context.push(AppRoutes.privacy),
                            child: Text(l10n.registrationFormReadPrivacy),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: () => context.push(AppRoutes.guidelines),
                            child: Text(l10n.registrationFormReadGuidelines),
                          ),
                        ],
                      ),
                      CheckboxListTile(
                        value: _adultConsent,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: busy
                            ? null
                            : (value) {
                                setState(() => _adultConsent = value ?? false);
                                _edited('adult_consent');
                              },
                        title: Text(
                          l10n.registrationFormAdultConsent,
                          style: Styles.quicksand13,
                        ),
                      ),
                      if (error('adult_consent') case final message?)
                        _FieldError(message),
                      CheckboxListTile(
                        value: _termsAccepted,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: busy
                            ? null
                            : (value) {
                                setState(() => _termsAccepted = value ?? false);
                                _edited('terms_accepted');
                              },
                        title: Text(
                          l10n.registrationFormTermsConsent,
                          style: Styles.quicksand13,
                        ),
                      ),
                      if (error('terms_accepted') case final message?)
                        _FieldError(message),
                      CheckboxListTile(
                        value: _notifications,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: busy
                            ? null
                            : (value) => setState(
                                () => _notifications = value ?? false,
                              ),
                        title: Text(
                          l10n.registrationFormNotificationsApp,
                          style: Styles.quicksand13,
                        ),
                      ),
                      for (final field in const [
                        'phone',
                        'challenge_id',
                        'registration_token',
                      ])
                        if (error(field) case final message?)
                          _FieldError(message),
                      const SizedBox(height: 14),
                      GradientButton(
                        label: busy
                            ? l10n.registrationFormCreating
                            : l10n.registrationFormSubmit,
                        busy: busy,
                        onPressed: busy || !_termsAccepted ? null : _submit,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                StateNote(
                  icon: Icons.lock_outline_rounded,
                  title: l10n.registrationFormSecureTitle,
                  message: l10n.registrationFormSecureMessage,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Keeps the referral code in capitals as the member types.
class _UpperCaseFormatter extends TextInputFormatter {
  const _UpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => newValue.copyWith(text: newValue.text.toUpperCase());
}

class _FieldError extends StatelessWidget {
  const _FieldError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(top: 6, start: 4),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: Styles.quicksand12.copyWith(color: Palette.danger),
      ),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../core/validation/validators.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../gate/presentation/widgets/auth_gate_listener.dart';
import '../../../otp/presentation/pages/otp_page.dart';
import '../bloc/login_bloc.dart';
import '../bloc/login_event.dart';
import '../bloc/login_state.dart';
import '../widgets/indian_mobile_input_formatter.dart';

/// Sign in with a mobile number, or ([link]) link a mobile number to an
/// account created with email and password. Both send a one-time code and
/// continue on the OTP page.
class LoginPage extends StatefulWidget {
  const LoginPage({this.link = false, this.registration = false, super.key});

  /// Query value of `?intent=` for the registration flow.
  static const intentParam = 'intent';
  static const registerIntent = 'register';

  /// The login page in registration mode ("Get started").
  static const registerLocation =
      '${AppRoutes.login}?$intentParam=$registerIntent';

  final bool link;

  /// Started from "Get started": the same code check, different copy.
  final bool registration;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _fields = EditedFields();
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerHint());
  }

  /// Asks the bloc for the device's own number once per page.
  void _offerHint() {
    if (!mounted || _typed || _phone.text.isNotEmpty) return;
    context.read<LoginBloc>().add(const LoginPhoneHintRequested());
  }

  @override
  void dispose() {
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    _fields.reset();
    if (!(_form.currentState?.validate() ?? false)) return;
    context.read<LoginBloc>().add(
      LoginCodeRequested(
        phoneDigits: _phone.text.trim(),
        email: widget.link ? _email.text : null,
        password: widget.link ? _password.text : null,
      ),
    );
  }

  void _onState(BuildContext context, LoginState state) {
    switch (state) {
      case LoginPhoneHinted(:final digits):
        // Typed text is never overwritten and nothing is submitted.
        if (!_typed && _phone.text.isEmpty) _phone.text = digits;
      case LoginCodeSent(:final challenge, :final phone, :final isLink):
        context.push(
          isLink ? AppRoutes.phoneLinkOtp : AppRoutes.otp,
          extra: OtpArgs(
            phone: phone,
            challengeId: challenge.challengeId,
            notice: challenge.serverMessage,
            link: isLink,
          ),
        );
      case LoginFailure(:final failure, :final fieldErrors)
          when fieldErrors.isEmpty:
        AppToast.error(context, appText.failureMessage(failure));
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final link = widget.link;
    return SessionNoticeListener(
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () => context.canPop()
                ? context.pop()
                : context.go(AppRoutes.welcome),
          ),
        ),
        body: SafeArea(
          top: false,
          child: BlocConsumer<LoginBloc, LoginState>(
            // Only a new answer, not a field error being cleared.
            listenWhen: (previous, current) =>
                previous is LoginSubmitting || current is LoginPhoneHinted,
            listener: _onState,
            builder: (context, state) {
              final busy = state is LoginSubmitting;
              final errors = state.fieldErrors;
              return PageScroll(
                children: [
                  PageHeading(
                    eyebrow: widget.registration
                        ? l10n.authLoginEyebrowRegistration
                        : l10n.authLoginEyebrowDefault,
                    title: link
                        ? l10n.authIntroTitleLink
                        : widget.registration
                        ? l10n.authIntroTitleVerify
                        : l10n.commonSignIn,
                    subtitle: link
                        ? l10n.authLoginSubtitleLink
                        : widget.registration
                        ? l10n.authLoginSubtitleRegistration
                        : l10n.authLoginSubtitleDefault,
                  ),
                  Form(
                    key: _form,
                    child: AutofillGroup(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (link) ...[
                            TextFormField(
                              key: _fields.key('email'),
                              controller: _email,
                              enabled: !busy,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.email],
                              decoration: InputDecoration(
                                labelText: l10n.authFieldEmail,
                                errorText: _first(errors, 'email'),
                              ),
                              validator: _fields.guard(
                                'email',
                                (value) => (value ?? '').trim().isEmpty
                                    ? l10n.authFieldEmailRequired
                                    : null,
                              ),
                              onChanged: (_) {
                                _fields.edited('email');
                                context.read<LoginBloc>().add(
                                  const LoginFieldEdited('email'),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              key: _fields.key('password'),
                              controller: _password,
                              enabled: !busy,
                              obscureText: true,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.password],
                              decoration: InputDecoration(
                                labelText: l10n.authFieldPassword,
                                errorText: _first(errors, 'password'),
                              ),
                              validator: _fields.guard(
                                'password',
                                (value) => (value ?? '').isEmpty
                                    ? l10n.authFieldPasswordRequired
                                    : null,
                              ),
                              onChanged: (_) {
                                _fields.edited('password');
                                context.read<LoginBloc>().add(
                                  const LoginFieldEdited('password'),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            key: _fields.key('phone'),
                            controller: _phone,
                            enabled: !busy,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [
                              AutofillHints.telephoneNumberNational,
                            ],
                            inputFormatters: [IndianMobileInputFormatter()],
                            decoration: InputDecoration(
                              labelText: l10n.authFieldMobile,
                              hintText: l10n.authFieldMobilePlaceholder,
                              prefixText: '+91 ',
                              errorText: _first(errors, 'phone'),
                            ),
                            validator: _fields.guard('phone', (value) {
                              final error = validateIndianPhone(value ?? '');
                              return error == null
                                  ? null
                                  : l10n.phoneError(error);
                            }),
                            onChanged: (_) {
                              _typed = true;
                              _fields.edited('phone');
                              context.read<LoginBloc>().add(
                                const LoginFieldEdited('phone'),
                              );
                            },
                            onFieldSubmitted: (_) => busy ? null : _submit(),
                          ),
                          const SizedBox(height: 20),
                          GradientButton(
                            label: busy
                                ? l10n.commonPleaseWait
                                : l10n.authSubmitSendCode,
                            busy: busy,
                            onPressed: busy ? null : _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Only the link page offers "Back"; sign-in and register no
                  // longer offer "Link an existing account" (owner decision).
                  if (link)
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: busy ? null : () => context.pop(),
                        child: Text(
                          l10n.authLinkBack,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  // Sign-in only: secure registration offers no "Create an account"
                  // and no "Link an existing account" (owner decision).
                  if (!link && !widget.registration)
                    Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: busy
                            ? null
                            : () => context.pushReplacement(
                                LoginPage.registerLocation,
                              ),
                        child: Text(
                          l10n.authLoginCreateAccountLink,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  StateNote(
                    icon: Icons.lock_outline_rounded,
                    title: l10n.authLoginSecureTitle,
                    message: l10n.authLoginSecureMessage,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static String? _first(Map<String, List<String>> errors, String field) {
    final messages = errors[field];
    return messages == null || messages.isEmpty ? null : messages.first;
  }
}

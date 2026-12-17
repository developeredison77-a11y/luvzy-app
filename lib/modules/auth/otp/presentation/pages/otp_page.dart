import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/otp.dart';
import '../../../register/presentation/pages/register_page.dart';
import '../bloc/otp_bloc.dart';
import '../bloc/otp_event.dart';
import '../bloc/otp_state.dart';
import '../widgets/otp_code_field.dart';

/// What the OTP page needs (route `extra`).
class OtpArgs {
  const OtpArgs({
    required this.phone,
    required this.challengeId,
    this.notice,
    this.link = false,
  });

  /// E.164 phone number the code was sent to.
  final String phone;
  final String challengeId;

  /// The server's message from the code request, shown as received (for
  /// example the demo-mode hint).
  final String? notice;
  final bool link;
}

/// Enter the 6-digit code. A known number signs in (the auth gate moves the
/// app on); a new one continues to registration.
class OtpPage extends StatefulWidget {
  const OtpPage({required this.args, super.key});

  final OtpArgs args;

  @override
  State<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends State<OtpPage> {
  final _field = GlobalKey<OtpCodeFieldState>();
  String _code = '';

  void _submit() {
    if (_code.length != OtpBloc.codeLength) {
      AppToast.error(context, appText.authOtpIncomplete);
      return;
    }
    FocusScope.of(context).unfocus();
    context.read<OtpBloc>().add(OtpSubmitted(_code));
  }

  void _onState(BuildContext context, OtpState state) {
    switch (state) {
      case OtpCodeReceived(:final code):
        // Same path as a typed code: the boxes fill, then submit.
        _field.currentState?.fill(code);
        _submit();
      case OtpRegistrationNeeded(:final registration):
        context.go(
          AppRoutes.register,
          extra: RegisterArgs(
            phone: registration.phone,
            challengeId: registration.challengeId,
            registrationToken: registration.registrationToken,
          ),
        );
      case OtpFailure(:final failure, codeError: null):
        AppToast.error(context, appText.failureMessage(failure));
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final args = widget.args;
    final digits = IndianPhone.national(args.phone);
    final masked = digits.length >= 4
        ? '+91 •••••• ${digits.substring(digits.length - 4)}'
        : args.phone;
    final notice = args.notice?.trim();
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.login),
        ),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<OtpBloc, OtpState>(
          listenWhen: (previous, current) =>
              previous is OtpVerifying || current is OtpCodeReceived,
          listener: _onState,
          builder: (context, state) {
            final busy = state is OtpVerifying || state is OtpSignedInState;
            final codeError = state is OtpFailure ? state.codeError : null;
            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.authLoginEyebrowOtp,
                  title: l10n.authLoginTitleOtp,
                  subtitle: l10n.authLoginSubtitleOtp(masked),
                ),
                if (notice != null && notice.isNotEmpty) ...[
                  Semantics(
                    liveRegion: true,
                    child: AppCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: Palette.violet,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              notice,
                              style: Styles.quicksand13.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                OtpCodeField(
                  key: _field,
                  enabled: !busy,
                  onChanged: (code) {
                    _code = code;
                    context.read<OtpBloc>().add(const OtpCodeEdited());
                  },
                ),
                if (codeError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        codeError,
                        textAlign: TextAlign.center,
                        style: Styles.quicksand13.copyWith(
                          color: Palette.danger,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 22),
                GradientButton(
                  label: busy
                      ? l10n.commonPleaseWait
                      : args.link
                      ? l10n.authLoginVerifyAndLink
                      : l10n.authSubmitVerifySignIn,
                  busy: busy,
                  onPressed: busy ? null : _submit,
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: busy
                        ? null
                        : () => context.canPop()
                              ? context.pop()
                              : context.go(AppRoutes.login),
                    child: Text(l10n.authOtpChangeNumber),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

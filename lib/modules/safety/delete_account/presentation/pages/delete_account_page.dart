import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_spinner.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../domain/entities/account_closure.dart';
import '../bloc/delete_account_bloc.dart';
import '../bloc/delete_account_event.dart';
import '../bloc/delete_account_state.dart';

/// Closes the signed-in member's account: type DELETE, optional reason,
/// `POST /account/deletion`. Refusals (422) are shown inline; on success the
/// session ends. Website: `DeleteAccountPage.tsx`. Also open to a member
/// waiting for verification or for Host Terms.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _confirmation = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _confirmation.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _back() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.safety);

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _back,
        ),
        title: Text(l10n.safetyDeleteAccountAction),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<DeleteAccountBloc, DeleteAccountState>(
          listenWhen: (previous, current) => current is DeleteAccountSuccess,
          listener: (context, state) {
            if (state is! DeleteAccountSuccess) return;
            final message = state.serverMessage;
            AppToast.success(
              context,
              message == null || message.trim().isEmpty
                  ? appText.safetyDeleteAccountClosed
                  : message,
            );
            context.go(AppRoutes.welcome);
          },
          builder: (context, state) {
            final busy =
                state is DeleteAccountSubmitting ||
                state is DeleteAccountSuccess;
            final failure = state is DeleteAccountFailure
                ? state.failure
                : null;
            return PageScroll(
              children: [
                PageHeading(
                  eyebrow: l10n.safetyCenterEyebrow,
                  title: l10n.safetyDeleteAccountTitle,
                  subtitle: l10n.safetyDeleteAccountBody,
                ),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _confirmation,
                        enabled: !busy,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 10,
                        decoration: InputDecoration(
                          labelText: l10n.safetyDeleteAccountConfirmLabel(
                            AccountClosure.confirmationWord,
                          ),
                          helperText: l10n.safetyDeleteAccountConfirmHelp,
                          counterText: '',
                        ),
                        onChanged: (text) => context
                            .read<DeleteAccountBloc>()
                            .add(DeleteAccountConfirmationChanged(text)),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _reason,
                        enabled: !busy,
                        maxLength: AccountClosure.reasonMaxLength,
                        minLines: 2,
                        maxLines: 4,
                        decoration: InputDecoration(
                          labelText: l10n.safetyDeleteAccountReasonLabel,
                          hintText: l10n.safetyDeleteAccountReasonHint,
                        ),
                      ),
                      if (failure != null) ...[
                        const SizedBox(height: 8),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _failureText(l10n, failure),
                            style: Styles.quicksand13SemiBold.copyWith(
                              color: Palette.danger,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Palette.danger,
                          foregroundColor: Palette.white,
                          minimumSize: const Size.fromHeight(
                            AppDimens.minTapTarget,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppDimens.buttonRadius,
                            ),
                          ),
                        ),
                        onPressed: state.canSubmit && !busy
                            ? () => context.read<DeleteAccountBloc>().add(
                                DeleteAccountSubmitted(reason: _reason.text),
                              )
                            : null,
                        child: BusyContent(
                          busy: busy,
                          busyLabel: l10n.safetyDeleteAccountDeleting,
                          spinnerColor: Palette.white,
                          style: Styles.quicksand15Bold.copyWith(
                            color: Palette.white,
                          ),
                          idle: Text(l10n.safetyDeleteAccountAction),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size.fromHeight(
                            AppDimens.minTapTarget,
                          ),
                        ),
                        onPressed: busy ? null : _back,
                        child: Text(l10n.commonActionCancel),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  l10n.safetyDeleteAccountNote,
                  style: Styles.quicksand12.copyWith(color: colors.textDim),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The server's reason for a refusal (`errors.account` and friends)
  /// before its general message.
  static String _failureText(AppText l10n, Failure failure) {
    for (final field in const ['account', 'confirmation', 'reason']) {
      final message = failure.fieldError(field);
      if (message != null && message.trim().isNotEmpty) return message;
    }
    for (final messages in failure.fieldErrors.values) {
      if (messages.isNotEmpty && messages.first.trim().isNotEmpty) {
        return messages.first;
      }
    }
    if (failure.kind == FailureKind.rateLimited) return l10n.errorsRateLimited;
    return l10n.failureMessage(failure);
  }
}

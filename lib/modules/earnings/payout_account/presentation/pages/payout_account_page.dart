import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../earnings/presentation/widgets/earnings_placeholders.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../earnings/presentation/widgets/payout_card.dart';
import '../bloc/payout_account_bloc.dart';
import '../bloc/payout_account_event.dart';
import '../bloc/payout_account_state.dart';

/// Adds or updates the host's payout account (`POST /host/payout-account`).
/// Only the last 4 digits come back; the full number is typed here, sent
/// once and never shown or logged. Open to a host who has not accepted the
/// current Host Terms yet.
class PayoutAccountPage extends StatefulWidget {
  const PayoutAccountPage({super.key});

  @override
  State<PayoutAccountPage> createState() => _PayoutAccountPageState();
}

class _PayoutAccountPageState extends State<PayoutAccountPage> {
  final _holder = TextEditingController();
  final _bank = TextEditingController();
  final _number = TextEditingController();
  final _ifsc = TextEditingController();
  final _fields = EditedFields();

  /// Whether the account number is shown, so it can be checked before saving.
  bool _showNumber = false;

  @override
  void dispose() {
    _holder.dispose();
    _bank.dispose();
    _number.dispose();
    _ifsc.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    setState(_fields.reset);
    context.read<PayoutAccountBloc>().add(
      PayoutAccountSubmitted(
        holderName: _holder.text,
        bankName: _bank.text,
        accountNumber: _number.text,
        ifsc: _ifsc.text,
      ),
    );
  }

  /// Hides the server's message for [field] as soon as the member edits it.
  void _edited(String field) {
    if (_fields.edited(field)) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.earnings),
        ),
        title: Text(l10n.earningsPayoutSheetTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<PayoutAccountBloc, PayoutAccountState>(
          listenWhen: (previous, current) =>
              current is PayoutAccountSaved ||
              current is PayoutAccountSaveFailed,
          listener: (context, state) {
            final l10n = appText;
            switch (state) {
              case PayoutAccountSaved():
                // The number is gone from the screen as soon as it is saved.
                _number.clear();
                AppToast.success(context, l10n.earningsPayoutSaved);
                if (context.canPop()) {
                  context.pop(true);
                } else {
                  context.go(AppRoutes.earnings);
                }
              case PayoutAccountSaveFailed(:final failure):
                if (failure.fieldErrors.isEmpty) {
                  AppToast.error(context, l10n.failureMessage(failure));
                }
              default:
                break;
            }
          },
          builder: (context, state) => PageScroll(
            children: [
              PageHeading(
                eyebrow: l10n.earningsPayoutSheetEyebrow,
                title: l10n.earningsPayoutSheetTitle,
                subtitle: l10n.earningsPayoutSheetNote,
              ),
              ..._body(context, state),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, PayoutAccountState state) {
    final l10n = appText;
    switch (state) {
      case PayoutAccountInitial() || PayoutAccountLoading():
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _body(
                context,
                const PayoutAccountReady(EarningsPlaceholders.payout),
              ),
            ),
          ),
        ];
      case PayoutAccountLoadFailed(:final failure):
        return [
          PageFailure(
            title: l10n.earningsUnavailableTitle,
            failure: failure,
            onRetry: () => context.read<PayoutAccountBloc>().add(
              const PayoutAccountRetried(),
            ),
          ),
        ];
      case PayoutAccountSaved():
        return const [SkeletonList(count: 1, itemHeight: 90)];
      case final PayoutAccountForm form:
        final busy = form is PayoutAccountSaving;
        final failure = form is PayoutAccountSaveFailed ? form.failure : null;
        final account = form.account;
        String? error(String field) =>
            _fields.visible(field, failure?.fieldError(field));
        return [
          if (account != null) ...[
            _CurrentAccount(account: account),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _holder,
            enabled: !busy,
            onChanged: (_) => _edited('account_holder_name'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: l10n.earningsPayoutSheetHolder,
              errorText: error('account_holder_name'),
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _bank,
            enabled: !busy,
            onChanged: (_) => _edited('bank_name'),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: l10n.earningsPayoutSheetBank,
              errorText: error('bank_name'),
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _number,
            enabled: !busy,
            onChanged: (_) => _edited('account_number'),
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            obscureText: !_showNumber,
            enableSuggestions: false,
            autocorrect: false,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(18),
            ],
            decoration: InputDecoration(
              labelText: l10n.earningsPayoutSheetNumber,
              errorText: error('account_number'),
              errorMaxLines: 3,
              suffixIcon: IconButton(
                key: const ValueKey('payout-number-visibility'),
                tooltip: _showNumber
                    ? l10n.earningsPayoutHideNumber
                    : l10n.earningsPayoutShowNumber,
                icon: Icon(
                  _showNumber
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _showNumber = !_showNumber),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _ifsc,
            enabled: !busy,
            onChanged: (_) => _edited('ifsc_code'),
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            enableSuggestions: false,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: l10n.earningsPayoutSheetIfsc,
              errorText: error('ifsc_code'),
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 16),
          GradientButton(
            label: l10n.earningsPayoutSheetSubmit,
            busyLabel: l10n.earningsPayoutSheetSaving,
            busy: busy,
            onPressed: _submit,
          ),
        ];
    }
  }
}

/// The account on file, masked, with its verification status.
class _CurrentAccount extends StatelessWidget {
  const _CurrentAccount({required this.account});

  final PayoutAccount account;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final (status, color) = PayoutCard.payoutStatus(l10n, account);
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.account_balance_outlined, color: Palette.violet),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${account.bankName} ${account.maskedNumber}',
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  '${account.holderName} · ${account.ifsc}',
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
                Text(
                  status,
                  style: Styles.quicksand11Bold.copyWith(color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/text/text.dart';
import '../../../../../core/navigation/app_routes.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/busy_back_guard.dart';
import '../../../../../shared/widgets/edited_fields.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/page_failure.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_scroll.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../domain/entities/withdrawal.dart';
import '../../../earnings/presentation/widgets/earnings_placeholders.dart';
import '../../../earnings/presentation/format/rupee_format.dart';
import '../../../earnings/presentation/widgets/pending_earnings_note.dart';
import '../bloc/withdraw_bloc.dart';
import '../bloc/withdraw_event.dart';
import '../bloc/withdraw_state.dart';

/// Requests a withdrawal of the host's earnings. Open to a host who has not
/// accepted the current Host Terms yet.
class WithdrawPage extends StatefulWidget {
  const WithdrawPage({super.key});

  @override
  State<WithdrawPage> createState() => _WithdrawPageState();
}

class _WithdrawPageState extends State<WithdrawPage> {
  final _amount = TextEditingController();
  final _fields = EditedFields();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    setState(_fields.reset);
    context.read<WithdrawBloc>().add(WithdrawSubmitted(_amount.text));
  }

  /// Hides the amount message as soon as the member edits the amount.
  void _edited() {
    if (_fields.edited('amount')) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // System Back waits while the withdrawal request is being sent.
    return BlocSelector<WithdrawBloc, WithdrawState, bool>(
      selector: (state) => state is WithdrawSubmitting,
      builder: (context, submitting) =>
          BusyBackGuard(busy: submitting, child: _scaffold(context)),
    );
  }

  Widget _scaffold(BuildContext context) {
    final l10n = appText;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.commonActionBack,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(AppRoutes.earnings),
        ),
        title: Text(l10n.earningsWithdrawSheetTitle),
      ),
      body: SafeArea(
        top: false,
        child: BlocConsumer<WithdrawBloc, WithdrawState>(
          listenWhen: (previous, current) =>
              current is WithdrawSucceeded || current is WithdrawFailed,
          listener: (context, state) {
            final l10n = appText;
            switch (state) {
              case WithdrawSucceeded():
                AppToast.success(context, l10n.earningsWithdrawalsRequested);
                if (context.canPop()) {
                  context.pop(true);
                } else {
                  context.go(AppRoutes.earnings);
                }
              case WithdrawFailed(:final failure):
                if (_fieldError(failure) == null) {
                  AppToast.error(context, l10n.failureMessage(failure));
                }
              default:
                break;
            }
          },
          builder: (context, state) => PageScroll(
            children: [
              PageHeading(
                eyebrow: l10n.earningsWithdrawSheetEyebrow,
                title: l10n.earningsWithdrawSheetTitle,
              ),
              ..._body(context, state),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, WithdrawState state) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    switch (state) {
      case WithdrawInitial() || WithdrawLoading():
        return [
          PageSkeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _body(
                context,
                const WithdrawReady(
                  EarningsPlaceholders.eligibility,
                  EarningsPlaceholders.payout,
                ),
              ),
            ),
          ),
        ];
      case WithdrawLoadFailed(:final failure):
        return [
          PageFailure(
            title: l10n.earningsUnavailableTitle,
            failure: failure,
            onRetry: () =>
                context.read<WithdrawBloc>().add(const WithdrawRetried()),
          ),
        ];
      case WithdrawSucceeded():
        return const [SkeletonList(count: 1, itemHeight: 90)];
      case final WithdrawForm form:
        final busy = form is WithdrawSubmitting;
        final eligibility = form.eligibility;
        final payout = form.payout;
        final error = switch (form) {
          WithdrawReady(:final amountIssue) => switch (amountIssue) {
            null => null,
            WithdrawAmountIssue.invalid =>
              l10n.earningsWithdrawSheetAmountInvalid,
            WithdrawAmountIssue.belowMinimum =>
              l10n.earningsWithdrawSheetBelowMinimum(
                formatRupees(locale, eligibility.minimum),
              ),
            WithdrawAmountIssue.aboveAvailable =>
              l10n.earningsWithdrawSheetAboveAvailable(
                formatRupees(locale, eligibility.withdrawable),
              ),
          },
          WithdrawFailed(:final failure) => _fieldError(failure),
          _ => null,
        };
        return [
          Text(
            l10n.earningsWithdrawSheetAvailable(
              formatRupees(locale, eligibility.withdrawable),
              formatRupees(locale, eligibility.minimum),
            ),
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
          PendingEarningsNote(
            pending: eligibility.pendingBalance,
            nextReleaseAt: eligibility.pendingNextReleaseAt,
            color: colors.textMuted,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _amount,
            enabled: !busy && form.canSubmit,
            onChanged: (_) => _edited(),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: InputDecoration(
              labelText: l10n.earningsWithdrawSheetAmountLabel(
                formatRupees(locale, eligibility.minimum),
              ),
              errorText: _fields.visible('amount', error),
              errorMaxLines: 3,
            ),
          ),
          if (eligibility.fee.enabled)
            ListenableBuilder(
              listenable: _amount,
              builder: (context, _) =>
                  _FeeBreakdown(fee: eligibility.fee, amount: _amount.text),
            ),
          if (payout != null) ...[
            const SizedBox(height: 10),
            Text(
              l10n.earningsWithdrawSheetPaidTo(
                '${payout.bankName} ${payout.maskedNumber}',
              ),
              style: Styles.quicksand13.copyWith(color: colors.textMuted),
            ),
          ],
          if (!eligibility.eligible && eligibility.blockingReasons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                eligibility.blockingReasons.join(' · '),
                style: Styles.quicksand12.copyWith(color: Palette.gold),
              ),
            ),
          if (payout == null) ...[
            const SizedBox(height: 10),
            StateNote(
              icon: Icons.account_balance_outlined,
              title: l10n.earningsPayoutEmptyTitle,
              message: l10n.earningsPayoutEmptyMessage,
            ),
            const SizedBox(height: 8),
            AppOutlineButton(
              label: l10n.earningsPayoutAdd,
              icon: Icons.add,
              onPressed: () => context.push(AppRoutes.payoutAccount),
            ),
          ],
          const SizedBox(height: 16),
          GradientButton(
            label: l10n.earningsWithdrawSheetSubmit,
            busyLabel: l10n.earningsWithdrawSheetSubmitting,
            busy: busy,
            onPressed: form.canSubmit ? _submit : null,
          ),
        ];
    }
  }

  /// The server's message for the amount, account or withdrawal field.
  static String? _fieldError(Failure failure) =>
      failure.fieldError('amount') ??
      failure.fieldError('withdrawal') ??
      failure.fieldError('payout_account_id');
}

/// The estimated fee and payout for the typed amount; empty until the amount
/// is a positive rupee amount.
class _FeeBreakdown extends StatelessWidget {
  const _FeeBreakdown({required this.fee, required this.amount});

  final WithdrawalFee fee;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final preview = fee.preview(amount);
    if (preview == null) return const SizedBox.shrink();
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final muted = Styles.quicksand13.copyWith(color: colors.textMuted);
    final strong = Styles.quicksand14Bold.copyWith(color: colors.textPrimary);
    // "5.00" reads as "5", "2.50" as "2.5".
    final percent = fee.percent.contains('.')
        ? fee.percent.replaceFirst(RegExp(r'\.?0+$'), '')
        : fee.percent;
    Widget row(String label, String value, TextStyle style) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 8),
          Text(value, style: style),
        ],
      ),
    );
    return Padding(
      key: const ValueKey('withdraw-fee-breakdown'),
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            l10n.earningsWithdrawFeeLabel(percent),
            formatRupees(locale, preview.feePaise / 100),
            muted,
          ),
          row(
            l10n.earningsWithdrawFeeHandling,
            preview.handlingPaise == 0
                ? l10n.earningsWithdrawFeeFree
                : formatRupees(locale, preview.handlingPaise / 100),
            muted,
          ),
          row(
            l10n.earningsWithdrawFeeReceive,
            formatRupees(locale, preview.netPaise / 100),
            strong,
          ),
          const SizedBox(height: 4),
          Text(
            l10n.earningsWithdrawFeeNote,
            style: Styles.quicksand11.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_tokens.dart';
import '../../../../core/text/english_text.dart';
import '../../../../core/network/customer_api.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/earnings_models.dart';
import '../state/earnings_providers.dart';

class EarningsScreen extends ConsumerWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final earnings = ref.watch(earningsProvider);
    return PageScroll(
      children: [
        PageHeading(
          eyebrow: 'YOUR REWARDS',
          title: 'Earnings',
          subtitle: 'Your earnings from calls and chats.',
        ),
        ...earnings.when(
          loading: () => const [
            LoadingSkeleton(height: 150, radius: 22),
            SizedBox(height: 12),
            LoadingSkeleton(height: 70, radius: 22),
          ],
          error: (error, _) => [_errorState(context, ref, error)],
          data: (snapshot) =>
              snapshot == null ? const [] : _content(context, ref, snapshot),
        ),
      ],
    );
  }

  Widget _errorState(BuildContext context, WidgetRef ref, Object error) {
    if (error is CustomerApiException && error.statusCode == 403) {
      return StateNote(
        icon: Icons.info_outline,
        title: 'Earnings are for hosts',
        message:
            'Earnings and withdrawals are available to paid host accounts. Coin purchases and call charges are listed in your wallet.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StateNote(
          icon: Icons.lock_outline,
          title: 'Earnings unavailable',
          message: error is CustomerApiException
              ? error.message
              : 'Your earnings could not be loaded. Check your connection and retry.',
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'Retry',
          icon: Icons.refresh,
          onPressed: () => ref.read(earningsProvider.notifier).reload(),
        ),
      ],
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    EarningsSnapshot snapshot,
  ) {
    final overview = snapshot.overview;
    final eligibility = snapshot.eligibility;
    final notifier = ref.read(earningsProvider.notifier);
    return [
      AppCard(
        gradient: const LinearGradient(
          colors: [Color(0xFF372065), Color(0xFF1A2140)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow('WITHDRAWABLE BALANCE'),
            const SizedBox(height: 8),
            Text(
              formatRupees(overview.withdrawableBalance),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
            ),
            Text(
              EnglishText.instance.t('earnings.balance.totals', {
                'lifetime': formatRupees(overview.lifetimeEarnings),
                'withdrawn': formatRupees(overview.totalWithdrawn),
              }),
              style: const TextStyle(color: AppTokens.muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: GradientButton(
                label: EnglishText.instance.t(
                  'earnings.balance.request_withdrawal',
                ),
                icon: Icons.account_balance_outlined,
                onPressed: eligibility.eligible && snapshot.payout != null
                    ? () => _withdraw(context, snapshot)
                    : null,
              ),
            ),
            if (!eligibility.eligible && eligibility.blockingReasons.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  eligibility.blockingReasons.join(' · '),
                  style: const TextStyle(color: AppTokens.muted, fontSize: 11),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 15),
      Text(
        'Earnings summary',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          _MetricCard(label: 'Today', metric: snapshot.statistics.today),
          _MetricCard(label: 'This week', metric: snapshot.statistics.thisWeek),
          _MetricCard(
            label: 'This month',
            metric: snapshot.statistics.thisMonth,
          ),
        ],
      ),
      const SizedBox(height: 15),
      _Chart(chart: snapshot.chart),
      const SizedBox(height: 15),
      StateNote(
        icon: Icons.info_outline,
        title: 'Separate balances',
        message:
            'Calling coins are purchased and cannot be withdrawn. Earnings are credited in rupees from your calls and chats and paid to your verified bank account.',
      ),
      const SizedBox(height: 15),
      Text(
        'Payout account',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      _PayoutCard(account: snapshot.payout, onEdit: () => _editPayout(context)),
      const SizedBox(height: 15),
      Text(
        'Recent activity',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 7),
      if (snapshot.transactions.items.isEmpty)
        StateNote(
          icon: Icons.receipt_long_outlined,
          title: 'No earnings yet',
          message: 'Earnings from calls and chats will appear here.',
        ),
      for (final item in snapshot.transactions.items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _TransactionRow(item: item),
        ),
      if (snapshot.transactions.hasMore)
        OutlineButton(
          label: snapshot.loadingMoreTransactions ? 'Loading…' : 'Load more',
          onPressed: snapshot.loadingMoreTransactions
              ? null
              : () => _guard(context, notifier.loadMoreTransactions),
        ),
      if (snapshot.withdrawals.items.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          'Withdrawal requests',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        for (final request in snapshot.withdrawals.items)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _WithdrawalRow(record: request),
          ),
        if (snapshot.withdrawals.hasMore) ...[
          const SizedBox(height: 8),
          OutlineButton(
            label: snapshot.loadingMoreWithdrawals ? 'Loading…' : 'Load more',
            onPressed: snapshot.loadingMoreWithdrawals
                ? null
                : () => _guard(context, notifier.loadMoreWithdrawals),
          ),
        ],
      ],
    ];
  }

  Future<void> _guard(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on CustomerApiException catch (error) {
      if (context.mounted) showLocalMessage(context, error.message);
    }
  }

  Future<void> _withdraw(
    BuildContext context,
    EarningsSnapshot snapshot,
  ) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _WithdrawSheet(snapshot: snapshot),
    );
    if (done == true && context.mounted) {
      showLocalMessage(
        context,
        'Withdrawal requested. We will review it soon.',
      );
    }
  }

  Future<void> _editPayout(BuildContext context) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => const _PayoutSheet(),
    );
    if (saved == true && context.mounted) {
      showLocalMessage(
        context,
        'Payout account saved. It will be verified before payouts.',
      );
    }
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.metric});
  final String label;
  final EarningsMetric metric;
  @override
  Widget build(BuildContext context) {
    final growth = metric.growth;
    return Expanded(
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 7),
        child: AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                metric.available ? formatRupees(metric.amount) : '—',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppTokens.muted, fontSize: 10),
              ),
              if (growth != null)
                Text(
                  '${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(growth.abs() < 10 ? 1 : 0)}%',
                  style: TextStyle(
                    fontSize: 10,
                    color: growth >= 0 ? AppTokens.good : AppTokens.danger,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.chart});
  final EarningsChart chart;

  String _short(double value) => value >= 1000
      ? '${(value / 1000).toStringAsFixed(1)}k'
      : value.round().toString();

  @override
  Widget build(BuildContext context) {
    final points = chart.points;
    final peak = points.fold<double>(
      0,
      (m, p) => (p.amount ?? 0) > m ? p.amount! : m,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            EnglishText.instance.t('earnings.chart.title', {
              'total': formatRupees(chart.total),
            }),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          if (points.isEmpty)
            Text(
              'No earnings in this period.',
              style: const TextStyle(color: AppTokens.muted, fontSize: 12),
            )
          else
            SizedBox(
              height: 116,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final point in points)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              _short(point.amount ?? 0),
                              style: const TextStyle(
                                color: AppTokens.dim,
                                fontSize: 8,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              height: peak > 0
                                  ? ((point.amount ?? 0) / peak * 70).clamp(
                                      2,
                                      70,
                                    )
                                  : 2,
                              decoration: BoxDecoration(
                                gradient: AppTokens.gradient,
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              point.label,
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: const TextStyle(
                                fontSize: 8,
                                color: AppTokens.dim,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.item});
  final EarningsTransaction item;

  (String, IconData) _kind(BuildContext context) => switch (item.type) {
    'video' => ('Video call', Icons.videocam_outlined),
    'audio' => ('Audio call', Icons.call_outlined),
    'call' => ('Call', Icons.videocam_outlined),
    'chat' => ('Chat package', Icons.chat_bubble_outline),
    _ => ('Adjustment', Icons.tune),
  };

  @override
  Widget build(BuildContext context) {
    final (title, icon) = _kind(context);
    final date = item.date?.toLocal();
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: AppTokens.surface3,
            child: Icon(icon, size: 17, color: AppTokens.violet),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (date != null)
                  Text(
                    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 10,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '${item.isCredit ? '+' : ''}${formatRupees(item.rupees)}',
            style: TextStyle(
              color: item.isCredit ? AppTokens.good : AppTokens.danger,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

const _knownWithdrawalStatuses = {
  'pending',
  'processing',
  'approved',
  'completed',
  'rejected',
  'failed',
  'cancelled',
};

String _statusLabel(BuildContext context, String status) {
  if (_knownWithdrawalStatuses.contains(status)) {
    return EnglishText.instance.t('earnings.withdrawals.status_$status');
  }
  // A status this app version does not know is shown as the server sent it.
  final text = status.replaceAll('_', ' ');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

class _WithdrawalRow extends StatelessWidget {
  const _WithdrawalRow({required this.record});
  final WithdrawalRecord record;
  @override
  Widget build(BuildContext context) {
    final method = record.bankName == null
        ? ''
        : ' · ${record.bankName} ${record.maskedAccount ?? ''}'.trimRight();
    return AppCard(
      child: Row(
        children: [
          Icon(
            record.status == 'completed'
                ? Icons.check_circle_outline
                : record.status == 'rejected'
                ? Icons.cancel_outlined
                : Icons.hourglass_top,
            color: record.status == 'completed'
                ? AppTokens.good
                : record.status == 'rejected'
                ? AppTokens.danger
                : AppTokens.gold,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${formatRupees(record.amount)}$method'),
                if (record.rejectionReason != null)
                  Text(
                    record.rejectionReason!,
                    style: const TextStyle(
                      color: AppTokens.muted,
                      fontSize: 10,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            _statusLabel(context, record.status),
            style: const TextStyle(color: AppTokens.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _PayoutCard extends StatelessWidget {
  const _PayoutCard({required this.account, required this.onEdit});
  final PayoutAccount? account;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final account = this.account;
    if (account == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StateNote(
            icon: Icons.account_balance_outlined,
            title: 'No payout account yet',
            message: 'Add your bank details to withdraw your earnings.',
          ),
          const SizedBox(height: 8),
          OutlineButton(
            label: 'Add payout account',
            icon: Icons.add,
            onPressed: onEdit,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Row(
            children: [
              const Icon(
                Icons.account_balance_outlined,
                color: AppTokens.violet,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${account.bankName} ${account.maskedNumber}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${account.holderName} · ${account.ifsc}',
                      style: const TextStyle(
                        color: AppTokens.muted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                switch (account.verificationStatus) {
                  'verified' => EnglishText.instance.t(
                    'earnings.payout.verified',
                  ),
                  'rejected' => EnglishText.instance.t(
                    'earnings.payout.rejected',
                  ),
                  _ => 'Pending verification',
                },
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: account.verified ? AppTokens.good : AppTokens.gold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'Update payout details',
          icon: Icons.edit_outlined,
          onPressed: onEdit,
        ),
      ],
    );
  }
}

String _firstError(CustomerApiException error, List<String> fields) {
  for (final field in fields) {
    final messages = error.fieldErrors[field];
    if (messages != null && messages.isNotEmpty) return messages.first;
  }
  return error.message;
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.eyebrow,
    required this.title,
    required this.children,
  });
  final String eyebrow;
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      19,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 18,
    ),
    child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTokens.dim,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            const SizedBox(height: 15),
            Eyebrow(eyebrow),
            const SizedBox(height: 7),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 21),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );
}

class _WithdrawSheet extends ConsumerStatefulWidget {
  const _WithdrawSheet({required this.snapshot});
  final EarningsSnapshot snapshot;
  @override
  ConsumerState<_WithdrawSheet> createState() => _WithdrawSheetState();
}

class _WithdrawSheetState extends ConsumerState<_WithdrawSheet> {
  static final _amountPattern = RegExp(
    r'^(0|[1-9][0-9]{0,11})(\.[0-9]{1,2})?$',
  );
  final _amount = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final account = widget.snapshot.payout;
    final amount = _amount.text.trim();
    if (account == null) return;
    if (!_amountPattern.hasMatch(amount)) {
      setState(
        () => _error = EnglishText.instance.t(
          'earnings.withdraw_sheet.amount_invalid',
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(earningsProvider.notifier)
          .requestWithdrawal(amount: amount, payoutAccountId: account.id);
      if (mounted) Navigator.pop(context, true);
    } on CustomerApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _firstError(error, const [
            'amount',
            'withdrawal',
            'payout_account_id',
          ]);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final eligibility = widget.snapshot.eligibility;
    final account = widget.snapshot.payout;
    return _SheetFrame(
      eyebrow: 'WITHDRAWAL',
      title: 'Request a withdrawal',
      children: [
        Text(
          EnglishText.instance.t('earnings.withdraw_sheet.available', {
            'available': formatRupees(eligibility.withdrawable),
            'minimum': formatRupees(eligibility.minimum),
          }),
          style: const TextStyle(color: AppTokens.muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: EnglishText.instance
                .t('earnings.withdraw_sheet.amount_label', {
                  'minimum': formatRupees(eligibility.minimum),
                  'maximum': formatRupees(eligibility.maximum),
                }),
            errorText: _error,
          ),
        ),
        if (account != null) ...[
          const SizedBox(height: 10),
          Text(
            EnglishText.instance.t('earnings.withdraw_sheet.paid_to', {
              'account': '${account.bankName} ${account.maskedNumber}',
            }),
            style: const TextStyle(color: AppTokens.muted, fontSize: 12),
          ),
        ],
        const SizedBox(height: 14),
        GradientButton(
          label: _busy ? 'Submitting…' : 'Submit withdrawal request',
          onPressed: _busy ? null : _submit,
        ),
      ],
    );
  }
}

class _PayoutSheet extends ConsumerStatefulWidget {
  const _PayoutSheet();
  @override
  ConsumerState<_PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends ConsumerState<_PayoutSheet> {
  final _holder = TextEditingController();
  final _bank = TextEditingController();
  final _number = TextEditingController();
  final _ifsc = TextEditingController();
  bool _busy = false;
  Map<String, List<String>> _errors = {};
  String? _error;

  @override
  void dispose() {
    _holder.dispose();
    _bank.dispose();
    _number.dispose();
    _ifsc.dispose();
    super.dispose();
  }

  String? _field(String key) => _errors[key]?.first;

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _errors = {};
      _error = null;
    });
    try {
      await ref
          .read(earningsProvider.notifier)
          .savePayoutAccount(
            holderName: _holder.text.trim(),
            bankName: _bank.text.trim(),
            accountNumber: _number.text.trim(),
            ifsc: _ifsc.text.trim().toUpperCase(),
          );
      if (mounted) Navigator.pop(context, true);
    } on CustomerApiException catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errors = error.fieldErrors;
          _error = error.fieldErrors.isEmpty ? error.message : null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
    eyebrow: 'PAYOUT ACCOUNT',
    title: 'Bank details',
    children: [
      Text(
        'Only the last 4 digits are shown after saving. Changing details requires verification again before payouts.',
        style: const TextStyle(color: AppTokens.muted, fontSize: 12),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _holder,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Account holder name',
          errorText: _field('account_holder_name'),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _bank,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Bank name',
          errorText: _field('bank_name'),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _number,
        keyboardType: TextInputType.number,
        obscureText: true,
        decoration: InputDecoration(
          labelText: 'Account number',
          errorText: _field('account_number'),
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _ifsc,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          labelText: 'IFSC code',
          errorText: _field('ifsc_code'),
        ),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _error!,
            style: const TextStyle(color: AppTokens.danger, fontSize: 12),
          ),
        ),
      const SizedBox(height: 14),
      GradientButton(
        label: _busy ? 'Saving…' : 'Save payout account',
        onPressed: _busy ? null : _submit,
      ),
    ],
  );
}

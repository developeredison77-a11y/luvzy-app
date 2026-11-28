import 'package:flutter/material.dart';

import '../../../../core/text/english_text.dart';

/// Read-only field that opens the date picker. Only adults can be selected.
class DateOfBirthField extends StatelessWidget {
  const DateOfBirthField({
    required this.value,
    required this.onChanged,
    this.errorText,
    super.key,
  });
  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String? errorText;

  static const _monthKeys = [
    'common.month_short.jan',
    'common.month_short.feb',
    'common.month_short.mar',
    'common.month_short.apr',
    'common.month_short.may',
    'common.month_short.jun',
    'common.month_short.jul',
    'common.month_short.aug',
    'common.month_short.sep',
    'common.month_short.oct',
    'common.month_short.nov',
    'common.month_short.dec',
  ];

  /// `5 Jan 2000`, with the month name in [l10n]'s language.
  static String format(DateTime date, [EnglishText? l10n]) {
    final language = l10n ?? EnglishText.instance;
    return '${language.number(date.day, grouping: false)} '
        '${language.t(_monthKeys[date.month - 1])} '
        '${language.number(date.year, grouping: false)}';
  }

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final newest = DateTime(now.year - 18, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? DateTime(now.year - 25, 1, 1),
      firstDate: DateTime(now.year - 110),
      lastDate: newest,
      helpText: 'Date of birth',
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    key: ValueKey(value),
    initialValue: value == null ? '' : format(value!, EnglishText.instance),
    readOnly: true,
    onTap: () => _pick(context),
    decoration: InputDecoration(
      labelText: 'Date of birth *',
      suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
      errorText: errorText,
    ),
  );
}

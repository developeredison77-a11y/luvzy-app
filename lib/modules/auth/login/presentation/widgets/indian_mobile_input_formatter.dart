import 'package:flutter/services.dart';

/// Keeps a mobile number field to 10 digits; a pasted `+91…` / `91…` number
/// loses its country code.
class IndianMobileInputFormatter extends TextInputFormatter {
  /// The 10-digit mobile number in a phone-hint [value] such as `+919876543210`,
  /// `91 98765-43210` or `09876543210`; null when it is not a valid Indian mobile.
  static String? fromHint(String? value) {
    var digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return RegExp(r'^[6-9]\d{9}$').hasMatch(digits) ? digits : null;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    }
    if (digits.length > 10) digits = digits.substring(0, 10);
    final cursor = newValue.selection.extentOffset.clamp(0, digits.length);
    return TextEditingValue(
      text: digits,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }
}

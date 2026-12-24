import 'package:flutter/services.dart';

/// Keeps a mobile number field to 10 digits; a pasted `+91…` / `91…` number
/// loses its country code.
class IndianMobileInputFormatter extends TextInputFormatter {
  /// The 10-digit mobile number in a phone-hint [value] such as `+919876543210`,
  /// `91 98765-43210` or `09876543210`; null when it is not a valid Indian mobile.
  ///
  /// Some SIMs store the number as `919876543210` (no `+`) and Google then
  /// puts its own region code in front: `+91919876543210`, or `+44919876543210`
  /// on a phone set to the UK (seen on a Realme RMX5250). So the 10 digits may
  /// follow any run of `91`, `0091` and `0`, and that run may itself follow
  /// one stray 1-3 digit region code. No real foreign number has that shape
  /// (a code, then `91`, then an Indian mobile). A plain foreign number such
  /// as `+447911123456` is refused. The number is still verified by OTP.
  static String? fromHint(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) return null;
    final mobile = digits.substring(digits.length - 10);
    final prefix = digits.substring(0, digits.length - 10);
    if (!_indianPrefix.hasMatch(prefix)) return null;
    return RegExp(r'^[6-9]\d{9}$').hasMatch(mobile) ? mobile : null;
  }

  static final _indianPrefix = RegExp(r'^(?:0?|(?:\d{1,3})?(?:0{0,2}91)+0?)$');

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

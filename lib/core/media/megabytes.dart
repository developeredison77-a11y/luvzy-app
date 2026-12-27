/// A byte count as the server's limits read: "2 MB", "1.5 MB". Rounds like the
/// server (one decimal under 10 MB, whole numbers from there; a trailing ".0"
/// is dropped).
String megabytes(int bytes) {
  final value = bytes / (1024 * 1024);
  final decimals = value < 10 ? 1 : 0;
  final factor = decimals == 1 ? 10 : 1;
  final text = (value * factor).round() / factor;
  final out = decimals == 1 && text != text.roundToDouble()
      ? text.toStringAsFixed(1)
      : text.round().toString();
  return '$out MB';
}

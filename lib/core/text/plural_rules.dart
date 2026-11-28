/// English plural categories used by the published text.
abstract final class PluralCategory {
  static const one = 'one';
  static const other = 'other';
}

enum PluralRule {
  oneI1V0;

  String select(num count) {
    final value = count.abs();
    return value == 1 ? PluralCategory.one : PluralCategory.other;
  }
}

/// An ISO 4217 currency with the number of decimal places its minor unit
/// carries.
///
/// Mahfaza never stores fractional money as floating point. Every amount is
/// an integer count of the currency's minor unit (piasters, halalas, fils),
/// and [minorUnits] is what lets us move between that count and the decimal
/// string people expect to see.
final class Currency {
  const Currency._(this.code, this.minorUnits);

  /// ISO 4217 alphabetic code, e.g. `EGP`.
  final String code;

  /// Decimal places in one major unit: 2 for EGP, 3 for KWD.
  final int minorUnits;

  static const Currency egp = Currency._('EGP', 2);
  static const Currency sar = Currency._('SAR', 2);
  static const Currency aed = Currency._('AED', 2);
  static const Currency kwd = Currency._('KWD', 3);
  static const Currency usd = Currency._('USD', 2);

  static const List<Currency> supported = [egp, sar, aed, kwd, usd];

  /// Looks up a supported currency by ISO code, case-insensitively.
  ///
  /// Throws [ArgumentError] for a currency Mahfaza does not support, so a
  /// malformed persisted value surfaces loudly instead of silently picking
  /// the wrong precision.
  static Currency fromCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final currency in supported) {
      if (currency.code == normalized) return currency;
    }
    throw ArgumentError.value(code, 'code', 'Unsupported currency');
  }

  @override
  bool operator ==(Object other) => other is Currency && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => code;
}

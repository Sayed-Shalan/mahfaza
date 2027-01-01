import '../../../core/domain/money.dart';

/// What moved in and out of the wallet during one month.
///
/// The balance answers "how much is there now". This answers "what happened
/// this month", which is the question a citizen asks before deciding whether
/// they can spend: a healthy balance and a month of heavy spending are not the
/// same situation.
final class MonthFlow {
  const MonthFlow({
    required this.month,
    required this.moneyIn,
    required this.moneyOut,
  });

  /// First day of the month this describes.
  final DateTime month;

  /// Everything that added to the balance: top-ups, money received and
  /// positive adjustments.
  final Money moneyIn;

  /// Everything that took from it: outgoing transfers, as a positive amount.
  final Money moneyOut;

  bool get isEmpty => moneyIn.isZero && moneyOut.isZero;

  @override
  String toString() => 'MonthFlow($month, in: $moneyIn, out: $moneyOut)';
}

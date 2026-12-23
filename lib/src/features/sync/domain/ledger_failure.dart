import 'dart:convert';

import '../../../core/domain/currency.dart';
import '../../../core/domain/money.dart';

/// Why a ledger entry is failed.
///
/// A failure is either the backend's own words, shown as they arrived, or the
/// case where a pull found the same write stored differently. The second one
/// carries the two amounts as numbers rather than a sentence, because the
/// screen has to say it in whichever language the citizen is reading.
sealed class LedgerFailure {
  const LedgerFailure();

  /// The form kept in the entry's failure reason column.
  String toStorage();

  /// Reads back what [toStorage] wrote.
  ///
  /// Anything that is not one of our structured reasons is the backend's
  /// message, which is shown as it came.
  static LedgerFailure parse(String raw) {
    if (!raw.startsWith('{')) return BackendRejection(raw);
    try {
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      if (decoded['kind'] == 'diverged') {
        final currency = Currency.fromCode(decoded['currency'] as String);
        return StoredDifferently(
          localAmount: Money(decoded['localMinor'] as int, currency),
          remoteAmount: Money(decoded['remoteMinor'] as int, currency),
        );
      }
    } on Object {
      // A malformed structured reason is still a reason. Showing it as text
      // loses less than dropping it.
    }
    return BackendRejection(raw);
  }
}

/// The backend refused the write and said why.
final class BackendRejection extends LedgerFailure {
  const BackendRejection(this.message);

  final String message;

  @override
  String toStorage() => message;
}

/// The backend holds this write with a different amount.
final class StoredDifferently extends LedgerFailure {
  const StoredDifferently({
    required this.localAmount,
    required this.remoteAmount,
  });

  /// What this device recorded.
  final Money localAmount;

  /// What the backend says it stored under the same idempotency key.
  final Money remoteAmount;

  @override
  String toStorage() => jsonEncode({
    'kind': 'diverged',
    'localMinor': localAmount.minorAmount,
    'remoteMinor': remoteAmount.minorAmount,
    'currency': localAmount.currency.code,
  });
}

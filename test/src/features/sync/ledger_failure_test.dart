import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/currency.dart';
import 'package:mahfaza/src/core/domain/money.dart';
import 'package:mahfaza/src/features/sync/domain/ledger_failure.dart';

void main() {
  test('a disagreement survives the round trip through storage', () {
    const failure = StoredDifferently(
      localAmount: Money(15000, Currency.egp),
      remoteAmount: Money(99000, Currency.egp),
    );

    final parsed = LedgerFailure.parse(failure.toStorage());

    expect(parsed, isA<StoredDifferently>());
    final typed = parsed as StoredDifferently;
    expect(typed.localAmount, const Money(15000, Currency.egp));
    expect(typed.remoteAmount, const Money(99000, Currency.egp));
  });

  test('a backend message is kept word for word', () {
    const message = 'Insufficient funds';
    final parsed = LedgerFailure.parse(message);

    expect(parsed, isA<BackendRejection>());
    expect((parsed as BackendRejection).message, message);
  });

  test('a malformed structured reason is shown as text, not dropped', () {
    const raw = '{"kind":"diverged","localMinor":';
    final parsed = LedgerFailure.parse(raw);

    expect(parsed, isA<BackendRejection>());
    expect((parsed as BackendRejection).message, raw);
  });

  test('an unknown structured kind falls back to text', () {
    const raw = '{"kind":"somethingElse"}';
    expect(LedgerFailure.parse(raw), isA<BackendRejection>());
  });
}

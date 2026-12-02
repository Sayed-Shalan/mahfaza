import 'package:flutter_test/flutter_test.dart';
import 'package:mahfaza/src/core/domain/failure.dart';
import 'package:mahfaza/src/core/domain/result.dart';

void main() {
  group('Result', () {
    test('fold dispatches to onOk for Ok', () {
      const result = Result<int>.ok(41);
      final text = result.fold(
        (value) => 'value ${value + 1}',
        (failure) => 'failure',
      );
      expect(text, 'value 42');
    });

    test('fold dispatches to onErr for Err', () {
      const result = Result<int>.err(NetworkFailure('offline'));
      final text = result.fold(
        (value) => 'value $value',
        (failure) => failure.message,
      );
      expect(text, 'offline');
    });

    test('map transforms the Ok value', () {
      const result = Result<int>.ok(2);
      expect(result.map((v) => v * 3), const Result<int>.ok(6));
    });

    test('map passes Err through unchanged', () {
      const Result<int> result = Err(NetworkFailure('offline'));
      expect(result.map((v) => v * 3), result);
    });

    test('flatMap chains a fallible step', () {
      const result = Result<int>.ok(2);
      final chained = result.flatMap(
        (v) => v > 1
            ? const Result<String>.ok('big')
            : const Result<String>.err(ValidationFailure('too small')),
      );
      expect(chained, const Result<String>.ok('big'));
    });

    test('flatMap propagates the original failure', () {
      const Result<int> result = Err(StorageFailure('disk full'));
      final chained = result.flatMap((v) => Result<String>.ok('$v'));
      expect(chained, const Result<String>.err(StorageFailure('disk full')));
    });

    test('accessors expose value or failure', () {
      const ok = Result<int>.ok(7);
      expect(ok.isOk, isTrue);
      expect(ok.valueOrNull, 7);
      expect(ok.failureOrNull, isNull);

      const err = Result<int>.err(UnexpectedFailure('boom'));
      expect(err.isErr, isTrue);
      expect(err.valueOrNull, isNull);
      expect(err.failureOrNull, isA<UnexpectedFailure>());
    });
  });

  group('Failure equality', () {
    test('same type and message are equal', () {
      expect(const NetworkFailure('offline'), const NetworkFailure('offline'));
    });

    test('different types with same message are not equal', () {
      expect(const NetworkFailure('x') == const StorageFailure('x'), isFalse);
    });

    test('RemoteFailure compares status code', () {
      expect(
        const RemoteFailure('err', statusCode: 500),
        isNot(const RemoteFailure('err', statusCode: 502)),
      );
    });
  });
}

import '../../../core/domain/money.dart';
import '../../sync/domain/ledger_failure.dart';

/// What moved the balance. Transfers are immutable once recorded: a wallet
/// ledger is append-only, corrections are new entries, never edits.
enum LedgerKind { topUp, transferOut, transferIn, adjustment }

/// Where this entry stands against the backend. The UI shows this honestly
/// instead of pretending offline writes already happened remotely.
enum SyncStatus { pending, synced, failed }

final class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.accountId,
    required this.kind,
    required this.amount,
    required this.status,
    required this.idempotencyKey,
    required this.createdAt,
    required this.updatedAt,
    this.counterparty,
    this.note,
    this.failureReason,
  });

  final String id;
  final String accountId;
  final LedgerKind kind;
  final Money amount;
  final SyncStatus status;

  /// Client-generated key the backend uses to deduplicate retries. This is
  /// what makes an offline transfer safe to retry: see ADR 0003.
  final String idempotencyKey;

  final DateTime createdAt;
  final DateTime updatedAt;
  final String? counterparty;
  final String? note;

  /// The backend's rejection reason, kept while the entry is failed so the
  /// owner can see why instead of only that it did.
  final String? failureReason;

  /// Why this entry is failed, or null while it is not.
  ///
  /// The stored reason is either the backend's message or a structured
  /// disagreement, and the screen needs to tell them apart to say the second
  /// one in the citizen's language.
  LedgerFailure? get failure =>
      failureReason == null ? null : LedgerFailure.parse(failureReason!);

  /// Signed effect on the account balance: outgoing transfers subtract.
  Money get signedAmount => switch (kind) {
    LedgerKind.transferOut => -amount,
    _ => amount,
  };

  LedgerEntry copyWith({
    SyncStatus? status,
    DateTime? updatedAt,
    String? failureReason,
  }) {
    return LedgerEntry(
      id: id,
      accountId: accountId,
      kind: kind,
      amount: amount,
      status: status ?? this.status,
      idempotencyKey: idempotencyKey,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      counterparty: counterparty,
      note: note,
      failureReason: failureReason ?? this.failureReason,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LedgerEntry &&
      other.id == id &&
      other.accountId == accountId &&
      other.kind == kind &&
      other.amount == amount &&
      other.status == status &&
      other.idempotencyKey == idempotencyKey &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.counterparty == counterparty &&
      other.note == note &&
      other.failureReason == failureReason;

  @override
  int get hashCode => Object.hash(
    id,
    accountId,
    kind,
    amount,
    status,
    idempotencyKey,
    createdAt,
    updatedAt,
    counterparty,
    note,
    failureReason,
  );
}

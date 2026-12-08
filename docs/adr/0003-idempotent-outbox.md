# ADR 0003: Idempotent outbox with client-generated keys

- Status: accepted
- Date: 2026-12-06

## Context

A transfer made offline has to reach the backend exactly once. The hard part
is not the happy path; it is every interruption: the app is killed after the
request leaves but before the response arrives, the connection drops mid
upload, the user taps sync twice. Retrying a write that already landed must
not move money twice, and the UI must never claim a write happened remotely
when it did not.

The alternative, generating keys on the server, pushes the problem into a
round trip: the client cannot retry a write whose key it never received.

## Decision

Every write that leaves the device carries an idempotency key generated on
the device before the write is committed, stored in the same transaction as
the ledger entry and its outbox operation.

- `LedgerRepository.record` runs one Drift transaction that inserts the
  ledger entry (status `pending`) and the outbox row. The key is a UUID v4
  generated inside that transaction, so a crash either keeps both rows or
  neither.
- `SyncGateway` implementations must be idempotent on that key: submitting a
  key the backend already accepted returns ok, never a second side effect.
  `FakeSyncGateway` models this with a set of accepted keys.
- `markSynced` and `markFailed` look entries up by idempotency key rather
  than by outbox row id, so an operation can be replayed after a crash
  without losing track of the entry it settles.
- The outbox row is removed only after the ledger entry has been updated, so
  a crash between the two steps replays a write the backend will deduplicate.

## Consequences

- Retrying is always safe, which is what lets the engine be a simple loop
  instead of a state machine with in-flight bookkeeping.
- Keys are part of the wire contract: a backend that ignores them breaks the
  exactly-once promise, and that requirement is stated on the interface.
- Ledger entries carry a unique idempotency key, which doubles as the join
  key between a UI row and its sync state.
- Cost: one extra column and one extra table row per write. Accepted.

## Alternatives considered

- **Server-assigned keys.** Requires connectivity to start a write, which is
  the thing this app cannot assume.
- **Deduplicate by payload hash.** Two legitimate identical transfers (same
  payee, same amount, same minute) would collapse into one.
- **At-most-once (no retry).** Silent money loss on any transient failure.

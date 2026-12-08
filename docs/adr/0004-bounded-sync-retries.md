# ADR 0004: FIFO drain with bounded retries and a poison cutoff

- Status: accepted
- Date: 2026-12-06

## Context

The outbox needs a policy for three questions: in what order operations
drain, how long a failing operation is retried, and what happens when it
never succeeds. A wallet cannot retry forever (a permanently rejected
transfer would block every later write behind it) and cannot drop silently
(the user would believe money moved when it did not).

## Decision

- **Strict FIFO.** `SyncEngine.syncOnce` reads pending operations in creation
  order and submits them in that order. Ledger writes are causally ordered: a
  transfer can depend on the balance an earlier top-up established, so a
  later operation must not overtake an earlier one.
- **Attempts counted in SQL.** `DriftOutboxQueue.recordFailure` increments
  the attempt counter with `attempts = attempts + 1` in the database, not by
  reading a value into Dart and writing it back, so two overlapping passes
  cannot lose an increment.
- **Bounded retries.** `maxAttempts` defaults to five, roughly a day of
  hourly retries. A rejection below the limit leaves the operation queued and
  reports it as retried.
- **Poison cutoff.** At the limit the engine marks the ledger entry `failed`
  with the backend's reason and removes the outbox row. The activity list
  shows a failed chip; a human resolves it. The engine never loops on an
  operation the backend keeps rejecting.
- **Replay safety.** Each pass is stateless: an interrupted pass simply runs
  again, because every submission is idempotent (ADR 0003).

## Consequences

- The queue cannot wedge: a poison operation leaves after a bounded number of
  passes.
- One slow or failing operation delays later ones until it is retried or
  declared poison. That is the price of causal ordering, and it is visible in
  the UI rather than hidden.
- Retry state lives in the database, so it survives restarts and is testable
  without timers.
- `SyncSummary` exposes processed/synced/retried/failed counts; the home
  screen's snackbar and the tests both read it.

## Alternatives considered

- **Unbounded retry.** Guarantees a stuck queue behind any permanently
  invalid write.
- **Parallel drain.** Faster on a large queue, but breaks causal ordering and
  multiplies in-flight failure modes.
- **Exponential backoff with timers.** Useful for a background scheduler;
  Mahfaza syncs on demand, so the pass boundary already spaces attempts.

# ADR 0001: Offline-first, local-first architecture

- Status: accepted
- Date: 2026-12-02

## Context

A wallet that stops working when the network drops is not a wallet users
trust. In the markets Mahfaza targets, connectivity is intermittent by
default: metro tunnels, crowded events, prepaid data running out. At the
same time, money screens must never show a state that did not happen; a
transfer the user made offline must survive an app restart and reach the
server exactly once.

## Decision

The local database is the source of truth for the UI. All reads come from
Drift (SQLite); all writes commit locally first and enqueue an operation in
an outbox table in the same transaction. A background sync engine pushes
outbox operations with client-generated idempotency keys and pulls server
changes with a monotonic cursor.

The remote API sits behind a repository interface. Mahfaza ships a fake
implementation with configurable latency and failure injection so every sync
scenario is reproducible in tests and demos.

## Consequences

- The UI never blocks on the network. Loading spinners on read paths are
  gone by construction.
- Optimistic state is explicit: a transaction carries `pending`, `synced` or
  `failed` status and the UI shows it honestly.
- Exactly-once delivery is approximated with idempotency keys plus
  server-side deduplication, the same approach payment APIs use. The fake
  backend models the deduplication so the behavior is testable end to end.
- Conflict surface stays small because transfers are append-only ledger
  entries. What cannot conflict (immutable events) is separated from what
  can (profile, settings), which is ADR 0003's subject.
- Cost: every feature pays a local-persistence tax, and the sync engine is
  real code with real edge cases. Accepted deliberately; those edge cases
  are the point of this project.

## Alternatives considered

- **Server-first with offline cache.** Simpler, but reads and writes fail or
  lie when offline, which violates the core promise.
- **CRDTs.** Elegant, but unnecessary: money movement is an append-only
  ledger with a single writer per device session, and the operational cost
  of CRDT infrastructure is not justified here.

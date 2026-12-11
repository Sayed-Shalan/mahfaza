# ADR 0007: Conflict handling for mutable records

- Status: accepted
- Date: 2026-12-11

## Context

The outbox in ADR 0003 makes writes from *this* device safe to retry. It says
nothing about the case where another device changed the same record, because
until now every synced record was immutable: a ledger entry is created once
and only its status moves. The account profile is the first mutable record
(the owner name and the currency, which the owner can edit), and it needs a
different policy.

Three versions matter for a mutable record:

- the **base**: the version both sides last agreed on, which is what makes
  "who changed it?" answerable at all;
- the **local** copy on this device;
- the **remote** copy on the server.

Without a stored base, every difference looks like a conflict, including the
common case where only one side edited. With a base, the comparison is exact:
a side that still matches the base did not change.

## Decision

- **Store the base per record.** `ProfileSyncService` keeps the last agreed
  profile in the `sync_metadata` table under `profileBase:<accountId>`, as
  JSON. The row is written on every successful pass, so the base always
  describes what both sides hold.
- **Classify against the base, not against each other.** `ProfileConflictResolver`
  returns one of: in sync, remote applied (only the server changed), local
  pushed (only this device changed), or a conflict (both changed, or no base
  exists yet because the record was created independently on two devices).
- **Resolve with a total order.** A conflict is settled by comparing versions:
  `updatedAt` first, then `revision` (a per-device write counter), then the
  content itself. The order is total, so both devices evaluate the same
  comparison and reach the same answer with no coordinator and no server
  clock. The content keys exist only so the order cannot tie.
- **Keep the losing value.** A resolved conflict is written to `sync_conflicts`
  with both versions in full and the time it was resolved. The home screen
  shows the value that is in force now and keeps showing it until the owner
  dismisses it. A silently overwritten name is the failure mode this ADR
  exists to prevent.
- **Version stamps come from the writer.** A version applied from the server
  keeps the server's `updatedAt` and `revision` (`applyRemoteProfile`); only a
  local write bumps them. Re-stamping on arrival would make the next pass see
  a change that never happened.
- **Schema v2.** `wallet_accounts` gains `updatedAt` and `revision`; the
  migration backfills them from `createdAt` and revision 1, so a v1 database
  reads as "last edited when it was created". `sync_conflicts` is new. Both
  are covered by a migration test that upgrades a hand-written v1 database.

## Consequences

- One-sided edits sync without prompting; only genuine double edits produce a
  notice. That ratio is the point: a conflict UI that fires on every sync gets
  dismissed without being read.
- Last-writer-wins loses the loser's *intent* even though it keeps its value.
  For a single text field that is acceptable; it would not be for a list or a
  document, where a merge would be needed.
- The pass reads before it writes, so it needs the network. It is triggered by
  the same sync action as the outbox and fails independently: a failed profile
  fetch reports an error and leaves the outbox drain untouched.

## Alternatives considered

- **Server-authoritative (server always wins).** Simplest, but an offline edit
  would be discarded with no trace, which is exactly the dishonest behaviour
  an offline-first app must avoid.
- **Per-field merge.** Right for structured documents; for two scalar fields
  it adds machinery without changing any outcome.
- **CRDTs.** Would remove the ordering rule entirely, but the ledger already
  needs a strict FIFO outbox (ADR 0004); adding a second, CRDT-shaped data
  model for one record is not worth the surface.

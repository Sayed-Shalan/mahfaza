# ADR 0009: When a pulled entry disagrees with a pending write

- Status: accepted
- Date: 2026-12-21

## Context

A pull matches the backend's entries against the local ledger by entry id and
by idempotency key. A match on the key means the backend holds a write this
device made: the transfer left the device, the backend stored it, and only the
local status is behind. Until now the pull assumed the two copies were the same
row and marked the local entry synced. That assumption is wrong whenever the
backend stored something else under the same key, and the failure is silent: a
transfer of EGP 150.00 shown as landed while the backend holds EGP 990.00 looks
exactly like a transfer of EGP 150.00 shown as landed.

A resend cannot repair this. The idempotency key is what makes retries safe
(ADR 0003), so a resubmission is an idempotent replay of the key the backend
already stored; it changes nothing and the pass would loop.

## Decision

- **Compare content, not identity.** When the pull matches a pending local
  entry, it compares what the entry is for: kind, amount and currency,
  counterparty, note. Status and timestamps are deliberately excluded, since a
  local row is pending and the backend's copy is settled by definition.
- **Agreement means reconciled.** Same content on both sides: the entry is
  marked synced and its outbox row is dropped, which is the case ADR 0003 was
  built for.
- **Disagreement means failed, with the difference named.** The entry keeps the
  local content on screen, is marked failed, and carries a reason listing the
  fields that differ (`amount 15000 EGP vs 99000 EGP`). It reuses the failure
  surface the activity list already renders, so a disagreement is as visible as
  a rejection and reaches the owner the same way.
- **The reason is stored as data, not prose.** A different amount is kept as
  the two amounts (`LedgerFailure`, serialized into the existing reason
  column), so the activity list can say it in the citizen's language with both
  amounts formatted for them. A difference in another field keeps a field list,
  which is a diagnostic rather than something the owner reads as a sentence.
- **The difference is reported, not resolved.** This layer has no authority to
  decide which copy is right: the local amount is what the owner typed, and the
  backend's amount is what a server says it stored. Picking a winner silently is
  the failure mode, so the pass counts the disagreement (`diverged` in the pull
  summary) and leaves the decision to the owner.
- **The owner can take the backend's amount.** Refusing to pick a winner is
  not the same as leaving no way out: the activity row offers "Use the
  backend's amount", which replaces the local amount with the one the backend
  stored, marks the entry synced, and records the replaced value in the sync
  metadata. The alternative, editing the row silently, is the failure this ADR
  exists to prevent.
- **A disagreement is not retryable.** The retry action only applies to a
  rejected request. A diverged entry keeps its failure and offers no retry,
  because the resend would be a replay and the next pull would find the same
  difference; the repository refuses it too, so no other caller can loop.
- **Only pending rows are compared.** An entry already synced is never
  rewritten by a pull: the ledger is append-only (ADR 0001), so a differing
  remote copy of a settled entry is not an edit to apply but a bug to observe.

## Consequences

- A silent money discrepancy becomes a visible one. The owner sees a failed
  entry with both amounts instead of a tick next to the wrong number.
- The entry is failed rather than pending, so the queue does not retry a write
  that a replay cannot fix. The retry button stays available, and a retry is
  harmless: it is a replay, and the next pull re-evaluates the comparison.
- The comparison is field-by-field on a fixed set. A field added to the entry
  later is not compared until it is added here, which is a real cost of keeping
  the rule explicit instead of hashing the whole row.

## Alternatives considered

- **Server wins.** Simplest, and wrong for the same reason ADR 0007 rejects it:
  an offline write would be discarded with no trace.
- **Local wins, always resend.** The key makes the resend a no-op, so nothing
  would change; the entry would stay pending forever.
- **Refuse the pull and retry later.** Turns a permanent disagreement into an
  infinite loop and hides the money difference behind a sync error.
- **Store both copies as a conflict record.** Right for the mutable profile
  (ADR 0007), where both versions are the same shape and the UI shows a notice.
  A ledger entry is append-only, so the honest record of a disagreement is the
  entry itself plus the reason.

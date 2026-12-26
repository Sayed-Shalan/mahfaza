# ADR 0010: What the balance counts

- Status: accepted
- Date: 2026-12-26

## Context

The balance was the sum of every ledger row. That was invisible while every
row eventually became synced: the difference between "all rows" and "rows that
stand" only appears when a row stops standing.

Two such rows exist now. A **failed** entry is one the backend refused, or one
that exhausted its retries: the transfer did not happen, so counting it shows
money that never moved. A **diverged** entry (ADR 0009) is one the backend
holds with a different amount: counting the local amount shows a number the
backend disagrees with, and counting the backend's amount would show money this
device never recorded.

Meanwhile a **pending** entry is a write the citizen made that has not reached
the backend yet. Offline-first means the wallet reflects it: a transfer made in
a tunnel is still a transfer, and the row says "pending" so nothing is hidden.

## Decision

- **The balance counts the entries that stand.** Pending and synced count;
  failed does not. A diverged entry is failed, so it does not count either.
- **Pending keeps counting.** The alternative, counting only what the backend
  acknowledged, would make the balance jump backwards every time the network
  dropped, which is the opposite of what an offline-first wallet promises.
- **A retry puts the entry back in the sum.** Retrying moves it to pending, so
  it counts again while it is on its way. The balance follows the queue.
- **The rule lives with the read, not with the write.** `watchBalance` filters
  on status as it sums, so there is no second stored total to fall out of step
  with the ledger, and a status change re-emits the balance through the same
  stream the screen already watches.

## Consequences

- The balance can differ from "sum of the activity list" by exactly the failed
  rows, which is correct and is the one place a reader might expect otherwise.
  The failed rows are marked failed in the list, so the difference is visible
  rather than mysterious.
- A diverged entry lowers the balance by nothing at all, and the owner sees the
  entry as failed with both amounts (ADR 0009) instead of a balance that is
  quietly wrong.
- If a future status is added, the filter has to decide about it. That is
  deliberate: money decisions should be explicit.

## Alternatives considered

- **Count only synced entries.** Honest about the backend, dishonest about the
  citizen's own writes: an offline transfer would vanish from the balance and
  reappear later.
- **Store a running total on the account row.** Faster to read and a second
  source of truth to keep in step with every status change; the ledger is small
  and already streamed.
- **Count everything and mark the balance as approximate.** "Approximate" money
  is not a thing a wallet should show.

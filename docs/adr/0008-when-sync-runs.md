# ADR 0008: When sync runs

- Status: accepted
- Date: 2026-12-19

## Context

The engine has had three separate jobs since ADR 0007 and the pull work: drain
the outbox, pull what the backend holds, and reconcile the mutable profile.
Until recently they only ran when someone tapped the sync button, which meant a
wallet left closed overnight showed yesterday's balance until the citizen
thought to press it. A wallet that only catches up on demand is offline-first in
one direction.

The obvious alternative, a timer, has its own problems: it burns battery while
the app is closed, it fires while the device is asleep and gets deferred by the
platform anyway, and a periodic pass against a real backend is a rate-limit
conversation nobody wants to have for a demo.

## Decision

- **One run, one order.** `SyncController.run` drains the outbox, pulls, then
  reconciles the profile. Order matters: a pulled entry must not be confused
  with a write this device still has to send, and the profile reconciliation
  reads the server's copy, so it belongs after the pull.
- **Resume is the trigger.** `SyncOnResume` observes the app lifecycle and runs
  the controller when the app returns to the foreground. That is when a wallet
  is reopened and when there is something to catch up on, and it costs nothing
  while the app is closed.
- **The button stays.** A citizen who wants fresh numbers now should not have to
  background and reopen the app; both paths call the same controller.
- **No overlapping passes.** The controller refuses a second run while one is in
  flight, so a resume during a manual sync is dropped rather than doubling the
  work or racing the cursor.
- **The screen says how fresh it is.** The home screen shows the time of the
  last successful drain from `sync_metadata`, because offline-first means the
  balance can legitimately be old, and pretending otherwise is the dishonesty
  this app is built to avoid.

## Consequences

- A returning user sees current numbers without doing anything, and a first
  launch after a long gap does one pass rather than a burst.
- Sync does not happen while the app stays in the foreground for a long time.
  That is acceptable for a demo wallet; a production app would add a foreground
  timer with backoff, and the controller is the single place to add it.
- A failed resume pass is silent unless the citizen is looking: it returns a
  failure to its caller and the snackbar only appears on the button path. A
  visible background-failure surface is future work, and the freshness line is
  what would expose a persistently stale wallet.

## Alternatives considered

- **Periodic timer.** Costs battery and rate limit for freshness nobody is
  looking at; the platform defers it anyway while the app is backgrounded.
- **Push from the backend.** The right answer for a real wallet, and out of
  scope for an app whose backend is a fake behind an interface.
- **Sync on every screen open.** Noisy and hard to reason about; a single
  lifecycle trigger plus a manual button covers the same ground with less code.

# Contributing

## Setup

```sh
flutter pub get
flutter analyze
flutter test
```

Flutter 3.35 / Dart 3.9 or newer. Generated files are committed: localization
code lives in `lib/l10n/` and the drift code in
`lib/src/features/wallet/data/app_database.g.dart`. After changing an ARB file
run `flutter gen-l10n`; after changing a drift table run
`dart run build_runner build --delete-conflicting-outputs`.

## Branches and commits

- Work on a short-lived branch off `main`: `feat/...`, `fix/...`, `test/...`,
  `docs/...`, `refactor/...`, `chore/...`.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/)
  with a scope that names the feature: `feat(sync): ...`,
  `fix(wallet): ...`, `test(auth): ...`. Imperative subject, no emoji, no
  "update" or "wip".
- Open a pull request with a description of what changed and why. Squash
  merge; the branch is deleted afterwards. Nothing lands on `main` directly.

## What a change must include

- `dart format .`, `flutter analyze` and `flutter test` clean.
- Tests for new behavior. Money and sync logic need unit tests for the
  failure paths, not only the happy path; UI changes need a widget test that
  asserts what a user sees.
- A new architecture decision gets an ADR in `docs/adr/`, numbered, with
  context, decision, consequences and the alternatives that were rejected.

## Design rules worth knowing before you touch the code

- The local database is the source of truth; every write commits locally
  first and enqueues an outbox operation in the same transaction
  ([ADR 0001](docs/adr/0001-offline-first-architecture.md),
  [ADR 0003](docs/adr/0003-idempotent-outbox.md)).
- Money is integer minor units; never introduce a `double` amount
  ([ADR 0002](docs/adr/0002-money-representation.md)).
- Sync is FIFO with bounded retries; a poison operation leaves the queue and
  its entry is marked failed rather than retried forever
  ([ADR 0004](docs/adr/0004-bounded-sync-retries.md)).
- Every user-facing string is in the ARB files and every screen must work in
  Arabic RTL ([ADR 0006](docs/adr/0006-localization-and-rtl.md)).

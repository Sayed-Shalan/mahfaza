# Mahfaza

An offline-first digital wallet for Flutter: send money, track a ledger, and
keep working with no connection, then sync when one comes back.

[![ci](https://github.com/Sayed-Shalan/mahfaza/actions/workflows/ci.yml/badge.svg)](https://github.com/Sayed-Shalan/mahfaza/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Mahfaza (محفظة, "wallet") is a portfolio-grade reference app, not a payment
product. It talks to a mock backend behind a repository interface, holds no
real money, and exists to demonstrate how I structure a production Flutter
codebase: offline-first data, encrypted local storage, typed failures, and
money arithmetic that never touches a double.

## Screenshots

Rendered from the app itself at 1080x2160, in both languages.

| Home (English) | Home (Arabic, RTL) |
| --- | --- |
| ![Wallet home in English](docs/screenshots/home_en.png) | ![Wallet home in Arabic](docs/screenshots/home_ar.png) |

| Send money | PIN setup |
| --- | --- |
| ![Send money](docs/screenshots/send_en.png) | ![PIN setup](docs/screenshots/pin_setup_en.png) |

Regenerate after a UI change:

```sh
flutter test tool/screenshots_test.dart --update-goldens
```

The harness sits outside `test/`, so CI never compares pixels: it produces
documentation, it does not assert anything. It loads Roboto, MaterialIcons and
Noto Kufi Arabic by hand, because the test binding otherwise draws every glyph
as a placeholder box.

## What it demonstrates

- **Offline-first sync, both directions.** Every write commits locally first
  and lands in an outbox; the engine drains it with idempotency keys, then
  pulls what the backend holds, so money that arrived while the device was
  closed appears on the next pass. A write the backend already accepted comes
  back as synced rather than stuck pending. Mutable records are reconciled
  against the last agreed version: a one-sided edit syncs quietly, a genuine
  double edit resolves by a total order and is shown to the owner instead of
  being lost ([ADR 0007](docs/adr/0007-mutable-record-conflicts.md)). A write
  the backend keeps rejecting is marked failed with its reason and can be
  retried without risking a second transfer. Sync runs on resume and on demand,
  one ordering, never overlapping ([ADR 0008](docs/adr/0008-when-sync-runs.md)),
  and the home screen says how fresh the numbers are. The UI never blocks on
  the network.
- **Correct money handling.** All amounts are integer minor units
  (`Money(1250, Currency.egp)` is EGP 12.50), with exact parsing, splitting
  and comparison. See [ADR 0002](docs/adr/0002-money-representation.md).
- **Security on device.** Encrypted local database, keys in platform secure
  storage, biometric unlock, and a written [threat model](docs/threat-model.md).
- **Full Arabic and English.** First-class RTL layout, localized strings, and
  locale-aware money formatting.
- **Tested where it matters.** 145 unit and widget tests against a real
  (in-memory) database: money arithmetic, the outbox and pull passes, conflict
  resolution and its migration, the encrypted-storage boundaries, and the
  screens the flows go through.

## Decisions

The reasoning behind the non-obvious choices lives in
[`docs/adr`](docs/adr/README.md): eight short records covering the offline
architecture, money, the outbox, retries, device unlock, localization, mutable
record conflicts and when sync runs.

## Architecture

```mermaid
flowchart TD
    subgraph Presentation
        UI[Screens & widgets]
        C[Riverpod controllers]
    end
    subgraph Application
        UC[Use cases]
        SE[Sync engine]
    end
    subgraph Domain
        E[Entities & value objects<br/>Money, Transaction, Account]
        RI[Repository interfaces]
        F[Typed failures]
    end
    subgraph Infrastructure
        DB[(Drift / SQLite,<br/>encrypted)]
        SS[Secure storage]
        API[Remote API interface<br/>+ fake implementation]
        OB[Outbox]
    end
    UI --> C --> UC --> RI
    UC --> E
    DB --> RI
    API --> RI
    UC --> OB --> SE --> API
    SE --> DB
    SS --> UC
```

The boundaries follow dependency rule discipline: presentation and
infrastructure depend on domain, domain depends on nothing. Details and
trade-offs are recorded as ADRs in [docs/adr](docs/adr).

## Project structure

```
lib/
  main.dart                  # ProviderScope, MaterialApp, locale wiring
  l10n/                      # ARB sources + generated AppLocalizations
  src/
    core/                    # Money, Currency, Result, Failure, locale
    features/
      auth/                  # PIN + biometric gate, lockout policy
      wallet/                # accounts, ledger, drift database, UI
      sync/                  # outbox queue, sync engine, gateway
test/
  app_flow_test.dart         # end-to-end: PIN -> wallet -> top up -> send -> sync
  src/features/...           # unit and widget tests next to the code they cover
docs/
  adr/                       # architecture decision records
  screenshots/               # images used by this README
  threat-model.md
tool/
  screenshots_test.dart      # renders docs/screenshots (not part of CI)
```

## Getting started

```sh
flutter pub get
flutter test
flutter run
```

CI runs formatting checks, static analysis and the full test suite on every
push; see [.github/workflows/ci.yml](.github/workflows/ci.yml).

## Documentation

- [ADR 0001: offline-first, local-first architecture](docs/adr/0001-offline-first-architecture.md)
- [ADR 0002: money as integer minor units](docs/adr/0002-money-representation.md)
- [ADR 0003: idempotent outbox with client-generated keys](docs/adr/0003-idempotent-outbox.md)
- [ADR 0004: FIFO drain with bounded retries and a poison cutoff](docs/adr/0004-bounded-sync-retries.md)
- [ADR 0005: device unlock with a salted PIN verifier, biometrics and lockout](docs/adr/0005-device-unlock.md)
- [ADR 0006: localization and RTL from the locale](docs/adr/0006-localization-and-rtl.md)
- [Threat model](docs/threat-model.md)
- [Contributing](CONTRIBUTING.md)
- Screenshot harness: `tool/screenshots_test.dart` (see above)

## Testing

```sh
flutter analyze
flutter test
```

Three layers, each with a job:

- **Unit tests** for money arithmetic, the PIN hasher, the outbox and the
  sync engine's retry policy, driven through fake gateways so every failure
  path (rejection, poison, replay after a crash) is reproducible.
- **Widget tests** for the wallet screens: creation, top up, send, validation
  errors, pending and failed sync chips.
- **An app-level flow test** that boots the real `MahfazaApp` and walks PIN
  setup, wallet creation, a top up, a send and a sync pass, so a wiring
  regression fails even when every unit test passes.

Widget tests that touch drift run inside `tester.runAsync` with short real
delays: drift notifies stream listeners through real event-loop timers, which
the fake-async zone would leave pending forever.

## Status

Feature-complete for the scope this repo set out to demonstrate: offline-first
ledger, encrypted storage, PIN and biometric unlock, an outbox with retries,
full Arabic and English with RTL. Active development continues; the default
branch is kept green, and design decisions are recorded as ADRs rather than
left in commit messages.

## License

[MIT](LICENSE)

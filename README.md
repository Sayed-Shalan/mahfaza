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

## What it demonstrates

- **Offline-first sync.** Every write commits locally first and lands in an
  outbox; a sync engine pushes and pulls with idempotency keys and resolves
  conflicts deterministically. The UI never blocks on the network.
- **Correct money handling.** All amounts are integer minor units
  (`Money(1250, Currency.egp)` is EGP 12.50), with exact parsing, splitting
  and comparison. See [ADR 0002](docs/adr/0002-money-representation.md).
- **Security on device.** Encrypted local database, keys in platform secure
  storage, biometric unlock, and a written [threat model](docs/threat-model.md).
- **Full Arabic and English.** First-class RTL layout, localized strings, and
  locale-aware money formatting.
- **Tested where it matters.** Unit tests for money and sync logic, widget
  tests for the core flows, and an integration test for a full transfer.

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
  main.dart
  src/
    core/          # Money, Currency, Result, Failure, shared utilities
    features/      # auth, home, transfer, transactions, settings
    sync/          # outbox, sync engine, conflict resolution
docs/
  adr/             # architecture decision records
  threat-model.md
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
- More ADRs land as the sync engine, error model and security design ship.

## Status

Active development. The roadmap is tracked in commit history and ADRs; the
default branch is kept green.

## License

[MIT](LICENSE)

# ADR 0002: Money as integer minor units

- Status: accepted
- Date: 2026-12-02

## Context

Money is the domain where floating point errors stop being embarrassing and
start being wrong. `0.1 + 0.2` is `0.30000000000000004` in doubles; any
ledger built on them will drift. A wallet also deals in currencies with
different precision: EGP and AED use two decimal places, KWD uses three.

## Decision

All monetary values are `Money`: an integer count of minor units paired with
a `Currency` that knows its ISO 4217 code and decimal precision. Arithmetic
is integer arithmetic. Cross-currency operations are a compile-time
discouragement and a runtime `CurrencyMismatchError`: conversion must be an
explicit, visible step with a stated rate, never an accident.

Parsing rejects any input it cannot represent exactly (more fraction digits
than the currency allows). Splitting distributes remainder minor units one
each to the first shares, so shares always sum back to the original amount.

Formatting for display is a presentation-layer concern: locale-aware
grouping, symbols, and Arabic-Indic digits where the locale wants them, all
derived from the exact integer value.

## Consequences

- Equality, comparison and summation are exact by construction.
- Serialization is unambiguous: an integer plus a currency code, stable
  across SQLite, JSON and sync payloads.
- Division and percentages need care: no silent rounding exists anywhere,
  so call sites must choose and document a rule (as `split` does).
- 64-bit integers overflow only past ~92 quadrillion minor units, an
  accepted limit; the sync engine treats server-supplied amounts outside
  `int64` as a remote error, not a wraparound.

## Alternatives considered

- **`double`.** Rejected: inexact, and formatting hides the damage until
  reconciliation.
- **Decimal package (arbitrary precision decimal).** Correct but heavier;
  every storage and transport layer would carry a custom serialization, and
  minor-unit integers already cover the required currencies exactly.
- **Money2-style package.** A fine dependency, but the core value type of a
  portfolio project about money is worth owning and testing in the open.

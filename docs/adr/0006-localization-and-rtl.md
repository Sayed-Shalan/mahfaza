# ADR 0006: Localization and RTL from the locale, not from per-widget flags

- Status: accepted
- Date: 2026-12-06

## Context

Mahfaza ships Arabic first and English alongside it. Arabic is not a
translation layer over an English layout: it is right-to-left, it uses
different numeral conventions, and a wallet screen that mirrors only half of
itself looks broken to the people it was built for. Copy also has to reach
screen readers, so accessibility labels are part of the localized surface.

## Decision

- **`flutter gen-l10n` with ARB files** (`lib/l10n/app_en.arb`,
  `app_ar.arb`), generated code committed so a checkout builds without a
  generation step in CI. `nullable-getter: false` keeps call sites free of
  null handling.
- **Direction comes from the locale.** The app never sets `Directionality`
  per screen; `MaterialApp.locale` plus the generated delegates make the
  whole tree flip, including the PIN pad grid, ledger tiles and form fields.
  A test asserts the resolved `TextDirection` for both locales.
- **Runtime switch, remembered.** `LocaleController` holds a nullable locale
  override (`null` = follow the system) and persists it in shared preferences
  under `mahfaza_locale`. Preferences are loaded in `main()` before the first
  frame, so a launch never paints in the wrong language first; the override
  is read synchronously from an overridden provider. It deliberately does not
  live in the encrypted database: the language must be known before the
  database key is unlocked. A popup value of `null` means "dismissed", so the
  system option goes through a sentinel enum.
- **Typed errors, localized at the widget.** The auth controller returns
  `AuthUserError.wrongPin` / `pinsDoNotMatch` instead of English strings;
  the PIN screen maps them to `l10n` values. Repository failures remain
  diagnostic text and are never shown as user copy.
- **Locale-aware formatting.** `formatMoney` and `DateFormat` take the active
  locale's language tag, so grouping and dates follow the UI language while
  amounts stay exact integers (ADR 0002).
- **Data stays language-neutral.** Service names in sibling apps are stored
  per language; here, ledger rows store the counterparty exactly as typed.

## Consequences

- Adding a language is an ARB file plus a delegate, not a sweep of screens.
- Preferences load before the database, so the first frame is already in the
  right language and direction.
- Every widget test mounts a `MaterialApp` with the real delegates (shared
  `localizedTestApp` helper); a bare `MaterialApp` fails loudly instead of
  rendering English silently.
- Tests must keep Arabic and English copy in sync with the ARB files; that is
  intentional pressure to keep copy reviewable.
- Screen-reader labels are translated too, so an Arabic user hears Arabic
  progress announcements for PIN entry.

## Alternatives considered

- **Hand-rolled string maps.** No code generation, but no placeholder typing,
  no plural handling and no `Localizations` integration for Material widgets.
- **`intl` messages without gen-l10n.** Same output, more glue, and no
  supported-locale plumbing for the framework.
- **Forcing RTL with a `Directionality` wrapper at the root.** Works visually
  for one locale and silently breaks whenever the locale changes at runtime.

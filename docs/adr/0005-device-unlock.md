# ADR 0005: Device unlock with a salted PIN verifier, biometrics, and lockout

- Status: accepted
- Date: 2026-12-06

## Context

The wallet holds a ledger the user would not want read by whoever picks up an
unlocked phone. It needs a gate that works offline, needs no account, and
recovers gracefully when the user forgets the PIN or the fingerprint sensor
fails.

Two different secrets are involved and they must not be confused: the PIN is
a *gate* the user knows, and the database key is a *secret* the device holds
(SQLCipher key in the Keychain/Keystore). Turning the PIN into the database
key would mean a forgotten PIN destroys the data and a weak PIN weakens the
encryption.

## Decision

- **The PIN is never stored.** `PinHasher` persists `<saltHex>$<hashHex>`
  where the hash is SHA-256 over a 16-byte random per-install salt plus the
  PIN. Comparison is constant time. A corrupted verifier verifies as false
  instead of throwing, so storage damage looks like a wrong PIN rather than a
  crash on the lock screen.
- **Lockout.** `SecureAuthRepository` counts consecutive failures in secure
  storage and refuses further PIN attempts at five, returning a
  `SecurityFailure`. A successful PIN or a successful biometric clears the
  counter; biometric unlock is the documented recovery path.
- **Biometrics are a second gate, not a replacement.** `BiometricGateway`
  wraps `local_auth`; the PIN remains the fallback whenever the sensor is
  unavailable or fails.
- **The database key is independent.** `DatabaseKeyManager` generates 32
  random bytes on first launch and stores them in secure storage; the PIN
  never derives it.
- **Errors are typed at the boundary.** The controller converts failures into
  `AuthUserError` values that the PIN screen localizes, rather than shipping
  English strings from the data layer.

## Consequences

- A forgotten PIN plus unavailable biometrics means reinstalling; acceptable
  for a local cache of server-held data, and documented in the threat model.
- SHA-256 with a per-install salt is proportionate because the verifier never
  leaves the device and the attacker model is someone holding the phone, not
  an offline dump of a shared password database. A memory-hard KDF would be
  overkill for a six-digit gate and would add a heavy dependency.
- Five attempts with no delay is the weak spot: an attacker with the device
  and the ability to reset the counter wins. The counter lives in the same
  secure storage as the verifier, so resetting it requires the same
  privilege as reading the verifier.

## Alternatives considered

- **PIN-derived database key (PBKDF2/Argon2).** Stronger against offline
  brute force, but makes a forgotten PIN unrecoverable and slows every
  unlock.
- **No PIN, biometrics only.** Fails on devices without a sensor and on cold
  boots before enrolment.
- **Store the PIN hash unsalted.** Precomputed tables recover six digits
  instantly.

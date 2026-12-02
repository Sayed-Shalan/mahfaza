# Mahfaza threat model

Scope note: Mahfaza is a demo with a fake backend, but it is engineered as if
it held real balances, so the threat model is written for the real case.

## Assets

- Ledger history and balances (integrity and confidentiality)
- Authentication secret (PIN) and session tokens (confidentiality)
- The encryption key for the local database (confidentiality)

## Adversaries

- Thief with the unlocked device for a short window
- Thief with the locked device and physical access (rooting, backup extraction)
- Network observer or manipulator (hostile Wi-Fi)
- Malware on the same device (out of scope for full mitigation; noted)

## Controls

- Database encrypted at rest (SQLCipher); key lives in platform secure
  storage (Keychain / Android Keystore), never on disk in plain text.
- Biometric or device-credential unlock gates the app; the PIN is never
  stored, only a verifier.
- All transport over TLS with certificate validation; no cleartext traffic.
- Sync idempotency keys prevent replayed or duplicated transfers.
- Sensitive fields are excluded from logs and analytics by policy.

## Explicit non-goals

- Protection against a fully compromised (rooted, instrumented) OS.
- Server-side controls; the backend here is a fake.

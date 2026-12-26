# Architecture decision records

Each record states the problem, the decision, what it costs, and what was
rejected. They are short on purpose: the point is to be able to answer "why is
it like this?" months later without reading the code.

| # | Decision |
| --- | --- |
| [0001](0001-offline-first-architecture.md) | Offline-first architecture |
| [0002](0002-money-representation.md) | Money as integer minor units |
| [0003](0003-idempotent-outbox.md) | Idempotent outbox |
| [0004](0004-bounded-sync-retries.md) | FIFO drain, bounded retries, poison cutoff |
| [0005](0005-device-unlock.md) | Device unlock and the PIN |
| [0006](0006-localization-and-rtl.md) | Localization and RTL |
| [0007](0007-mutable-record-conflicts.md) | Conflicts on mutable records |
| [0008](0008-when-sync-runs.md) | When sync runs |
| [0009](0009-when-a-pulled-entry-disagrees.md) | When a pulled entry disagrees with a pending write |
| [0010](0010-what-the-balance-counts.md) | What the balance counts |

## Adding one

Number it next, date it, and keep the four sections: context, decision,
consequences, alternatives. If a later change reverses a decision, add a new
record that supersedes the old one rather than rewriting history.

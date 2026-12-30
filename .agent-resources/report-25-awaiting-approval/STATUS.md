# Status

## Current slice

Slice 1 in review. Branch `report-25-awaiting-approval`; not merged.

## Components

| Component | State |
| --- | --- |
| Page `UIPages/AwaitingApprovalPage.cs` | done |
| Permission `StatsPermissions.AWAITING_APPROVAL` | done |
| Server `Reports/AwaitingApproval/` | done |
| Client `Client/src/awaiting-approval/` | done |
| Unit tests `AwaitingApproval*Tests.cs` | deferred (slice 2) |
| Integration tests | none |
| `docs/Usage-Guide.md` "Awaiting approval" | deferred (slice 2) |
| Seed `@migrations/simple-stats-seed-NN-awaiting-approval.sql` | deferred (slice 2) |
| README screenshots | deferred (slice 2) |

## Open checks

- Not run against a database with workflow data: no licensed local instance in this environment.
  Numbers, SQL and the empty states are unverified at runtime.
- Manual "Done when" checks not performed.

## Pending decisions

- Whether the report belongs in Simple Stats given it is per-user rather than a statistic, or
  whether the axis belongs on Content inventory's workflow tile instead. See `PLAN.md`
  "Open question for review".

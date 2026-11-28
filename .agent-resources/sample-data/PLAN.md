# Sample data – plan

## Problem

Report seeds were one-off SQL scripts in `.agent-resources/report-*/`, run by hand against one developer database. A new database (setup-local, CI e2e, a demo) had almost no data: 3 anonymous contacts, no orders, members, or consent agreements. Screenshots showed empty charts, e2e could not check rendered data, demos looked empty.

## Decisions

- Deliver seeds as Xperience CI migrations (`CIRepository/@migrations`, `After.txt`, `CI_Migration` table): every restore with `--enable-migrations` runs missing ones once, with no custom tracking.
- Run-once means dates age on old databases, so `scripts/Update-SampleData.ps1` re-runs them and records any missing in `CI_Migration`.
- New deterministic base seed of contacts and activities instead of DancingGoat's Sample data generator (random, only from an admin button, and it would run after the migrations).
- Seeds never create objects that CI tracks (`cms.consent`, `cms.memberrole`, `om.contactgroup`, ...): a CI restore (Full mode) deletes tracked objects missing from the repository. Those objects go into the CI repository through the site; seeds look them up by code name and skip when missing.
- Seeds never fail hard (`PRINT` + `RETURN` instead of `RAISERROR`): a failing migration stops the restore.
- Deterministic values (MD5 of fixed strings); `NEWID()` only for GUID columns.

## Slice log

- 2026-11-28: seeds moved to `@migrations`, base seed added, event log seed made deterministic with synthetic error templates for new databases, contact stats seed finds seed contact 1 by GUID, member roles and recipient list seeds no longer create CI objects, `Initialize-Database.ps1 --enable-migrations`, `Update-SampleData.ps1`, screenshots global setup, docs.
- 2026-11-28: seeded fields that CI writes (FirstPublishedWhen, created/modified-by users) use fixed values, and CI store output on a seeded database is committed as it is, not discarded.

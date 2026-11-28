# Sample data – status

Seeds for report data, delivered as CI migrations. Rules and seed list: `examples/DancingGoat/App_Data/CIRepository/@migrations/README.md`.

## Components

| Component | State |
| --- | --- |
| 16 seeds in `@migrations`, listed in `After.txt` | done; ran on a fresh DB through `--kxp-ci-restore --enable-migrations` and again through `Update-SampleData.ps1` (2026-11-28) |
| `01-contacts-activities` base seed (300 contacts, ~4k activities) | done; replaces DancingGoat's random Sample data generator as the base |
| `scripts/Initialize-Database.ps1` restores with `--enable-migrations` (`-NoSampleData` skips) | done |
| `scripts/Update-SampleData.ps1` (re-run, `-Name`, `-List`) | done |
| `npm run screenshots` global setup refreshes the data | done; not yet run with a full capture |
| CI objects for seeds 07-09: consents `DancingGoatTracking`, `DancingGoatCoffeeSampleListForm` (management MCP, wording from DancingGoat's GDPR generator), member roles `Premium`, `Partners`, `NewsletterOnly`, `BetaTesters` and recipient list `DancingGoat.ProductNews` (admin UI; the MCP has no tools for them) | done; in the CI repository. Consents created through the MCP were not written by CI on save; a full `--kxp-ci-store` wrote them |
| Seeded fields CI writes are fixed values: seed 03 `FirstPublishedWhen` uses fixed 2025 dates, seed 13 users were already fixed. Store output (those values plus a LicenseReporter schedule time the product changed) committed as it is | done; re-running every seed then storing again shows no change |
| Old copies in `.agent-resources/report-*/seed-*.sql` | removed; STATUS files point to the migrations |

## Open

- Seeds that stay empty on a new DB: 10 email statistics (needs sent "(seed)" emails), 11 content locks (needs manual locks).
- e2e: tests check only that reports load; add checks that seeded data shows (non-empty charts and tables, known names), not exact numbers.
- Optional: Aspire dashboard command to run `Update-SampleData.ps1`.

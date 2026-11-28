# Simple Stats sample data

SQL seeds that fill the DancingGoat database with data for the Simple Stats reports: contacts, activities, form submissions, orders, members, consent agreements, recipient list subscriptions, event log entries, and content dates. Screenshots, e2e tests, and local demos use them. Local DancingGoat database only; never run them on a real project.

They are [Continuous Integration migrations](https://docs.kentico.com/documentation/developers-and-admins/ci-cd/ci-cd-database-migration-scripts): `../After.txt` lists them in run order, and `--kxp-ci-restore --enable-migrations` runs each one once per database after the restore, recorded in the `CI_Migration` table.

## When they run

- New database: `scripts/Initialize-Database.ps1` restores with `--enable-migrations` (`-NoSampleData` skips them). This covers the setup-local skill, the Aspire `database-init` resource, and the CI `e2e` job.
- Existing database: any restore with `--enable-migrations` runs the ones it has not run yet.
- Fresh dates: dates are relative to the day a seed runs, so on an older database the last 30 days empty out. `scripts/Update-SampleData.ps1` runs them all again (ignoring `CI_Migration`); `-Name` picks some. `npm run screenshots` runs it first.

## Rules for seeds

- Re-runnable: each seed deletes its own marked rows (marker in its header) and inserts them again, or updates rows in place.
- Deterministic: values come from MD5 hashes of fixed strings, not `NEWID()` or `RAND()`, so every database gets the same mix. Only dates move with today.
- No hard failure: when something a seed needs is missing, it prints a message and returns. A failing migration stops the restore.
- No objects that CI tracks. A restore deletes tracked objects that are not in the repository, so consents, member roles, recipient lists, emails, and other objects are created through the running site (or the management MCP) and committed to this repository. Seeds only add records (activities, orders, agreements, statistics) and change dates. Exception: 03, 11, 12 and 13 change dates, locks and users of content items.
- A field CI writes to the repository (such as `ContentItemCommonDataFirstPublishedWhen` or the created/modified-by users) gets a fixed value, never one relative to today. The repository holds the same value, so a CI store on a seeded database shows no change, and its output is committed as it is.
- A field CI doesn't write (such as `ContentItemLanguageMetadataModifiedWhen` or `LockedWhen`) can be relative to today.
- `simple-stats-seed-01-contacts-activities` is the base: 300 contacts with deterministic GUIDs (MD5 of `SEED-CONTACT|n`) and their website activity. Other seeds build on these contacts; find a specific one by GUID, never by ID.
- Changing a seed: a database that already ran it does not run it again on restore. Edit it in place for `Update-SampleData.ps1`, or add it under a new name (and remove the old name from `After.txt`) when every database should get the change on its next restore.

## Seeds

| Seed | Reports | Needs |
| --- | --- | --- |
| 01-contacts-activities | Activity counts, Top pages, New contacts, Overview | – |
| 02-form-submissions | Form submissions | 01 |
| 03-content-age | Content inventory, Page freshness | – |
| 04-event-log | Event log | – |
| 05-commerce-orders | Orders and revenue, Customers | DancingGoat products |
| 06-members | Members | 01 |
| 07-member-roles | Members ("Members by role") | 06; member roles Premium, Partners, NewsletterOnly, BetaTesters |
| 08-consent-agreements | Consents | 01; DancingGoat consents |
| 09-recipient-lists | Recipient lists | 01; recipient lists DancingGoat.RecipientList, DancingGoat.ProductNews |
| 10-email-statistics | Email summary | regular emails named "... (seed)" that were sent (manual; otherwise does nothing) |
| 11-content-locks | Content locks | items locked by hand (otherwise does nothing) |
| 12-translation-status | Translation status | – |
| 13-editor-contributions | Editor contributions | more than one administration user |
| 14-campaign-sources | Campaign sources | 01 |
| 15-utm-landings | Web page "Stats (Labs)" tab | 01 |
| 16-contact-stats | Contact "Stats (Labs)" tab | 01 (seed contact 1, Alexander Thompson) |

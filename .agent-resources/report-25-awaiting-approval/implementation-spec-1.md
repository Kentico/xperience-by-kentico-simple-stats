# Slice 1 – Awaiting approval

Goal, research, definitions and decisions: `PLAN.md`.

## Scope

### Server

1. **Page** `AwaitingApprovalPage`, slug `awaiting-approval`, name "Awaiting approval", parent
   `StatsContentSection`, order 515 (between Publishing calendar 510 and Content locks 520),
   `Icons.ClipboardChecklist`, template
   `@kentico/xperience-labs-simple-stats-admin/AwaitingApproval`, derived from `StatsReportPage<>`.
   - Permission `StatsPermissions.AWAITING_APPROVAL` = `SimpleStats.AwaitingApproval`,
     "Awaiting approval".
2. **Filter**: snapshot request, kind + channel as Content inventory (reuse), plus a `Scope` of
   `mine` (default) or `all`. `all` is shown only with the permission; it does not widen what a
   user may see elsewhere, it only drops the step filter.
3. **Steps**: custom steps only (`ContentWorkflowStepType.Custom`), ordered by
   `ContentWorkflowStepOrder`. For `mine`, kept when
   `IWorkflowStepRoleArbiter.CanWorkWithContentItemInStep` grants the signed-in user the step.
   No open step means an empty result, not an unfiltered one.
4. **Queries** (one round trip, parameterized, step IDs passed as a table-valued/`IN` list):
   - Per step: step ID, step display name, workflow ID, workflow display name, variant count,
     oldest `ModifiedWhen`.
   - Waiting variants, longest-waiting first, `TOP (@Limit)`: name, content type, language,
     channel, step, workflow, `ModifiedWhen`, link columns. Window count of overdue variants
     before `TOP` (as `OverdueCount` in `ContentInventorySql`).
5. **Result**: `AwaitingApprovalResult { Scope, Kind, ChannelId, WaitingCount, StepCount,
   WorkflowCount, OverdueCount, OverdueDays, OldestWaitingSince, OldestWaitingDays, ByStep
   (ranked, step label "Workflow – Step"), Items (aged rows), UpdatedAt }`.
6. **Service**: interface + `StatsCache`, key includes the user ID and the scope (PLAN decision 2).

### Client

- Template `awaiting-approval/AwaitingApprovalTemplate.tsx`, exported in `entry.tsx` with the
  export-permission wrapper.
- Filter bar: `SnapshotFilterBar` with kind + channel, scope toggle, refresh, updated at.
- Empty state when nothing waits: "Nothing is waiting for your approval." — distinct from the
  no-open-steps state: "You are not assigned to any workflow step."
- KPI row: waiting items, steps, workflows, overdue (highlighted when > 0), oldest wait (age).
- Tile "Waiting items": `AgedItemTable`, bars over the overdue threshold highlighted, item link,
  step as `Detail`. CSV.
- Tile "By step": `RankedBarChart` / `RankedTable`, label "Workflow – Step". CSV.
- Export names: `awaiting-approval-items`, `awaiting-approval-steps`.

## Local data

**Manual step (user)**: in DancingGoat, create a workflow with at least one custom step, assign
it to a role, and move ~6 variants (pages, reusable items) into it as two different users. For
the overdue highlight, back-date `ModifiedWhen` on 2 rows in the **local dev DB only**.
A re-runnable seed belongs in
`examples/DancingGoat/App_Data/CIRepository/@migrations` per that folder's `README.md` — **not
written in this slice** (see "Deferred").

## Deferred to a later slice

Named here so review knows they are absent on purpose, not forgotten:

- Unit tests (`AwaitingApproval*Tests.cs`) and integration tests.
- DancingGoat seed SQL and the sample workflow.
- `docs/Usage-Guide.md`: report section, permission row, navigation table, export names.
- README screenshots (`npm run screenshots`).
- Overview tile.

## Done when

- `dotnet build` and `dotnet format --no-restore` clean; client `npm run format`, `lint`,
  `typecheck` clean.
- The report matches the workflow step shown on the items themselves; after moving an item on,
  Refresh drops the row.
- Nothing DancingGoat-specific in `src/`.

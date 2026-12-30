# Plan: Report 25 – Awaiting approval

## Goal

Audience: approvers (editors, content leads) and administrators. Answers "what is waiting for
**me** to approve, and how long has it been waiting?", so work does not sit unnoticed in a
workflow step. Current-state report in the **Content** section. Read
`.agent-resources/simple-stats/PLAN.md`, `.agent-resources/report-05-content-inventory/`
(snapshot infra, kind/channel filter, item links, `AgedItemTable`),
`.agent-resources/report-14-content-locks/` (closest shape: current state, aged items, per-user
grouping) and `.agent-resources/nav-sections/` first. Build on existing code; do not duplicate.

Origin: contributed from a partner demo site, where it was a "My Dashboard" panel that editors
used as their landing page. The panel is what makes this worth adding; the instance-wide view
already exists (see below).

## Research

### Overlap with Content inventory (checked 2026-12-12)

`ContentInventoryResult.Workflow` (`ContentWorkflowSummary`) already reports, instance-wide:
variants in a workflow step, the overdue count, and the longest-unchanged items with their step
and workflow names. **An instance-wide approvals report would duplicate it.**

What no report covers is the per-user axis: *which* of those items the signed-in user may
actually act on. That is this report's reason to exist, and the only axis it adds.

### Data (checked 2026-12-12)

- Step of a variant: `CMS_ContentItemLanguageMetadata.ContentItemLanguageMetadataContentWorkflowStepID`.
  One step per language variant, so workflow state is per variant, not per item.
- Steps and workflows: `CMS_ContentWorkflowStep`, `CMS_ContentWorkflow`
  (joined as in `ContentInventorySql.WorkflowQuery`).
- Step kind: `ContentWorkflowStepType.Custom`. Draft and published steps are excluded — an item
  in Draft is still being written and one in the final step is done, so neither waits on anybody.
- Steps open to a user: `IWorkflowStepRoleArbiter.CanWorkWithContentItemInStep(userId, stepId, ct)`
  (`CMS.ContentWorkflowEngine.Internal`). It covers both the roles assigned to a step and roles
  given full control of the workflow, so the role logic is not reimplemented here.
- Entry time into a step is not stored (version history records only publish and unpublish), so
  the variant's `ModifiedWhen` is the waiting-age proxy — the same proxy and caveat as
  `ContentWorkflowSummary`.
- Item, content type, kind/channel filter, link and channel columns, user names: `StatsContentSql`.

## Design rules

### Definitions

- **Awaiting approval** – a language variant whose workflow step is a `Custom` step.
- **Mine** – a step the signed-in user's roles may act on, per the arbiter.
- **Waiting age** – read time − `ModifiedWhen` (proxy; see Research).
- **Overdue** – waiting longer than 7 days (server constant). Highlighted.

## Decisions

1. **Scoped to the signed-in user by default**, with an "All steps" option for administrators
   auditing the backlog. Instance-wide-only would duplicate Content inventory.
2. **The cache key includes the user ID.** Results differ per user, so a shared key would leak
   one user's queue to another. Accepted cost: one cache entry per user per filter.
3. **The arbiter is called per custom step, not per item.** Step count is small and bounded;
   per-item evaluation would be unbounded.
4. **`CMS.ContentWorkflowEngine.Internal` is an internal API.** Consistent with existing practice
   (`CMS.ContentEngine.Internal`, `CMS.Websites.Internal`, `CMS.Membership.Internal` are already
   used), but it can change without notice. Flagged for review.

## Open question for review

Whether this belongs in Simple Stats at all, given it is per-user rather than a statistic, or
whether the per-user axis would be better as a filter on Content inventory's workflow tile.
Raised for Sean in the pull request.

## Slices

1. Awaiting approval, server + client (`implementation-spec-1.md`)

## Slice log

- 2026-12-12 – Slice 1 drafted: planning docs, server, client. Tests, seed data, usage guide and
  screenshots deliberately deferred; see `STATUS.md`.

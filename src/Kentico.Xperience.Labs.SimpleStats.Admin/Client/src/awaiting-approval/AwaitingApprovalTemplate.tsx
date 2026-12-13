import {
  Callout,
  CalloutPlacementType,
  CalloutType,
  InfoCard,
} from "@kentico/xperience-admin-components";
import { useCallback, useMemo, useState } from "react";

import { toAdminHref } from "../shared/adminLinks";
import type { AgedItemCaptions } from "../shared/AgedItemTable";
import { AgedItemTable, toDaysRankedItems } from "../shared/AgedItemTable";
import {
  channelsForContentKind,
  contentKindOptions,
  fitContentChannel,
} from "../shared/contentKinds";
import { toAgedCsv, toRankedCsv } from "../shared/csv";
import { OptionToggle } from "../shared/filterControls";
import { numberFormat } from "../shared/format";
import { RankedBarChart } from "../shared/RankedBarChart";
import { RankedTable } from "../shared/RankedTable";
import { SnapshotFilterBar } from "../shared/SnapshotFilterBar";
import { StatsTile } from "../shared/StatsTile";
import type {
  StatsAgedItem,
  StatsChannelOption,
  StatsRankedCaptions,
  StatsRankedItem,
  StatsRankedResult,
  StatsSnapshotFilter,
} from "../shared/types";
import { useCsvExport } from "../shared/useCsvExport";
import { useStatsCommand } from "../shared/useStatsCommand";
import "../shared/stats.css";

/** Scope values of the report, mirroring `AwaitingApprovalScopes`. */
const mineScope = "mine";
const allScope = "all";

/** Mirrors `AwaitingApprovalResult`. */
interface AwaitingApprovalResult {
  /** Applied scope (`mine` or `all`). */
  readonly scope: string;
  /** Applied content type type filter (`Website`, `Reusable`, `Email`, `Headless`), `null` for all. */
  readonly kind: string | null;
  readonly channelId: number | null;
  /** Whether any custom step is in scope. `false` with `mine` means the user is assigned to none. */
  readonly hasOpenSteps: boolean;
  /** Waiting language variants. */
  readonly waitingCount: number;
  /** Steps holding at least one variant. */
  readonly stepCount: number;
  /** Workflows holding at least one variant. */
  readonly workflowCount: number;
  /** Variants waiting for more than `overdueDays` days. */
  readonly overdueCount: number;
  readonly overdueDays: number;
  /** Last change of the longest-waiting variant (`yyyy-MM-dd`, server date), `null` when nothing waits. */
  readonly oldestWaitingSince: string | null;
  /** Whole days the longest-waiting variant has waited, `null` when nothing waits. */
  readonly oldestWaitingDays: number | null;
  /** Variants per step, most first. `secondaryLabel` is the workflow, `secondaryValue` the oldest wait in days. */
  readonly byStep: StatsRankedResult;
  /** Longest waiting first. `detail` is the step, `since` the last change, `channel` set by the server. */
  readonly items: readonly StatsAgedItem[];
  /** ISO timestamp of when the data was read from the database. */
  readonly updatedAt: string;
}

/** Mirrors `AwaitingApprovalClientProperties`. */
interface AwaitingApprovalTemplateProps {
  readonly report: AwaitingApprovalResult;
  /** Website, email and headless channels. */
  readonly channels: readonly StatsChannelOption[];
  /** Path of this page relative to the admin root, used to build admin links. */
  readonly pagePath: string | null;
}

const itemCaptions: AgedItemCaptions = {
  label: "Item",
  category: "Content type",
  language: "Language",
  channel: "Channel",
  detail: "Step",
  since: "Last change",
  days: "Days waiting",
};

const itemDaysCaptions: StatsRankedCaptions = {
  label: "Item",
  secondaryLabel: "Step",
  value: "Days waiting",
};

const stepCaptions: StatsRankedCaptions = {
  label: "Step",
  secondaryLabel: "Workflow",
  value: "Waiting items",
  secondaryValue: "Oldest wait (days)",
};

const scopeItems = [
  { id: mineScope, label: "Waiting for me" },
  { id: allScope, label: "All steps" },
];

const variantHint =
  "Items count per language variant: an item translated into two languages that both wait counts twice.";

const ageHint =
  "The time an item entered its step is not stored, so the age counts from the last change of the item. Editing an item that is waiting resets it.";

const stepsHint =
  "Only custom workflow steps are counted. An item in the initial step is still being written and one in the final step is published, so neither is waiting for an approver.";

function toFilter(report: AwaitingApprovalResult): StatsSnapshotFilter {
  return {
    kind: report.kind,
    channelId: report.channelId,
    scope: report.scope,
  };
}

function daysText(days: number): string {
  return days === 1 ? "1 day" : `${numberFormat.format(days)} days`;
}

export const AwaitingApprovalTemplate = (
  props: AwaitingApprovalTemplateProps,
) => {
  const saveCsv = useCsvExport();
  const {
    data: report,
    isLoading,
    hasError,
    load,
  } = useStatsCommand<AwaitingApprovalResult, StatsSnapshotFilter>(
    props.report,
  );
  const [filter, setFilter] = useState<StatsSnapshotFilter>(() =>
    toFilter(props.report),
  );

  const channels = useMemo(
    () => channelsForContentKind(props.channels, filter.kind),
    [props.channels, filter.kind],
  );

  const handleFilterChange = (next: StatsSnapshotFilter) => {
    const normalized = fitContentChannel(props.channels, next);
    setFilter(normalized);
    void load(normalized);
  };

  const handleRefresh = () => {
    void load(filter, { refresh: true });
  };

  const { pagePath } = props;
  const getAdminHref = useCallback(
    (item: StatsRankedItem) => toAdminHref(item.adminPath, pagePath),
    [pagePath],
  );
  const getAgedHref = useCallback(
    (item: StatsAgedItem) => toAdminHref(item.adminPath, pagePath),
    [pagePath],
  );

  const itemDays = useMemo(
    () => toDaysRankedItems(report.items, (item) => item.detail),
    [report.items],
  );

  const isMine = report.scope !== allScope;
  const overdueText = `more than ${daysText(report.overdueDays)}`;
  const listedText =
    report.waitingCount > report.items.length
      ? ` The ${numberFormat.format(report.items.length)} longest waiting of ${numberFormat.format(report.waitingCount)} are listed.`
      : "";

  const fileSuffix = `${report.scope}_${(report.kind ?? "all").toLowerCase()}${report.channelId ? `_channel-${report.channelId}` : ""}`;

  const exportItemsCsv = () => {
    saveCsv(
      "awaiting-approval-items",
      `awaiting-approval-items_${fileSuffix}.csv`,
      toAgedCsv(report.items, itemCaptions, getAgedHref),
    );
  };

  const exportStepsCsv = () => {
    saveCsv(
      "awaiting-approval-steps",
      `awaiting-approval-steps_${fileSuffix}.csv`,
      toRankedCsv(report.byStep.items, stepCaptions, getAdminHref),
    );
  };

  const isEmpty = report.waitingCount === 0;
  const emptyMessage =
    isMine && !report.hasOpenSteps
      ? "You are not assigned to a workflow step, so nothing can be waiting for you. Switch to All steps to see the whole backlog."
      : isMine
        ? "Nothing that matches the filters is waiting for your approval."
        : "Nothing that matches the filters is waiting in a workflow step.";

  return (
    <div className="SimpleStats-root">
      <SnapshotFilterBar
        filter={filter}
        onChange={handleFilterChange}
        kinds={contentKindOptions}
        channels={channels}
        actions={
          <OptionToggle
            label="Scope"
            items={scopeItems}
            value={filter.scope ?? mineScope}
            onChange={(id) => {
              handleFilterChange({ ...filter, scope: id ?? mineScope });
            }}
          />
        }
        onRefresh={handleRefresh}
        isLoading={isLoading}
        updatedAt={report.updatedAt}
      />

      {isMine && !report.hasOpenSteps && (
        <Callout
          type={CalloutType.QuickTip}
          placement={CalloutPlacementType.OnDesk}
          headline="No steps assigned to you"
        >
          <p>
            Your roles are not allowed to work with any custom workflow step.
            Switch the scope to <strong>All steps</strong> to see what is
            waiting across the project.
          </p>
        </Callout>
      )}

      <div className="SimpleStats-kpis">
        <InfoCard
          caption={isMine ? "Waiting for me" : "Waiting items"}
          tooltip={`Language variants in a custom workflow step that match the filters. ${variantHint}`}
          text={numberFormat.format(report.waitingCount)}
          details={isMine ? "In steps you can act on" : "In custom steps"}
        />
        <InfoCard
          caption="Steps"
          tooltip="Custom workflow steps holding at least one waiting item."
          text={numberFormat.format(report.stepCount)}
          details={`${numberFormat.format(report.workflowCount)} ${report.workflowCount === 1 ? "workflow" : "workflows"}`}
        />
        <InfoCard
          caption="Waiting too long"
          tooltip={`Items unchanged in their step for ${overdueText}. ${ageHint}`}
          text={numberFormat.format(report.overdueCount)}
          details={
            report.overdueCount > 0
              ? `Waiting ${overdueText} - needs attention`
              : `None waiting ${overdueText}`
          }
        />
        <InfoCard
          caption="Longest wait"
          tooltip={`Time since the longest-waiting item last changed, in whole days. ${ageHint}`}
          text={
            report.oldestWaitingDays === null
              ? "-"
              : daysText(report.oldestWaitingDays)
          }
          details={
            report.oldestWaitingSince
              ? `Since ${report.oldestWaitingSince}`
              : "Nothing waiting"
          }
        />
      </div>

      {report.overdueCount > 0 && (
        <Callout
          type={CalloutType.FriendlyWarning}
          placement={CalloutPlacementType.OnDesk}
          headline="Waiting too long"
        >
          <p>
            {`${numberFormat.format(report.overdueCount)} ${report.overdueCount === 1 ? "item has" : "items have"} been waiting for ${overdueText}. Approve or reject them, or move them back to the author.`}
          </p>
        </Callout>
      )}

      <StatsTile
        headline="Waiting items"
        description={`Items in a custom workflow step, longest waiting first. Bars over ${daysText(report.overdueDays)} are highlighted. Click an item to open it.${listedText}`}
        isLoading={isLoading}
        hasError={hasError}
        isEmpty={isEmpty}
        emptyMessage={emptyMessage}
        onExportCsv={exportItemsCsv}
        defaultView="table"
        renderChart={() => (
          <RankedBarChart
            items={itemDays}
            captions={itemDaysCaptions}
            ariaLabel="Days waiting per item"
            getHref={getAdminHref}
            showShare={false}
            highlightFrom={report.overdueDays + 1}
          />
        )}
        renderTable={() => (
          <AgedItemTable
            items={report.items}
            captions={itemCaptions}
            getAdminHref={getAgedHref}
          />
        )}
      />

      <StatsTile
        headline="By step"
        description="Custom workflow steps holding waiting items, most first, with the age of their longest wait."
        isLoading={isLoading}
        hasError={hasError}
        isEmpty={isEmpty}
        emptyMessage={emptyMessage}
        onExportCsv={exportStepsCsv}
        renderChart={() => (
          <RankedBarChart
            items={report.byStep.items}
            captions={stepCaptions}
            ariaLabel="Waiting items per step"
            getHref={getAdminHref}
          />
        )}
        renderTable={() => (
          <RankedTable
            items={report.byStep.items}
            captions={stepCaptions}
            getAdminHref={getAdminHref}
          />
        )}
      />

      <Callout
        type={CalloutType.QuickTip}
        placement={CalloutPlacementType.OnDesk}
        headline="How this is counted"
      >
        <p>
          {stepsHint} {ageHint} {variantHint}
        </p>
      </Callout>
    </div>
  );
};

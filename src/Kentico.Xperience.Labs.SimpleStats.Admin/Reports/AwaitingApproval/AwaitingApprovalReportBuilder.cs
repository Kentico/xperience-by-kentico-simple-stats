using System.Globalization;

using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Turns waiting language variants into the awaiting approval report.
/// </summary>
internal static class AwaitingApprovalReportBuilder
{
    /// <summary>
    /// Variants unchanged in their step for more than this many days are waiting too long (highlighted, so an approver can follow up).
    /// </summary>
    public const int OverdueDays = 7;

    /// <summary>
    /// Rows of the waiting variants list.
    /// </summary>
    public const int ListLimit = 50;

    /// <summary>
    /// Rows of the per-step list.
    /// </summary>
    public const int StepLimit = 50;

    /// <summary>Label of a step that no longer has a display name.</summary>
    public const string UnknownStepLabel = "Unknown step";

    /// <summary>Label of a workflow that no longer has a display name.</summary>
    public const string UnknownWorkflowLabel = "Unknown workflow";

    /// <summary>Variants last changed before this time are waiting too long.</summary>
    public static DateTime GetOverdueBefore(DateTime now) => now.AddDays(-OverdueDays);

    /// <summary>
    /// Builds the report.
    /// </summary>
    /// <param name="query">Normalized filter.</param>
    /// <param name="scope">Applied scope (see <see cref="AwaitingApprovalScopes"/>).</param>
    /// <param name="hasOpenSteps">Whether any custom step was in scope.</param>
    /// <param name="data">Data for the filter, read at <see cref="AwaitingApprovalData.Now"/>.</param>
    /// <param name="getContentItemPath">Returns the admin path of an item where it is edited, or <c>null</c>. Items without link data get no link.</param>
    public static AwaitingApprovalResult Build(
        StatsSnapshotQuery query,
        string scope,
        bool hasOpenSteps,
        AwaitingApprovalData data,
        Func<ContentItemLink, string?>? getContentItemPath = null)
    {
        string? itemPath(ContentItemLink? link) => link is null || getContentItemPath is null ? null : getContentItemPath(link);

        var steps = data.Steps.Where(static step => step.VariantCount > 0).ToList();

        int waitingCount = Math.Max(steps.Sum(static step => step.VariantCount), data.Items.Count);
        var oldest = steps
            .Select(static step => (DateTime?)step.OldestModifiedWhen)
            .Concat(data.Items.Select(static item => (DateTime?)item.ModifiedWhen))
            .Min();

        var byStep = StatsRankedBuilder.BuildSnapshot(
            query.ChannelId,
            steps.Select(step => ToEntry(step, data.Now)),
            waitingCount,
            steps.Count,
            StepLimit);

        var items = data.Items
            .Take(ListLimit)
            .Select(row => new StatsAgedItem(
                row.Id.ToString(CultureInfo.InvariantCulture),
                row.DisplayName,
                string.IsNullOrWhiteSpace(row.ContentType) ? null : row.ContentType,
                row.Language,
                GetStepLabel(row.StepDisplayName),
                DateOnly.FromDateTime(row.ModifiedWhen),
                StatsAgedItem.GetDays(row.ModifiedWhen, data.Now))
            {
                AdminPath = itemPath(row.Link),
                Channel = StatsContentChannels.GetLabel(row.Channel, row.IsReusable, row.Workspace),
            })
            .ToList();

        return new(
            scope,
            query.Kind,
            query.ChannelId,
            hasOpenSteps,
            waitingCount,
            steps.Count,
            steps.Select(static step => step.WorkflowId).Distinct().Count(),
            Math.Max(data.OverdueCount, 0),
            OverdueDays,
            oldest is DateTime since ? DateOnly.FromDateTime(since) : null,
            oldest is DateTime from ? StatsAgedItem.GetDays(from, data.Now) : null,
            byStep,
            items);
    }

    private static StatsRankedEntry ToEntry(AwaitingApprovalStepRow step, DateTime now)
    {
        decimal oldestDays = StatsAgedItem.GetDays(step.OldestModifiedWhen, now);

        return new StatsRankedEntry(
            $"step:{step.StepId.ToString(CultureInfo.InvariantCulture)}",
            GetStepLabel(step.StepDisplayName),
            GetWorkflowLabel(step.WorkflowDisplayName),
            step.VariantCount,
            oldestDays,
            null);
    }

    private static string GetStepLabel(string? displayName) =>
        string.IsNullOrWhiteSpace(displayName) ? UnknownStepLabel : displayName;

    private static string GetWorkflowLabel(string? displayName) =>
        string.IsNullOrWhiteSpace(displayName) ? UnknownWorkflowLabel : displayName;
}

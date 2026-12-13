using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Language variants sitting in a custom workflow step, per step and longest waiting first. Counts are per language variant,
/// because workflow state is tracked per variant rather than per content item.
/// </summary>
/// <param name="Scope">Applied scope (<see cref="AwaitingApprovalScopes.Mine"/> or <see cref="AwaitingApprovalScopes.All"/>).</param>
/// <param name="Kind">Applied content type type filter (<c>Website</c>, <c>Reusable</c>, <c>Email</c>, <c>Headless</c>), or <c>null</c> for all.</param>
/// <param name="ChannelId">Applied channel filter, or <c>null</c> for all.</param>
/// <param name="HasOpenSteps">
/// Whether any custom step is in scope. <c>false</c> with <see cref="AwaitingApprovalScopes.Mine"/> means the user is not
/// assigned to a step, which the client words differently from "nothing is waiting".
/// </param>
/// <param name="WaitingCount">Waiting language variants.</param>
/// <param name="StepCount">Steps holding at least one variant.</param>
/// <param name="WorkflowCount">Workflows holding at least one variant.</param>
/// <param name="OverdueCount">Variants waiting longer than <paramref name="OverdueDays"/> days.</param>
/// <param name="OverdueDays">Days after which a variant counts as waiting too long (see <see cref="AwaitingApprovalReportBuilder.OverdueDays"/>).</param>
/// <param name="OldestWaitingSince">Last change of the longest-waiting variant (server date), or <c>null</c> when nothing waits.</param>
/// <param name="OldestWaitingDays">Whole days the longest-waiting variant has waited, or <c>null</c> when nothing waits.</param>
/// <param name="ByStep">
/// Variants per step, most first. <see cref="StatsRankedItem.Label"/> is the step,
/// <see cref="StatsRankedItem.SecondaryLabel"/> its workflow, and
/// <see cref="StatsRankedItem.SecondaryValue"/> the age of the step's longest-waiting variant in whole days.
/// </param>
/// <param name="Items">
/// Waiting variants, longest waiting first (up to <see cref="AwaitingApprovalReportBuilder.ListLimit"/>).
/// <see cref="StatsAgedItem.Detail"/> is the step, <see cref="StatsAgedItem.Since"/> the variant's last change
/// and <see cref="StatsAgedItem.Channel"/> the channel text.
/// </param>
public sealed record AwaitingApprovalResult(
    string Scope,
    string? Kind,
    int? ChannelId,
    bool HasOpenSteps,
    int WaitingCount,
    int StepCount,
    int WorkflowCount,
    int OverdueCount,
    int OverdueDays,
    DateOnly? OldestWaitingSince,
    int? OldestWaitingDays,
    StatsRankedResult ByStep,
    IReadOnlyList<StatsAgedItem> Items)
{
    /// <summary>
    /// When the data was read from the database. Can be older than the request when served from cache.
    /// </summary>
    public DateTimeOffset UpdatedAt { get; init; }
}

/// <summary>
/// Scopes of the awaiting approval report. Stored in the cache key, so do not change the values.
/// </summary>
public static class AwaitingApprovalScopes
{
    /// <summary>Only steps the signed-in user's roles may act on. The default.</summary>
    public const string Mine = "mine";

    /// <summary>Every custom step, for auditing the whole backlog.</summary>
    public const string All = "all";

    /// <summary>The supported scopes.</summary>
    public static IReadOnlyList<string> Supported { get; } = [Mine, All];

    /// <summary>
    /// Returns <paramref name="scope"/> when it is known (case-insensitively), else <see cref="Mine"/>.
    /// </summary>
    public static string Normalize(string? scope) =>
        string.Equals(scope?.Trim(), All, StringComparison.OrdinalIgnoreCase) ? All : Mine;
}

/// <summary>
/// One custom workflow step holding waiting variants.
/// </summary>
/// <param name="StepId">Workflow step ID.</param>
/// <param name="StepDisplayName">Step display name, or <c>null</c> when the step no longer exists.</param>
/// <param name="WorkflowId">Workflow ID.</param>
/// <param name="WorkflowDisplayName">Workflow display name, or <c>null</c>.</param>
/// <param name="VariantCount">Waiting variants in the step.</param>
/// <param name="OldestModifiedWhen">Last change of the step's longest-waiting variant (server time).</param>
internal sealed record AwaitingApprovalStepRow(
    int StepId,
    string? StepDisplayName,
    int WorkflowId,
    string? WorkflowDisplayName,
    int VariantCount,
    DateTime OldestModifiedWhen);

/// <summary>
/// One waiting language variant.
/// </summary>
/// <param name="Id">Language metadata ID.</param>
/// <param name="DisplayName">Variant display name.</param>
/// <param name="ContentType">Content type display name.</param>
/// <param name="Language">Language display name.</param>
/// <param name="StepDisplayName">Step display name, or <c>null</c>.</param>
/// <param name="WorkflowDisplayName">Workflow display name, or <c>null</c>.</param>
/// <param name="ModifiedWhen">Last change of the variant (server time), used as the waiting-age proxy.</param>
internal sealed record AwaitingApprovalItemRow(
    int Id,
    string DisplayName,
    string ContentType,
    string Language,
    string? StepDisplayName,
    string? WorkflowDisplayName,
    DateTime ModifiedWhen)
{
    /// <inheritdoc cref="ContentItemLink"/>
    public ContentItemLink? Link { get; init; }

    /// <summary>Channel display name, or <c>null</c>.</summary>
    public string? Channel { get; init; }

    /// <summary>Whether the item is a reusable item (it has no channel, but a workspace in the Content hub).</summary>
    public bool IsReusable { get; init; }

    /// <summary>Display name of the item's workspace, or <c>null</c>.</summary>
    public string? Workspace { get; init; }
}

/// <summary>
/// Data read by <see cref="IAwaitingApprovalRepository"/>.
/// </summary>
/// <param name="OverdueCount">Variants waiting too long (all, not only <paramref name="Items"/>).</param>
/// <param name="Steps">Waiting variants per step (all steps in scope).</param>
/// <param name="Items">Waiting variants, longest waiting first (up to <see cref="AwaitingApprovalReportBuilder.ListLimit"/>).</param>
internal sealed record AwaitingApprovalData(
    int OverdueCount,
    IReadOnlyList<AwaitingApprovalStepRow> Steps,
    IReadOnlyList<AwaitingApprovalItemRow> Items)
{
    public static AwaitingApprovalData Empty { get; } = new(0, [], []);

    /// <summary>
    /// Server time waiting ages are counted from (the read time).
    /// </summary>
    public DateTime Now { get; init; }
}

/// <summary>
/// Awaiting approval data with the time it was read. This is the cached value.
/// </summary>
internal sealed record AwaitingApprovalSnapshot(AwaitingApprovalData Data, DateTimeOffset ReadAt)
{
    /// <summary>
    /// Whether any custom step was in scope when the data was read. Cached with the data, so the empty state
    /// does not change wording between a cached and a fresh read.
    /// </summary>
    public bool HasOpenSteps { get; init; }
}

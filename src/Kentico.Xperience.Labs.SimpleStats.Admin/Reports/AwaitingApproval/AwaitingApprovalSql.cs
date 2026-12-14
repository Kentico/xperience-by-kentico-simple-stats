using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Builds the awaiting approval batch: waiting variants per step and the waiting variants themselves in one round trip
/// (see <see cref="Build"/>). Only constant SQL fragments are combined; all values are parameters.
/// </summary>
/// <remarks>
/// <para>
/// Items, variants, the kind and channel filter and the link and channel columns come from <see cref="StatsContentSql"/>.
/// A waiting variant is a language variant (<c>CMS_ContentItemLanguageMetadata</c>) whose
/// <c>ContentItemLanguageMetadataContentWorkflowStepID</c> is one of the steps in scope. The step and its workflow are joined
/// from <c>CMS_ContentWorkflowStep</c> and <c>CMS_ContentWorkflow</c>, as in the content inventory's workflow list.
/// </para>
/// <para>
/// The steps in scope are resolved in code (custom steps, optionally narrowed to the ones the signed-in user may act on) and
/// passed as one delimited list parameter, see <see cref="StatsSql.FormatDelimitedList"/>. An empty scope is never queried.
/// </para>
/// <para>
/// The time a variant entered its step is not stored, so the variant's last change (<c>ModifiedWhen</c>) is the waiting-age
/// proxy - the same proxy the content inventory's workflow list uses. Times are compared as stored (server local time).
/// </para>
/// </remarks>
internal static class AwaitingApprovalSql
{
    /// <summary>Variants last changed before this time are waiting too long.</summary>
    public const string OverdueBeforeParameter = "@OverdueBefore";

    /// <summary>Maximum number of listed variants.</summary>
    public const string LimitParameter = "@Limit";

    /// <summary>Workflow step IDs in scope, as <c>|1|2|</c>.</summary>
    public const string StepsParameter = "@StepIDs";

    // Only variants in one of the steps in scope. The IDs are whole numbers, so the delimited match is exact.
    private const string StepCondition = """
        AND CHARINDEX(N'|' + CAST(M.[ContentItemLanguageMetadataContentWorkflowStepID] AS nvarchar(11)) + N'|', @StepIDs) > 0
        """;

    // The step (S) and its workflow (W).
    private const string StepJoins = """
        INNER JOIN [CMS_ContentWorkflowStep] S ON S.[ContentWorkflowStepID] = M.[ContentItemLanguageMetadataContentWorkflowStepID]
                LEFT JOIN [CMS_ContentWorkflow] W ON W.[ContentWorkflowID] = S.[ContentWorkflowStepWorkflowID]
        """;

    // 1. Waiting variants per step, most first.
    // {0} = variants FROM, {1} = items WHERE.
    private const string StepsQuery = $$"""
        SELECT
            S.[ContentWorkflowStepID] AS [StepID],
            S.[ContentWorkflowStepDisplayName] AS [StepDisplayName],
            W.[ContentWorkflowID] AS [WorkflowID],
            W.[ContentWorkflowDisplayName] AS [WorkflowDisplayName],
            COUNT(*) AS [VariantCount],
            MIN(M.[ContentItemLanguageMetadataModifiedWhen]) AS [OldestModifiedWhen]
        {0}
        {{StepJoins}}
        {1}
            {{StepCondition}}
        GROUP BY
            S.[ContentWorkflowStepID],
            S.[ContentWorkflowStepDisplayName],
            W.[ContentWorkflowID],
            W.[ContentWorkflowDisplayName];
        """;

    // 2. Waiting variants, longest waiting first. The window count runs before TOP, so it covers all waiting variants.
    // {0} = variants FROM, {1} = items WHERE, {2} = link columns, {3} = link joins.
    private const string ItemsQuery = $$"""
        SELECT TOP (@Limit)
            M.[ContentItemLanguageMetadataID] AS [RowID],
            I.[ContentItemID],
            {2}
            L.[ContentLanguageName],
            M.[ContentItemLanguageMetadataDisplayName] AS [DisplayName],
            C.[ClassDisplayName],
            L.[ContentLanguageDisplayName],
            {{StatsContentSql.ChannelLabelColumns}}
            S.[ContentWorkflowStepDisplayName] AS [StepDisplayName],
            W.[ContentWorkflowDisplayName] AS [WorkflowDisplayName],
            M.[ContentItemLanguageMetadataModifiedWhen] AS [ModifiedWhen],
            SUM(CASE WHEN M.[ContentItemLanguageMetadataModifiedWhen] < @OverdueBefore THEN 1 ELSE 0 END) OVER () AS [OverdueCount]
        {0}
        INNER JOIN [CMS_ContentLanguage] L ON L.[ContentLanguageID] = M.[ContentItemLanguageMetadataContentLanguageID]
        {{StatsContentSql.ChannelLabelJoins}}
        {{StepJoins}}
        {3}
        {1}
            {{StepCondition}}
        ORDER BY M.[ContentItemLanguageMetadataModifiedWhen], M.[ContentItemLanguageMetadataID];
        """;

    /// <summary>
    /// Returns the batch. Add <see cref="StatsContentSql.KindParameter"/> when <paramref name="hasKind"/> and
    /// <see cref="StatsContentSql.ChannelParameter"/> when <paramref name="hasChannel"/>; all other parameters
    /// (<see cref="StatsContentSql.ClassTypeParameter"/> and the ones of this class) are always used.
    /// </summary>
    /// <remarks>Result sets, in order: variants per step, waiting variants.</remarks>
    /// <param name="hasKind">Filter by content type type.</param>
    /// <param name="hasChannel">Filter by channel.</param>
    public static string Build(bool hasKind, bool hasChannel)
    {
        object[] args =
        [
            StatsContentSql.VariantsFrom,
            StatsContentSql.ItemsWhere(hasKind, hasChannel),
            StatsContentSql.LinkColumns,
            StatsContentSql.LinkApply,
        ];

        return string.Join(
            Environment.NewLine,
            new[] { StepsQuery, ItemsQuery }.Select(query => string.Format(null, query, args)));
    }
}

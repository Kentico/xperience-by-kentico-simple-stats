using System.Data;
using System.Data.Common;

using CMS.DataEngine;

using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Reads the language variants waiting in a workflow step from the database.
/// </summary>
internal interface IAwaitingApprovalRepository
{
    /// <summary>
    /// Returns the waiting variants per step, the waiting variants (longest waiting first) and the overdue count for the query.
    /// </summary>
    /// <param name="query">Normalized filter.</param>
    /// <param name="stepIds">Workflow steps in scope. Never empty - the caller returns an empty report instead.</param>
    /// <param name="now">Server time waiting ages are counted from (times are compared as stored).</param>
    /// <param name="cancellationToken">Cancellation token.</param>
    public Task<AwaitingApprovalData> GetData(
        StatsSnapshotQuery query,
        IReadOnlyList<int> stepIds,
        DateTime now,
        CancellationToken cancellationToken);
}

internal sealed class AwaitingApprovalRepository : IAwaitingApprovalRepository
{
    private const string ReportName = "awaiting approval";

    public async Task<AwaitingApprovalData> GetData(
        StatsSnapshotQuery query,
        IReadOnlyList<int> stepIds,
        DateTime now,
        CancellationToken cancellationToken)
    {
        if (stepIds.Count == 0)
        {
            return AwaitingApprovalData.Empty with { Now = now };
        }

        var parameters = new QueryDataParameters
        {
            new DataParameter(StatsContentSql.ClassTypeParameter, ClassType.CONTENT_TYPE),
            new DataParameter(AwaitingApprovalSql.OverdueBeforeParameter, AwaitingApprovalReportBuilder.GetOverdueBefore(now)),
            new DataParameter(AwaitingApprovalSql.LimitParameter, AwaitingApprovalReportBuilder.ListLimit),
            new DataParameter(
                AwaitingApprovalSql.StepsParameter,
                StatsSql.FormatDelimitedList(stepIds.Select(static id => id.ToString(System.Globalization.CultureInfo.InvariantCulture)))),
        };
        if (query.Kind is string kind)
        {
            parameters.Add(new DataParameter(StatsContentSql.KindParameter, kind));
        }
        if (query.ChannelId is int channelId)
        {
            parameters.Add(new DataParameter(StatsContentSql.ChannelParameter, channelId));
        }

        string sql = AwaitingApprovalSql.Build(query.Kind is not null, query.ChannelId is not null);

        await using var reader = await ConnectionHelper.ExecuteReaderAsync(sql, parameters, QueryTypeEnum.SQLQuery, CommandBehavior.Default, cancellationToken);

        var steps = await ReadSteps(reader, cancellationToken);
        await StatsSql.NextResult(reader, ReportName, cancellationToken);
        var (items, overdueCount) = await ReadItems(reader, cancellationToken);

        return new AwaitingApprovalData(overdueCount, steps, items) { Now = now };
    }

    private static async Task<IReadOnlyList<AwaitingApprovalStepRow>> ReadSteps(DbDataReader reader, CancellationToken cancellationToken)
    {
        int stepIdOrdinal = reader.GetOrdinal("StepID");
        int stepNameOrdinal = reader.GetOrdinal("StepDisplayName");
        int workflowIdOrdinal = reader.GetOrdinal("WorkflowID");
        int workflowNameOrdinal = reader.GetOrdinal("WorkflowDisplayName");
        int countOrdinal = reader.GetOrdinal("VariantCount");
        int oldestOrdinal = reader.GetOrdinal("OldestModifiedWhen");

        var rows = new List<AwaitingApprovalStepRow>();
        while (await reader.ReadAsync(cancellationToken))
        {
            rows.Add(new(
                reader.GetInt32(stepIdOrdinal),
                reader.IsDBNull(stepNameOrdinal) ? null : reader.GetString(stepNameOrdinal),
                reader.IsDBNull(workflowIdOrdinal) ? 0 : reader.GetInt32(workflowIdOrdinal),
                reader.IsDBNull(workflowNameOrdinal) ? null : reader.GetString(workflowNameOrdinal),
                reader.GetInt32(countOrdinal),
                reader.GetDateTime(oldestOrdinal)));
        }

        return rows;
    }

    private static async Task<(IReadOnlyList<AwaitingApprovalItemRow> Items, int OverdueCount)> ReadItems(DbDataReader reader, CancellationToken cancellationToken)
    {
        int idOrdinal = reader.GetOrdinal("RowID");
        int nameOrdinal = reader.GetOrdinal("DisplayName");
        int typeOrdinal = reader.GetOrdinal("ClassDisplayName");
        int languageOrdinal = reader.GetOrdinal("ContentLanguageDisplayName");
        int channelOrdinal = reader.GetOrdinal("ChannelDisplayName");
        int reusableOrdinal = reader.GetOrdinal("IsReusable");
        int workspaceOrdinal = reader.GetOrdinal("WorkspaceDisplayName");
        int stepOrdinal = reader.GetOrdinal("StepDisplayName");
        int workflowOrdinal = reader.GetOrdinal("WorkflowDisplayName");
        int modifiedOrdinal = reader.GetOrdinal("ModifiedWhen");
        int overdueOrdinal = reader.GetOrdinal("OverdueCount");
        var links = StatsContentLinkReader.From(reader, withChannels: true);

        var rows = new List<AwaitingApprovalItemRow>();
        int overdueCount = 0;
        while (await reader.ReadAsync(cancellationToken))
        {
            rows.Add(new(
                reader.GetInt32(idOrdinal),
                reader.GetString(nameOrdinal),
                reader.IsDBNull(typeOrdinal) ? string.Empty : reader.GetString(typeOrdinal),
                reader.GetString(languageOrdinal),
                reader.IsDBNull(stepOrdinal) ? null : reader.GetString(stepOrdinal),
                reader.IsDBNull(workflowOrdinal) ? null : reader.GetString(workflowOrdinal),
                reader.GetDateTime(modifiedOrdinal))
            {
                Link = links.Read(reader),
                Channel = reader.IsDBNull(channelOrdinal) ? null : reader.GetString(channelOrdinal),
                IsReusable = !reader.IsDBNull(reusableOrdinal) && reader.GetBoolean(reusableOrdinal),
                Workspace = reader.IsDBNull(workspaceOrdinal) ? null : reader.GetString(workspaceOrdinal),
            });
            overdueCount = reader.GetInt32(overdueOrdinal);
        }

        return (rows, overdueCount);
    }
}

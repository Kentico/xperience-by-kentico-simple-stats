using CMS.Helpers;

using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Builds the awaiting approval report.
/// </summary>
public interface IAwaitingApprovalService
{
    /// <summary>
    /// Returns the report for the query.
    /// </summary>
    /// <param name="query">Normalized kind and channel filter (see <see cref="StatsContentKinds.Normalize"/>).</param>
    /// <param name="scope">Scope (see <see cref="AwaitingApprovalScopes"/>); <c>null</c> or anything unknown is treated as "mine".</param>
    /// <param name="userId">Signed-in administration user, whose steps the "mine" scope reports.</param>
    /// <param name="refresh">When <c>true</c>, cached data is dropped and read again from the database (then cached again).</param>
    /// <param name="cancellationToken">Cancellation token.</param>
    public Task<AwaitingApprovalResult> GetReport(
        StatsSnapshotQuery query,
        string? scope,
        int userId,
        bool refresh,
        CancellationToken cancellationToken);
}

internal sealed class AwaitingApprovalService(
    IAwaitingApprovalRepository repository,
    IAwaitingApprovalStepProvider stepProvider,
    IProgressiveCache cache,
    IStatsCacheInvalidator cacheInvalidator,
    IStatsAdminLinks adminLinks,
    TimeProvider clock) : IAwaitingApprovalService
{
    private readonly IAwaitingApprovalRepository repository = repository;
    private readonly IAwaitingApprovalStepProvider stepProvider = stepProvider;
    private readonly IProgressiveCache cache = cache;
    private readonly IStatsCacheInvalidator cacheInvalidator = cacheInvalidator;
    private readonly IStatsAdminLinks adminLinks = adminLinks;
    private readonly TimeProvider clock = clock;

    public async Task<AwaitingApprovalResult> GetReport(
        StatsSnapshotQuery query,
        string? scope,
        int userId,
        bool refresh,
        CancellationToken cancellationToken)
    {
        string normalizedScope = AwaitingApprovalScopes.Normalize(scope);

        // The steps in scope depend on the user's roles, so the cache key carries the user as well as the scope:
        // one user's queue must never be served to another. "All" is the same for everyone, so it drops the user.
        int keyUserId = normalizedScope == AwaitingApprovalScopes.All ? 0 : userId;

        var settings = StatsCache.CreateSettings(
            "awaiting-approval",
            normalizedScope,
            keyUserId,
            query.Kind ?? "all",
            query.ChannelId ?? 0);

        var snapshot = await cache.LoadAsync(
            cacheInvalidator,
            settings,
            refresh,
            async token =>
            {
                var stepIds = await stepProvider.GetStepIds(normalizedScope, userId, token);

                return new AwaitingApprovalSnapshot(
                    await repository.GetData(query, stepIds, clock.GetLocalNow().DateTime, token),
                    clock.GetUtcNow())
                {
                    HasOpenSteps = stepIds.Count > 0,
                };
            },
            cancellationToken);

        var result = AwaitingApprovalReportBuilder.Build(
            query,
            normalizedScope,
            snapshot.HasOpenSteps,
            snapshot.Data,
            link => StatsContentItemPaths.GetPath(adminLinks, link));

        return result with
        {
            ByStep = result.ByStep with { UpdatedAt = snapshot.ReadAt },
            UpdatedAt = snapshot.ReadAt,
        };
    }
}

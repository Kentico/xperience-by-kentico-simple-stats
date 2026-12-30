using Kentico.Xperience.Admin.Base;
using Kentico.Xperience.Admin.Base.Authentication;
using Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;
using Kentico.Xperience.Labs.SimpleStats.Admin.Shared;
using Kentico.Xperience.Labs.SimpleStats.Admin.UIPages;

[assembly: UIPage(
    uiPageType: typeof(AwaitingApprovalPage),
    parentType: typeof(StatsContentSection),
    slug: "awaiting-approval",
    name: "Awaiting approval",
    templateName: AwaitingApprovalPage.TEMPLATE_NAME,
    order: 515,
    Icon = Icons.ClipboardChecklist)]

namespace Kentico.Xperience.Labs.SimpleStats.Admin.UIPages;

/// <summary>
/// Language variants sitting in a custom workflow step the signed-in user may act on: what is waiting for them,
/// in which step, and for how long. Administrators can widen the scope to every custom step.
/// </summary>
[UIEvaluatePermission(StatsPermissions.AWAITING_APPROVAL)]
public sealed class AwaitingApprovalPage(
    IAwaitingApprovalService awaitingApprovalService,
    IStatsChannelOptionsProvider channelOptionsProvider,
    IPageLinkGenerator pageLinkGenerator,
    IAuthenticatedUserAccessor userAccessor,
    IUIPermissionEvaluator permissionEvaluator,
    IStatsExportEventPublisher exportEventPublisher) : StatsReportPage<AwaitingApprovalClientProperties>(permissionEvaluator, exportEventPublisher)
{
    public const string TEMPLATE_NAME = "@kentico/xperience-labs-simple-stats-admin/AwaitingApproval";

    private readonly IAwaitingApprovalService awaitingApprovalService = awaitingApprovalService;
    private readonly IStatsChannelOptionsProvider channelOptionsProvider = channelOptionsProvider;
    private readonly IPageLinkGenerator pageLinkGenerator = pageLinkGenerator;
    private readonly IAuthenticatedUserAccessor userAccessor = userAccessor;

    protected override async Task<AwaitingApprovalClientProperties> ConfigureReportProperties(AwaitingApprovalClientProperties properties)
    {
        var channels = await channelOptionsProvider.GetChannelOptions(StatsContentKinds.ChannelTypes, CancellationToken.None);
        var query = StatsContentKinds.Normalize(null, channels);

        properties.Report = await awaitingApprovalService.GetReport(
            query,
            AwaitingApprovalScopes.Mine,
            await GetUserId(),
            refresh: false,
            CancellationToken.None);
        properties.Channels = channels;
        properties.PagePath = pageLinkGenerator.GetPath<AwaitingApprovalPage>();

        return properties;
    }

    [PageCommand(CommandName = "LOAD", Permission = StatsPermissions.AWAITING_APPROVAL)]
    public async Task<ICommandResponse<AwaitingApprovalResult>> Load(StatsSnapshotLoadRequest request, CancellationToken cancellationToken)
    {
        // Kind and channel as in the content inventory: a channel that does not fit the kind is dropped.
        var channels = await channelOptionsProvider.GetChannelOptions(StatsContentKinds.ChannelTypes, cancellationToken);
        var query = StatsContentKinds.Normalize(request?.Filter, channels);

        var report = await awaitingApprovalService.GetReport(
            query,
            request?.Filter?.Scope,
            await GetUserId(),
            request?.Refresh ?? false,
            cancellationToken);

        return ResponseFrom(report);
    }

    /// <summary>
    /// Signed-in administration user, or 0 when there is none. The report scopes "mine" to their roles.
    /// </summary>
    private async Task<int> GetUserId() => (await userAccessor.Get())?.UserID ?? 0;
}

public sealed class AwaitingApprovalClientProperties : StatsReportClientProperties
{
    public AwaitingApprovalResult? Report { get; set; }

    /// <summary>
    /// Website, email and headless channels. The client shows the ones that match the selected kind.
    /// </summary>
    public IReadOnlyList<StatsChannelOption> Channels { get; set; } = [];

    /// <summary>
    /// Path of this page relative to the admin root. The client uses it to turn admin paths into links.
    /// </summary>
    public string? PagePath { get; set; }
}

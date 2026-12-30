using CMS.ContentWorkflowEngine;
using CMS.ContentWorkflowEngine.Internal;
using CMS.DataEngine;

namespace Kentico.Xperience.Labs.SimpleStats.Admin.Reports.AwaitingApproval;

/// <summary>
/// Resolves the workflow steps a report run covers.
/// </summary>
internal interface IAwaitingApprovalStepProvider
{
    /// <summary>
    /// Returns the IDs of the custom workflow steps in scope, in step order.
    /// </summary>
    /// <param name="scope">
    /// <see cref="AwaitingApprovalScopes.Mine"/> for the steps <paramref name="userId"/> may act on,
    /// <see cref="AwaitingApprovalScopes.All"/> for every custom step.
    /// </param>
    /// <param name="userId">Signed-in administration user, ignored by <see cref="AwaitingApprovalScopes.All"/>.</param>
    /// <param name="cancellationToken">Cancellation token.</param>
    public Task<IReadOnlyList<int>> GetStepIds(string scope, int userId, CancellationToken cancellationToken);
}

internal sealed class AwaitingApprovalStepProvider(
    IInfoProvider<ContentWorkflowStepInfo> stepProvider,
    IWorkflowStepRoleArbiter stepRoleArbiter) : IAwaitingApprovalStepProvider
{
    private readonly IInfoProvider<ContentWorkflowStepInfo> stepProvider = stepProvider;
    private readonly IWorkflowStepRoleArbiter stepRoleArbiter = stepRoleArbiter;

    public async Task<IReadOnlyList<int>> GetStepIds(string scope, int userId, CancellationToken cancellationToken)
    {
        // Only custom steps: a variant in the initial step is still being written and one in the final step is
        // published, so neither waits on an approver.
        var steps = await stepProvider
            .Get()
            .WhereEquals(nameof(ContentWorkflowStepInfo.ContentWorkflowStepType), (int)ContentWorkflowStepType.Custom)
            .Columns(nameof(ContentWorkflowStepInfo.ContentWorkflowStepID))
            .OrderBy(nameof(ContentWorkflowStepInfo.ContentWorkflowStepOrder))
            .GetEnumerableTypedResultAsync(cancellationToken: cancellationToken);

        var stepIds = steps.Select(static step => step.ContentWorkflowStepID).ToList();

        if (scope == AwaitingApprovalScopes.All || stepIds.Count == 0)
        {
            return stepIds;
        }

        // Asked per step rather than per item: the arbiter covers both the roles assigned to a step and the roles
        // given full control of the workflow, and the number of custom steps is small and bounded.
        var open = new List<int>();

        foreach (int stepId in stepIds)
        {
            if (await stepRoleArbiter.CanWorkWithContentItemInStep(userId, stepId, cancellationToken))
            {
                open.Add(stepId);
            }
        }

        return open;
    }
}

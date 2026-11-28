-- Simple Stats sample data (see README.md in this folder). Local DancingGoat database only; never run on a real project.
--
-- Seeds member roles for visual testing of the member registrations report ("Members by role" tile).
-- Runs after simple-stats-seed-06-members (re-running that one removes the role memberships of seeded members; run this again then).
--
-- The roles are DancingGoat objects in the CI repository (cms.memberrole Premium, Partners, NewsletterOnly, BetaTesters), because a
-- CI restore deletes tracked objects that are not in the repository; a missing role is skipped.
-- Puts ~60% of the seeded members in 1-2 roles, uneven sizes:
--   Premium ~30%, Partners ~15%, Newsletter only ~10% (+ ~1/3 of Premium also get it), Beta testers: a few Partners.
-- Seeded members are those with the deterministic GUIDs of simple-stats-seed-06-members (MD5 of 'SEED-MEMBER|contact').
-- Re-running deletes the role memberships of seeded members first.
--

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
SET XACT_ABORT ON;

DECLARE @Marker nvarchar(20) = N'SEED-MEMBER';

BEGIN TRANSACTION;

-- 1. Roles (CI repository objects).
DECLARE @Premium int = (SELECT [MemberRoleID] FROM [CMS_MemberRole] WHERE [MemberRoleName] = N'Premium');
DECLARE @Partners int = (SELECT [MemberRoleID] FROM [CMS_MemberRole] WHERE [MemberRoleName] = N'Partners');
DECLARE @Newsletter int = (SELECT [MemberRoleID] FROM [CMS_MemberRole] WHERE [MemberRoleName] = N'NewsletterOnly');
DECLARE @Beta int = (SELECT [MemberRoleID] FROM [CMS_MemberRole] WHERE [MemberRoleName] = N'BetaTesters');

-- 3. Deterministic buckets per seeded member (0-99), plus a second value for the second role.
DECLARE @Seeded TABLE ([MemberID] int PRIMARY KEY, [Bucket] int, [Second] int);
INSERT INTO @Seeded
SELECT M.[MemberID],
    ABS(CHECKSUM(M.[MemberGuid], N'role')) % 100,
    ABS(CHECKSUM(M.[MemberGuid], N'second-role')) % 100
FROM [CMS_Member] M
JOIN [OM_Contact] C ON M.[MemberGuid] = CAST(HASHBYTES('MD5', CONCAT(@Marker, N'|', C.[ContactID])) AS uniqueidentifier);

DELETE FROM [CMS_MemberRoleMember] WHERE [MemberRoleMemberMemberID] IN (SELECT [MemberID] FROM @Seeded);

-- Buckets 0-44: no role.
INSERT INTO [CMS_MemberRoleMember] ([MemberRoleMemberMemberID], [MemberRoleMemberMemberRoleID])
SELECT S.[MemberID], R.[RoleID]
FROM @Seeded S
CROSS APPLY (
    SELECT @Premium AS [RoleID] WHERE S.[Bucket] BETWEEN 45 AND 74
    UNION ALL SELECT @Partners WHERE S.[Bucket] BETWEEN 75 AND 89
    UNION ALL SELECT @Newsletter WHERE S.[Bucket] >= 90
    -- Second roles.
    UNION ALL SELECT @Newsletter WHERE S.[Bucket] BETWEEN 45 AND 74 AND S.[Second] < 33
    UNION ALL SELECT @Beta WHERE S.[Bucket] BETWEEN 75 AND 89 AND S.[Second] < 40
) R
WHERE R.[RoleID] IS NOT NULL;

COMMIT TRANSACTION;

SELECT R.[MemberRoleDisplayName], COUNT(RM.[MemberRoleMemberID]) AS [Members]
FROM [CMS_MemberRole] R
LEFT JOIN [CMS_MemberRoleMember] RM ON RM.[MemberRoleMemberMemberRoleID] = R.[MemberRoleID]
WHERE R.[MemberRoleName] IN (N'Premium', N'Partners', N'NewsletterOnly', N'BetaTesters')
GROUP BY R.[MemberRoleDisplayName]
ORDER BY [Members] DESC;

SELECT COUNT(*) AS [MembersWithoutRole]
FROM [CMS_Member] M
WHERE NOT EXISTS (SELECT 1 FROM [CMS_MemberRoleMember] RM WHERE RM.[MemberRoleMemberMemberID] = M.[MemberID]);

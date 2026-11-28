-- Simple Stats sample data (see README.md in this folder). Local DancingGoat database only; never run on a real project.
--
-- Base data that the other seeds build on: 300 contacts and their website activity, deterministic, dates relative to today.
--   Contacts: created over the last 180 days, more in recent weeks and fewer on weekends. Seed contact 1 is "Alexander Thompson"
--   (contact stats seed). Every 10th contact is anonymous (no name or email, like a visitor who never submitted a form).
--   Names, companies and emails (first.last<n>@example.com) follow DancingGoat's Sample data generator.
--   Activities (ActivityComment = 'seed:base'): 1-8 browsing sessions per contact between its creation and today, each a landing page
--   activity plus 1-4 page visits; form submissions (Coffee sample list, Dancing Goat subscription, a few Contact Us) and clicks in
--   the regular emails for contacts with an email.
--
-- Re-runnable: contacts are matched by their deterministic GUIDs (MD5 of 'SEED-CONTACT|n') and updated in place, so rows of other
-- seeds that point to them stay valid; the marked activities are deleted and inserted again.

SET NOCOUNT ON;

DECLARE @Marker nvarchar(50) = N'seed:base';
DECLARE @ContactCount int = 300;
DECLARE @Host nvarchar(100) = N'http://localhost:48896';
DECLARE @Now datetime2(7) = SYSDATETIME();
DECLARE @Today date = CAST(@Now AS date);
DECLARE @ChannelID int = (SELECT [ChannelID] FROM [CMS_Channel] WHERE [ChannelName] = N'DancingGoatPages');
DECLARE @EmailChannelID int = (SELECT [ChannelID] FROM [CMS_Channel] WHERE [ChannelName] = N'DancingGoatEmails');

IF @ChannelID IS NULL
BEGIN
    PRINT N'Channel DancingGoatPages not found; nothing to seed.';
    RETURN;
END;

-- Numbers 1-2000.
IF OBJECT_ID(N'tempdb..#Numbers') IS NOT NULL DROP TABLE #Numbers;
SELECT TOP (2000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [N] INTO #Numbers FROM sys.all_objects A CROSS JOIN sys.all_objects B;

DECLARE @FirstNames TABLE ([No] int PRIMARY KEY, [Name] nvarchar(50) NOT NULL);
INSERT INTO @FirstNames VALUES
    (0, N'Emma'), (1, N'Liam'), (2, N'Olivia'), (3, N'Noah'), (4, N'Ava'), (5, N'Ethan'), (6, N'Sophia'), (7, N'Mason'), (8, N'Isabella'),
    (9, N'James'), (10, N'Charlotte'), (11, N'Oliver'), (12, N'Amelia'), (13, N'Elijah'), (14, N'Mia'), (15, N'William'), (16, N'Harper'),
    (17, N'Benjamin'), (18, N'Evelyn'), (19, N'Lucas'), (20, N'Abigail'), (21, N'Henry'), (22, N'Emily'), (23, N'Alexander'),
    (24, N'Elizabeth'), (25, N'Michael'), (26, N'Sofia'), (27, N'Daniel'), (28, N'Avery'), (29, N'Matthew');

DECLARE @LastNames TABLE ([No] int PRIMARY KEY, [Name] nvarchar(50) NOT NULL);
INSERT INTO @LastNames VALUES
    (0, N'Johnson'), (1, N'Smith'), (2, N'Williams'), (3, N'Brown'), (4, N'Jones'), (5, N'Garcia'), (6, N'Martinez'), (7, N'Rodriguez'),
    (8, N'Wilson'), (9, N'Anderson'), (10, N'Taylor'), (11, N'Thomas'), (12, N'Moore'), (13, N'Jackson'), (14, N'Martin'), (15, N'Lee'),
    (16, N'Thompson'), (17, N'White'), (18, N'Harris'), (19, N'Clark'), (20, N'Lewis'), (21, N'Robinson'), (22, N'Walker'), (23, N'Hall'),
    (24, N'Allen'), (25, N'Young'), (26, N'King'), (27, N'Wright'), (28, N'Lopez'), (29, N'Hill');

DECLARE @Companies TABLE ([No] int PRIMARY KEY, [Name] nvarchar(100) NOT NULL);
INSERT INTO @Companies VALUES
    (0, N'Acme Corp'), (1, N'Tech Solutions'), (2, N'Digital Marketing Inc'), (3, N'Consulting Group'), (4, N'Retail Chain'),
    (5, N'Manufacturing Co'), (6, N'Design Studio'), (7, N'Finance Partners'), (8, N'Healthcare Services'), (9, N'Education Hub'),
    (10, N'Global Enterprises'), (11, N'Innovation Labs'), (12, N'Strategic Advisors'), (13, N'Creative Agency'), (14, N'Data Systems'),
    (15, N'Cloud Services'), (16, N'Marketing Pro'), (17, N'Business Solutions'), (18, N'Development Group'), (19, N'Analytics Partners');

-- Contacts. Hash bytes pick names, company and the creation day (1 - sqrt: recent days more likely; weekend days mostly moved to Friday).
IF OBJECT_ID(N'tempdb..#Contacts') IS NOT NULL DROP TABLE #Contacts;
CREATE TABLE #Contacts (
    [No] int PRIMARY KEY,
    [Guid] uniqueidentifier NOT NULL,
    [FirstName] nvarchar(100) NULL,
    [LastName] nvarchar(100) NULL,
    [Email] nvarchar(254) NULL,
    [Company] nvarchar(100) NULL,
    [Created] datetime2(7) NOT NULL,
    [ContactID] int NULL
);

WITH [H] AS (
    SELECT [N], HASHBYTES('MD5', CONCAT(N'SEED-CONTACT|', [N])) AS [Hash] FROM #Numbers WHERE [N] <= @ContactCount
),
[V] AS (
    SELECT [N], [Hash],
        CAST(SUBSTRING([Hash], 1, 1) AS int) AS [B1], CAST(SUBSTRING([Hash], 2, 1) AS int) AS [B2],
        CAST(SUBSTRING([Hash], 3, 1) AS int) AS [B3], CAST(SUBSTRING([Hash], 4, 2) AS int) AS [W4],
        CAST(SUBSTRING([Hash], 6, 1) AS int) AS [B6], CAST(SUBSTRING([Hash], 7, 1) AS int) AS [B7]
    FROM [H]
),
[D] AS (
    SELECT V.*, DATEADD(day, -CAST(FLOOR(179.99 * (1 - SQRT(V.[W4] / 65535.0))) AS int), @Today) AS [Day] FROM [V] V
)
INSERT INTO #Contacts ([No], [Guid], [FirstName], [LastName], [Email], [Company], [Created])
SELECT D.[N], CAST(D.[Hash] AS uniqueidentifier),
    CASE WHEN D.[N] = 1 THEN N'Alexander' WHEN D.[N] % 10 = 0 THEN NULL ELSE F.[Name] END,
    CASE WHEN D.[N] = 1 THEN N'Thompson' WHEN D.[N] % 10 = 0 THEN CONCAT(N'Anonymous - ', D.[N]) ELSE L.[Name] END,
    CASE WHEN D.[N] = 1 THEN N'alexander.thompson1@example.com' WHEN D.[N] % 10 = 0 THEN NULL
        ELSE LOWER(F.[Name]) + N'.' + LOWER(L.[Name]) + CAST(D.[N] AS nvarchar(10)) + N'@example.com' END,
    CASE WHEN D.[N] % 10 = 0 OR D.[B6] % 4 = 0 THEN NULL ELSE C.[Name] END,
    -- Weekend: 3 in 4 moved back to Friday. Time of day 7:00-22:59.
    DATEADD(second, 7 * 3600 + (D.[B7] * 211 + D.[B3] * 13) % (16 * 3600),
        CAST(DATEADD(day,
            CASE WHEN D.[B3] % 4 <> 0 THEN
                CASE DATEDIFF(day, '19000101', D.[Day]) % 7 WHEN 5 THEN -1 WHEN 6 THEN -2 ELSE 0 END
            ELSE 0 END, D.[Day]) AS datetime2(7)))
FROM [D] D
INNER JOIN @FirstNames F ON F.[No] = D.[B1] % 30
INNER JOIN @LastNames L ON L.[No] = D.[B2] % 30
INNER JOIN @Companies C ON C.[No] = D.[B6] % 20;

-- Nothing in the future (a time of day later than now on today's date).
UPDATE #Contacts SET [Created] = DATEADD(hour, -1, @Now) WHERE [Created] > @Now;

UPDATE C SET
    [ContactFirstName] = S.[FirstName], [ContactLastName] = S.[LastName], [ContactEmail] = S.[Email], [ContactCompanyName] = S.[Company],
    [ContactCreated] = S.[Created], [ContactLastModified] = S.[Created], [ContactMonitored] = 1
FROM [OM_Contact] C
INNER JOIN #Contacts S ON S.[Guid] = C.[ContactGUID];
PRINT CONCAT(N'Updated contacts: ', @@ROWCOUNT);

INSERT INTO [OM_Contact] ([ContactFirstName], [ContactLastName], [ContactEmail], [ContactCompanyName], [ContactMonitored], [ContactGUID],
    [ContactLastModified], [ContactCreated], [ContactBounces], [ContactSalesForceLeadReplicationDisabled], [ContactSalesForceLeadReplicationRequired])
SELECT S.[FirstName], S.[LastName], S.[Email], S.[Company], 1, S.[Guid], S.[Created], S.[Created], 0, 0, 0
FROM #Contacts S
WHERE NOT EXISTS (SELECT 1 FROM [OM_Contact] C WHERE C.[ContactGUID] = S.[Guid]);
PRINT CONCAT(N'Inserted contacts: ', @@ROWCOUNT);

UPDATE S SET [ContactID] = C.[ContactID] FROM #Contacts S INNER JOIN [OM_Contact] C ON C.[ContactGUID] = S.[Guid];

DELETE FROM [OM_Activity] WHERE [ActivityComment] = @Marker;
PRINT CONCAT(N'Deleted marked activities: ', @@ROWCOUNT);

-- Pages (real WebPageItemGUIDs of the DancingGoat site) with weights for landing and browsing. Spanish home for some sessions.
DECLARE @Pages TABLE ([PageNo] int PRIMARY KEY, [PageGUID] uniqueidentifier NOT NULL, [Language] nvarchar(10) NOT NULL, [Path] nvarchar(200) NOT NULL,
    [Name] nvarchar(200) NOT NULL, [Weight] int NOT NULL, [From] int NULL, [To] int NULL);
INSERT INTO @Pages ([PageNo], [PageGUID], [Language], [Path], [Name], [Weight]) VALUES
    (0,  '9276D053-D581-4D48-80C6-953B088EC5AA', N'en', N'/',                                    N'Home', 30),
    (1,  '9276D053-D581-4D48-80C6-953B088EC5AA', N'es', N'/es/',                                 N'Inicio', 4),
    (2,  '888992C0-8702-4C4D-B50E-AC7C61F0A2FE', N'en', N'/store',                               N'Store', 14),
    (3,  '221B2DA3-9225-4730-B880-657AC4D35B51', N'en', N'/store/coffees',                       N'Coffees', 10),
    (4,  'C473A72C-60AD-484D-94DA-DC64B16B2B65', N'en', N'/store/brewers',                       N'Brewers', 7),
    (5,  'CB00D527-41F3-4F99-8231-2404951C3683', N'en', N'/store/grinders',                      N'Grinders', 3),
    (6,  '3D56A04B-4C61-4241-B103-625A1613340D', N'en', N'/coffee-samples',                      N'Coffee samples', 8),
    (7,  '4C572828-78AF-49CE-89E5-5A87A31EC2CD', N'en', N'/articles',                            N'Articles', 7),
    (8,  '5FDCF2ED-C672-46F1-B959-776142BB6A74', N'en', N'/articles/coffee-beverages-explained', N'Coffee Beverages Explained', 5),
    (9,  'CD4D9A49-E1D3-40A3-B41C-D9A7BF982F02', N'en', N'/articles/which-brewing-fits-you',     N'Which brewing fits you?', 3),
    (10, '2706B01E-92D1-423F-815F-084ECB08FA39', N'en', N'/articles/on-roasts',                  N'On Roasts', 2),
    (11, '496BB3FE-4AB7-4BC8-AC3E-ED058678D32D', N'en', N'/products/hario-v60',                  N'Hario V60', 3),
    (12, '4DEC31CC-4B71-48C6-B30F-E5827E195DB2', N'en', N'/products/chemex',                     N'Chemex', 2),
    (13, '9CC3F821-1FA7-45A0-8E76-A25916D99D6D', N'en', N'/products/aeropress',                  N'AeroPress', 1),
    (14, '1936F468-5F93-427A-9C62-0DA5B0A7A094', N'en', N'/contacts',                            N'Contacts', 1);

DELETE P FROM @Pages P WHERE NOT EXISTS (SELECT 1 FROM [CMS_WebPageItem] W WHERE W.[WebPageItemGUID] = P.[PageGUID]);

UPDATE P SET [From] = R.[From], [To] = R.[To]
FROM @Pages P
INNER JOIN (
    SELECT [PageNo], SUM([Weight]) OVER (ORDER BY [PageNo] ROWS UNBOUNDED PRECEDING) - [Weight] AS [From],
        SUM([Weight]) OVER (ORDER BY [PageNo] ROWS UNBOUNDED PRECEDING) AS [To]
    FROM @Pages
) R ON R.[PageNo] = P.[PageNo];
DECLARE @TotalWeight int = (SELECT MAX([To]) FROM @Pages);

-- Sessions: 1-8 per contact (a few heavy visitors), on days between the contact's creation and today (evenly; recent weeks still get more because there are more recent contacts).
IF OBJECT_ID(N'tempdb..#Sessions') IS NOT NULL DROP TABLE #Sessions;
CREATE TABLE #Sessions ([ContactNo] int NOT NULL, [SessionNo] int NOT NULL, [ContactID] int NOT NULL, [HasEmail] bit NOT NULL, [Start] datetime2(7) NOT NULL,
    [R1] int NOT NULL, [R2] int NOT NULL, [R3] int NOT NULL, [R4] int NOT NULL, PRIMARY KEY ([ContactNo], [SessionNo]));

WITH [S] AS (
    SELECT C.[No], X.[N] AS [SessionNo], C.[ContactID], CASE WHEN C.[Email] IS NULL THEN 0 ELSE 1 END AS [HasEmail], C.[Created],
        HASHBYTES('MD5', CONCAT(N'SEED-SESSION|', C.[No], N'|', X.[N])) AS [Hash]
    FROM #Contacts C
    CROSS APPLY (SELECT CAST(SUBSTRING(HASHBYTES('MD5', CONCAT(N'SEED-SESSIONS|', C.[No])), 1, 1) AS int) AS [B]) K
    INNER JOIN #Numbers X ON X.[N] <= CASE WHEN K.[B] < 13 THEN 8 ELSE 1 + K.[B] % 5 END
)
INSERT INTO #Sessions
SELECT S.[No], S.[SessionNo], S.[ContactID], S.[HasEmail],
    -- First session at the contact's creation; later ones after it.
    CASE WHEN S.[SessionNo] = 1 THEN S.[Created]
    ELSE DATEADD(second, 7 * 3600 + CAST(SUBSTRING(S.[Hash], 3, 2) AS int) % (16 * 3600),
        CAST(DATEADD(day, -CAST(FLOOR(DATEDIFF(day, S.[Created], @Today) * (CAST(SUBSTRING(S.[Hash], 1, 2) AS int) / 65535.0)) AS int), @Today) AS datetime2(7)))
    END,
    CAST(SUBSTRING(S.[Hash], 5, 2) AS int), CAST(SUBSTRING(S.[Hash], 7, 2) AS int),
    CAST(SUBSTRING(S.[Hash], 9, 2) AS int), CAST(SUBSTRING(S.[Hash], 11, 2) AS int)
FROM [S] S;

DELETE FROM #Sessions WHERE [Start] > @Now;

-- Pages of a session: the landing page (step 0) plus 0-3 more pages, two minutes apart.
IF OBJECT_ID(N'tempdb..#Visits') IS NOT NULL DROP TABLE #Visits;
SELECT S.[ContactNo], S.[SessionNo], S.[ContactID], S.[HasEmail], X.[Step], DATEADD(second, 120 * X.[Step], S.[Start]) AS [At], P.[PageNo], S.[R4]
INTO #Visits
FROM #Sessions S
CROSS APPLY (VALUES (0, S.[R1]), (1, S.[R2]), (2, S.[R3]), (3, S.[R2] + S.[R3])) X ([Step], [R])
INNER JOIN @Pages P ON X.[R] % @TotalWeight >= P.[From] AND X.[R] % @TotalWeight < P.[To]
WHERE X.[Step] <= S.[R4] % 4;

INSERT INTO [OM_Activity] ([ActivityContactID], [ActivityCreated], [ActivityType], [ActivityItemID], [ActivityItemDetailID], [ActivityURL],
    [ActivityTitle], [ActivityComment], [ActivityURLReferrer], [ActivityTrackedWebsiteID], [ActivityWebPageItemGUID], [ActivityLanguageID], [ActivityChannelID])
-- Landing page activity at the start of each session.
SELECT V.[ContactID], V.[At], N'landingpage', 0, 0, @Host + P.[Path], N'Landing page ''' + P.[Name] + N'''', @Marker, N'', 0,
    P.[PageGUID], L.[ContentLanguageID], @ChannelID
FROM #Visits V
INNER JOIN @Pages P ON P.[PageNo] = V.[PageNo]
INNER JOIN [CMS_ContentLanguage] L ON L.[ContentLanguageName] = P.[Language]
WHERE V.[Step] = 0
UNION ALL
-- Page visit of every page in the session.
SELECT V.[ContactID], DATEADD(millisecond, 2, V.[At]), N'pagevisit', 0, 0, @Host + P.[Path], N'Page visit ''' + P.[Name] + N'''', @Marker, N'', 0,
    P.[PageGUID], L.[ContentLanguageID], @ChannelID
FROM #Visits V
INNER JOIN @Pages P ON P.[PageNo] = V.[PageNo]
INNER JOIN [CMS_ContentLanguage] L ON L.[ContentLanguageName] = P.[Language];
PRINT CONCAT(N'Inserted page activities: ', @@ROWCOUNT);

-- Form submissions (contacts with an email): Coffee sample list after a visit to the samples page (1 in 2), Dancing Goat subscription
-- in about 1 in 7 sessions, Contact Us after a visit to the contacts page.
INSERT INTO [OM_Activity] ([ActivityContactID], [ActivityCreated], [ActivityType], [ActivityItemID], [ActivityURL], [ActivityTitle],
    [ActivityComment], [ActivityChannelID])
SELECT V.[ContactID], DATEADD(second, 60, V.[At]), N'bizformsubmit', F.[FormID], @Host + P.[Path],
    N'Form submitted ''' + F.[FormDisplayName] + N'''', @Marker, @ChannelID
FROM #Visits V
INNER JOIN @Pages P ON P.[PageNo] = V.[PageNo]
CROSS APPLY (SELECT CASE
    WHEN P.[Path] = N'/coffee-samples' AND V.[R4] % 2 = 0 THEN N'DancingGoatCoffeeSampleList'
    WHEN P.[Path] = N'/contacts' THEN N'DancingGoatContactUs'
    WHEN V.[Step] = 0 AND V.[R4] % 7 = 3 THEN N'DancingGoatSubscription'
    END AS [FormName]) X
INNER JOIN [CMS_Form] F ON F.[FormName] = X.[FormName]
WHERE V.[HasEmail] = 1 AND DATEADD(second, 60, V.[At]) <= @Now;
PRINT CONCAT(N'Inserted form submissions: ', @@ROWCOUNT);

-- Email clicks (contacts with an email): about 1 in 5 sessions starts from a link in one of the regular emails, a minute before the landing.
INSERT INTO [OM_Activity] ([ActivityContactID], [ActivityCreated], [ActivityType], [ActivityItemID], [ActivityValue], [ActivityTitle],
    [ActivityComment], [ActivityLanguageID], [ActivityChannelID])
SELECT V.[ContactID], DATEADD(second, -60, V.[At]), N'emailclick', E.[EmailConfigurationID], @Host + P.[Path],
    N'Clicked link in email ''' + E.[Title] + N'''', @Marker, (SELECT [ContentLanguageID] FROM [CMS_ContentLanguage] WHERE [ContentLanguageName] = N'en'),
    @EmailChannelID
FROM #Visits V
INNER JOIN @Pages P ON P.[PageNo] = V.[PageNo]
CROSS APPLY (
    SELECT [EmailConfigurationID], CASE WHEN [EmailConfigurationName] LIKE N'%[_]EmailBuilder%' THEN N'Dancing Goat Regular (Email Builder)'
        ELSE N'Dancing Goat Regular' END AS [Title],
        ROW_NUMBER() OVER (ORDER BY [EmailConfigurationID]) - 1 AS [RowNo], COUNT(*) OVER () AS [Total]
    FROM [EmailLibrary_EmailConfiguration]
    WHERE [EmailConfigurationPurpose] = N'Regular' AND [EmailConfigurationName] LIKE N'DancingGoatRegular%'
) E
WHERE V.[HasEmail] = 1 AND V.[Step] = 0 AND V.[R4] % 5 = 1 AND E.[RowNo] = V.[SessionNo] % E.[Total] AND @EmailChannelID IS NOT NULL;
PRINT CONCAT(N'Inserted email clicks: ', @@ROWCOUNT);

DROP TABLE #Visits;
DROP TABLE #Sessions;
DROP TABLE #Contacts;
DROP TABLE #Numbers;

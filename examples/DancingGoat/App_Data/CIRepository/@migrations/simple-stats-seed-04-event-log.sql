-- Simple Stats sample data (see README.md in this folder). Local DancingGoat database only; never run on a real project.
--
-- Seeds CMS_EventLog with past events for visual testing of the "Event log" report.
--
-- Copies existing (not seeded) events to the 120 days before the latest real event day:
-- uneven daily volume, a few days with no events, error spikes on some days,
-- system events (no user) and user events kept as in the copied rows.
-- Seeded rows are marked with EventMachineName = 'simple-stats-seed', so re-running replaces them.
-- Stays well under the "Event log size" setting (CMSLogSize), so the product does not trim the log.
--

SET NOCOUNT ON;

DECLARE @Marker nvarchar(100) = N'simple-stats-seed';

DELETE FROM [CMS_EventLog] WHERE [EventMachineName] = @Marker;

DECLARE @LogSize int = TRY_CAST((SELECT [KeyValue] FROM [CMS_SettingsKey] WHERE [KeyName] = N'CMSLogSize') AS int);
DECLARE @Existing int = (SELECT COUNT(*) FROM [CMS_EventLog]);
DECLARE @Anchor date = (SELECT CAST(MAX([EventTime]) AS date) FROM [CMS_EventLog]);

IF @Anchor IS NULL
BEGIN
    PRINT 'CMS_EventLog is empty; nothing to copy.';
    RETURN;
END;

-- Real events to copy from.
IF OBJECT_ID('tempdb..#Templates') IS NOT NULL DROP TABLE #Templates;
SELECT CAST([EventID] AS int) AS [EventID], [EventType], [Source], [EventCode], [UserID], [UserName], [IPAddress], [EventDescription], [EventUrl],
    [EventUserAgent], [EventUrlReferrer]
INTO #Templates
FROM [CMS_EventLog];

-- A new database has no errors to copy: add a few typical ones, so the error spikes show.
IF NOT EXISTS (SELECT 1 FROM #Templates WHERE [EventType] = N'E')
    INSERT INTO #Templates ([EventID], [EventType], [Source], [EventCode], [UserID], [UserName], [IPAddress], [EventDescription], [EventUrl],
        [EventUserAgent], [EventUrlReferrer])
    VALUES
        (-1, N'E', N'EmailEngine', N'SENDEMAIL', NULL, NULL, NULL, N'Unable to connect to the SMTP server localhost:1025.', NULL, NULL, NULL),
        (-2, N'E', N'Scheduler', N'RUNTASK', NULL, NULL, NULL, N'Task "Synchronize product feed" failed: The remote server returned an error: (503) Server Unavailable.', NULL, NULL, NULL),
        (-3, N'E', N'Application', N'EXCEPTION', NULL, NULL, N'127.0.0.1', N'System.NullReferenceException: Object reference not set to an instance of an object.', N'/store/coffees', NULL, NULL),
        (-4, N'E', N'Content', N'PUBLISH', NULL, NULL, NULL, N'Scheduled publishing of a content item failed: the item is locked by another user.', NULL, NULL, NULL);

-- Days 1..120 before the anchor, with a planned number of events per day.
IF OBJECT_ID('tempdb..#Days') IS NOT NULL DROP TABLE #Days;
WITH [N] AS (
    SELECT TOP (120) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [DaysBack]
    FROM sys.all_objects
)
SELECT
    DATEADD(day, -[DaysBack], @Anchor) AS [Day],
    [DaysBack],
    CASE
        -- A few days with no events.
        WHEN [DaysBack] IN (9, 10, 33, 61, 62, 63, 97) THEN 0
        -- Weekends are quieter.
        WHEN DATEPART(weekday, DATEADD(day, -[DaysBack], @Anchor)) IN (1, 7) THEN 3 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|3|', [DaysBack])))) % 8
        -- Busier recent weeks, quieter older ones.
        WHEN [DaysBack] <= 30 THEN 25 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|25|', [DaysBack])))) % 35
        ELSE 10 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|10|', [DaysBack])))) % 30
    END AS [EventCount],
    -- Error spikes (for example a failing integration).
    CASE WHEN [DaysBack] IN (4, 5, 22, 47, 86) THEN 15 + ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|15|', [DaysBack])))) % 20 ELSE 0 END AS [ErrorSpike]
INTO #Days
FROM [N];

INSERT INTO [CMS_EventLog]
    ([EventType], [EventTime], [Source], [EventCode], [UserID], [UserName], [IPAddress], [EventDescription], [EventUrl], [EventMachineName], [EventUserAgent], [EventUrlReferrer])
SELECT
    T.[EventType],
    DATEADD(second, ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|time|', D.[DaysBack], N'|', T.[EventID], N'|', T.[Copy])))) % 86400, CAST(D.[Day] AS datetime2)),
    T.[Source], T.[EventCode], T.[UserID], T.[UserName], T.[IPAddress], T.[EventDescription], T.[EventUrl],
    @Marker,
    T.[EventUserAgent], T.[EventUrlReferrer]
FROM #Days D
CROSS APPLY (
    SELECT TOP (D.[EventCount]) *, 0 AS [Copy] FROM #Templates ORDER BY HASHBYTES('MD5', CONCAT(N'SEED-EV|pick|', D.[DaysBack], N'|', [EventID]))
) T
UNION ALL
SELECT
    T.[EventType],
    DATEADD(second, ABS(CHECKSUM(HASHBYTES('MD5', CONCAT(N'SEED-EV|time|', D.[DaysBack], N'|', T.[EventID], N'|', T.[Copy])))) % 86400, CAST(D.[Day] AS datetime2)),
    T.[Source], T.[EventCode], T.[UserID], T.[UserName], T.[IPAddress], T.[EventDescription], T.[EventUrl],
    @Marker,
    T.[EventUserAgent], T.[EventUrlReferrer]
FROM #Days D
CROSS APPLY (
    -- Errors repeat, so pick with replacement from the error templates.
    SELECT TOP (D.[ErrorSpike]) E.*, R.[Copy]
    FROM #Templates E
    CROSS JOIN (SELECT TOP (10) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS [Copy] FROM sys.all_objects) R
    WHERE E.[EventType] = N'E'
    ORDER BY HASHBYTES('MD5', CONCAT(N'SEED-EV|error|', D.[DaysBack], N'|', E.[EventID], N'|', R.[Copy]))
) T;

DECLARE @Seeded int = (SELECT COUNT(*) FROM [CMS_EventLog] WHERE [EventMachineName] = @Marker);
PRINT CONCAT('Seeded ', @Seeded, ' events. Log now has ', @Existing + @Seeded, ' events (CMSLogSize = ', ISNULL(CAST(@LogSize AS nvarchar(20)), 'n/a'), ').');

IF @LogSize IS NOT NULL AND @Existing + @Seeded > @LogSize
    PRINT 'Warning: the log is over CMSLogSize, the product will delete the oldest events when the next event is logged.';

SELECT CAST([EventTime] AS date) AS [Day], [EventType], COUNT(*) AS [Events]
FROM [CMS_EventLog]
WHERE [EventMachineName] = @Marker AND [EventTime] >= DATEADD(day, -7, @Anchor)
GROUP BY CAST([EventTime] AS date), [EventType]
ORDER BY [Day], [EventType];

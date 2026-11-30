-- =============================================================================
-- SOP Lookup for the IT support agent (tool TOOL-IT-002-SOP-LOOKUP, stream 12_Tool_SopLookup).
-- Synthetic demo SOPs, no customer content. Run after 01_IT_Support_DDL.sql.
-- Re-runnable: creates the table and function if missing and reloads the demo SOPs below.
--
-- dbo.fn_IT_SopSearch(@query) returns up to 3 SOPs: an exact SOP ID first, then the SOPs whose
-- ID, equipment type or keywords contain the most whole words of the query (words of 3 letters or
-- more), so "laptop will not charge" finds SOP-IT-007. Replace this table with your own SOPs, or
-- swap the stream's SQL reader for a call to your SOP service; the tool contract stays the same.
-- IDs follow the tickets and work orders in 02_IT_Demo_Data.sql (SOP-IT-003, 005, 007, 009, 012).
-- =============================================================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('dbo.ITSop','U') IS NULL
CREATE TABLE dbo.ITSop (
    sop_id         NVARCHAR(50)   NOT NULL,
    title          NVARCHAR(200)  NOT NULL,
    revision       NVARCHAR(20)   NOT NULL,
    equipment_type NVARCHAR(100)  NULL,
    keywords       NVARCHAR(400)  NOT NULL,  -- words the search matches, space separated
    steps_json     NVARCHAR(MAX)  NOT NULL,  -- JSON array of steps, in the order they must be done
    warnings_json  NVARCHAR(MAX)  NULL,      -- JSON array of cautions
    owner_role     NVARCHAR(100)  NULL,
    updated_at     DATETIME2      NOT NULL CONSTRAINT DF_ITSop_updated DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_ITSop PRIMARY KEY (sop_id));
GO
CREATE OR ALTER FUNCTION dbo.fn_IT_SopSearch (@query NVARCHAR(400))
RETURNS TABLE AS RETURN
SELECT TOP (3) s.sop_id, s.title, s.revision, s.equipment_type, s.steps_json, s.warnings_json, s.owner_role,
       m.hits AS match_score
FROM dbo.ITSop s
CROSS APPLY (SELECT COUNT(*) AS hits
             FROM (SELECT DISTINCT LTRIM(RTRIM(value)) AS w
                   FROM STRING_SPLIT(REPLACE(REPLACE(REPLACE(ISNULL(@query, N''), N',', N' '), N';', N' '), N'.', N' '), N' ')) q
             WHERE LEN(q.w) >= 3
               AND CONCAT(N' ', s.sop_id, N' ', s.equipment_type, N' ', s.keywords, N' ') LIKE N'% ' + q.w + N' %') m
WHERE s.sop_id = LTRIM(RTRIM(@query)) OR m.hits > 0
ORDER BY CASE WHEN s.sop_id = LTRIM(RTRIM(@query)) THEN 0 ELSE 1 END, m.hits DESC, s.sop_id;
GO
DELETE FROM dbo.ITSop WHERE sop_id IN ('SOP-IT-003','SOP-IT-005','SOP-IT-007','SOP-IT-009','SOP-IT-012');
INSERT INTO dbo.ITSop (sop_id, title, revision, equipment_type, keywords, steps_json, warnings_json, owner_role) VALUES
 ('SOP-IT-003', 'Cannot connect to the office wireless network', '2', 'Laptop',
  'wireless wifi wi-fi network connect connection internet offline',
  '["Check wireless is switched on and flight mode is off","Forget the office network and connect again with your normal sign-in","Restart the laptop","Check another device connects in the same place","If only this laptop fails, raise a work order for the network adapter"]',
  '["Never share your password to get connected"]', 'Service desk'),
 ('SOP-IT-005', 'Laptop slow after an update', '3', 'Laptop',
  'slow slowly performance update updates startup freeze freezing disk full',
  '["Restart the laptop to finish the update","Check free disk space, at least 15 percent","Turn off startup apps that are not needed","Run the hardware check from the support menu","If still slow, raise a work order for a rebuild"]',
  '["Back up work files before a rebuild"]', 'Service desk'),
 ('SOP-IT-007', 'Laptop not charging or battery draining fast', '4', 'Laptop',
  'charge charging charger battery power drain drains draining light plug',
  '["Check the charger light and try another wall socket","Try a known good charger of the same rating","Run the battery health check from the support menu","Replace the charger if its output is below the rating","Replace the battery if its capacity is below 60 percent"]',
  '["Stop using a charger or battery that is swollen, hot or damaged"]', 'Service desk'),
 ('SOP-IT-009', 'Sticking or broken keyboard key', '1', 'Laptop',
  'keyboard key keys sticking stuck broken typing',
  '["Shut down the laptop","Clean around the key with compressed air","Check the key with the on-screen keyboard test","If it still sticks, raise a work order to replace the keyboard"]',
  '["Do not pry keys off: the clips break"]', 'Service desk'),
 ('SOP-IT-012', 'Docking station drops a monitor', '2', 'Docking station',
  'docking dock station monitor monitors screen display second flicker drops firmware',
  '["Check both monitor cables are seated at the dock and the monitor","Update the docking station firmware to the latest version","Update the laptop display driver","Test each monitor alone on the dock","If it still drops, swap the dock and raise a work order"]',
  '["Do not unplug the dock during a firmware update"]', 'Service desk');
PRINT 'IT SOPs loaded: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

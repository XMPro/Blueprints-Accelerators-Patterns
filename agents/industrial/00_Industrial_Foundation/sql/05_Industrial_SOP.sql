-- =============================================================================
-- SOP Lookup for the industrial agents (tool TOOL-IND-051-SOP-LOOKUP, stream 64_Tool_SopLookup).
-- Synthetic demo SOPs, no customer content. Run after 01_Industrial_Foundation_DDL.sql.
-- Re-runnable: creates the table and function if missing and reloads the demo SOPs below.
--
-- dbo.fn_Ind_SopSearch(@query) returns up to 3 SOPs: an exact SOP ID first, then the SOPs whose
-- ID, asset class, assets or keywords contain the most whole words of the query (words of 3 letters
-- or more), so "P-101 seal leak" finds SOP-MECH-014. Replace this table with your own SOPs, or swap
-- the stream's SQL reader for a call to your SOP service; the tool contract stays the same.
-- IDs follow the package examples: SOP-MECH-014 is the P-101 seal job (WO-50012, RUN-771, 11 steps,
-- step 5 shaft runout); SOP-OPS-021 matches procedure PR-P101-TRIP.
-- =============================================================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('dbo.IndSop','U') IS NULL
CREATE TABLE dbo.IndSop (
    sop_id        NVARCHAR(50)   NOT NULL,
    title         NVARCHAR(200)  NOT NULL,
    revision      NVARCHAR(20)   NOT NULL,
    asset_class   NVARCHAR(100)  NULL,
    assets        NVARCHAR(400)  NULL,      -- asset IDs it applies to, space separated
    keywords      NVARCHAR(400)  NOT NULL,  -- words the search matches, space separated
    steps_json    NVARCHAR(MAX)  NOT NULL,  -- JSON array of steps, in the order they must be done
    warnings_json NVARCHAR(MAX)  NULL,      -- JSON array of cautions
    owner_role    NVARCHAR(100)  NULL,
    updated_at    DATETIME2      NOT NULL CONSTRAINT DF_IndSop_updated DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_IndSop PRIMARY KEY (sop_id));
GO
CREATE OR ALTER FUNCTION dbo.fn_Ind_SopSearch (@query NVARCHAR(400))
RETURNS TABLE AS RETURN
SELECT TOP (3) s.sop_id, s.title, s.revision, s.asset_class, s.assets, s.steps_json, s.warnings_json, s.owner_role,
       m.hits AS match_score
FROM dbo.IndSop s
CROSS APPLY (SELECT COUNT(*) AS hits
             FROM (SELECT DISTINCT LTRIM(RTRIM(value)) AS w
                   FROM STRING_SPLIT(REPLACE(REPLACE(REPLACE(ISNULL(@query, N''), N',', N' '), N';', N' '), N'.', N' '), N' ')) q
             WHERE LEN(q.w) >= 3
               AND CONCAT(N' ', s.sop_id, N' ', s.asset_class, N' ', s.assets, N' ', s.keywords, N' ') LIKE N'% ' + q.w + N' %') m
WHERE s.sop_id = LTRIM(RTRIM(@query)) OR m.hits > 0
ORDER BY CASE WHEN s.sop_id = LTRIM(RTRIM(@query)) THEN 0 ELSE 1 END, m.hits DESC, s.sop_id;
GO
DELETE FROM dbo.IndSop WHERE sop_id IN ('SOP-MECH-014','SOP-OPS-021','SOP-OPS-030','SOP-OPS-042','SOP-SAF-003','SOP-ALM-010','SOP-PKG-007');
INSERT INTO dbo.IndSop (sop_id, title, revision, asset_class, assets, keywords, steps_json, warnings_json, owner_role) VALUES
 ('SOP-MECH-014', 'Centrifugal pump mechanical seal replacement', 'C', 'Centrifugal pump', 'P-101 P-101B CW-1',
  'pump seal mechanical leak leaking weeping replace replacement corrective maintenance',
  '["Confirm the work order and permit to work are approved and the spare pump is running","Isolate the pump: close suction and discharge valves, lock out the motor (SOP-SAF-003)","Drain and vent the casing to the closed drain, confirm zero pressure","Remove the coupling guard and coupling spacer","Check shaft runout with a dial gauge, limit 0.05 mm","Remove the old seal cartridge and inspect the sleeve and gland faces","Fit the new seal cartridge, set the setting clips, torque the gland nuts evenly","Refit the coupling spacer and check alignment, limit 0.05 mm","Remove the setting clips, refit the coupling guard","Remove isolation, fill and vent the pump, check for leaks at the seal","Start the pump, check seal leakage, vibration and bearing temperature for 30 minutes"]',
  '["Hot and pressurised fluid: confirm zero pressure before opening","Do not start the pump with the seal setting clips fitted"]', 'Maintenance technician'),
 ('SOP-OPS-021', 'Feed pump trip response: start spare pump', '3', 'Centrifugal pump', 'P-101 P-101B',
  'pump trip tripped stopped spare standby start feed flow low',
  '["Confirm the trip on the panel and note the first-out alarm","Open the P-101B suction valve fully","Start P-101B and open the discharge valve slowly","Confirm feed flow is back above the low alarm","Make P-101 safe and raise a work order for the trip cause"]',
  '["Do not restart the tripped pump until the trip cause is known"]', 'Control room operator'),
 ('SOP-OPS-030', 'Fired heater high tube metal temperature response', '5', 'Fired heater', 'H-301',
  'heater fired tube metal temperature TMT high hot burner firing',
  '["Confirm the high TMT on two indications","Reduce firing in steps of 5 percent and watch the outlet temperature","Check the pass flows are balanced, raise the low pass","Look through the peep doors for flame impingement","If TMT stays above the trip margin for 15 minutes, call the shift supervisor and prepare to cut feed"]',
  '["Never bypass the TMT trip","Keep the outlet temperature above the minimum for the downstream unit"]', 'Control room operator'),
 ('SOP-OPS-042', 'Column level loop oscillation and flooding check', '2', 'Distillation column', 'C-401 LIC-401 TIC-406',
  'column level loop oscillation oscillating flooding stiction valve control tuning',
  '["Put LIC-401 in manual at the current output","Watch the level for 10 minutes: steady in manual points to the loop, not the process","Stroke the valve in 2 percent steps to check for stiction","Check the differential pressure across the column for flooding","Return the loop to auto only when the level is steady, then raise a work order for the valve or tuning"]',
  '["Keep the level between 20 and 80 percent while in manual"]', 'Control room operator'),
 ('SOP-SAF-003', 'Isolation and lockout for mechanical work', '7', NULL, NULL,
  'isolation isolate lockout lock tagout permit safe energy mechanical work',
  '["Check the permit to work covers the job and the isolation list","Stop the equipment and confirm it is stopped","Lock out every energy source on the isolation list and fit your personal lock","Prove zero energy: try to start, check pressure and voltage","Sign the isolation certificate before work starts","Remove locks only when the work is complete and the area is clear"]',
  '["Every person working fits their own lock"]', 'Permit authority'),
 ('SOP-ALM-010', 'Alarm flood response', '1', NULL, 'U100',
  'alarm flood alarms many standing shelving root cause first-out operator',
  '["Acknowledge and silence, do not clear","Find the first-out alarm and the asset it belongs to","Deal with safety alarms first, then the first-out cause","Shelve only nuisance alarms on the approved list, with a reason","Record the flood start, first-out alarm and cause in the shift log"]',
  '["Never shelve a safety alarm"]', 'Control room operator'),
 ('SOP-PKG-007', 'Capper torque out of limit', '4', 'Capper', 'CAP-1 L1',
  'capper cap torque limit quality line packaging stop adjust',
  '["Stop the line at the capper and hold the last 30 minutes of product","Check the cap torque on 5 samples","Adjust the capper head torque setting and run 20 test caps","Release the held product only after quality checks it","Record the setting change and the samples in the line log"]',
  '["Lock out the capper before reaching into the heads"]', 'Line operator');
PRINT 'Industrial SOPs loaded: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

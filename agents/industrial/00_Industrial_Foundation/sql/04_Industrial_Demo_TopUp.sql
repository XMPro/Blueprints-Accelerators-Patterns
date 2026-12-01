-- =============================================================================
-- Run 09: demo top-up for the industrial foundation (site DEMO, synthetic, no customer data).
-- Fills the tables the shipped synthetic data leaves empty (L07) and re-dates the rows read by the
-- 24-hour views (L26), so every one of the 59 tool streams has something to answer.
-- Safe to run again: it deletes its own rows (ids below) and re-inserts them relative to now.
-- Run after 01_Industrial_Foundation_DDL.sql and 02_Industrial_Synthetic_Data.sql.
-- =============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;   -- IndActionRequest has a filtered index; sqlcmd defaults this off

-- Tag Trend Summary (vw_Ind_TagTrendSummary, last 24 h): hourly stats for two tags, 24 hours back from now.
DELETE FROM dbo.IndTagHourly WHERE tag_id IN ('FI-101.PV', 'TI-301.PV');
;WITH h AS (SELECT TOP (24) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n FROM sys.all_objects)
INSERT INTO dbo.IndTagHourly (tag_id, hour_start, min_value, max_value, avg_value, samples)
SELECT 'FI-101.PV', DATEADD(HOUR, -n, DATEADD(MINUTE, -DATEPART(MINUTE, SYSUTCDATETIME()), SYSUTCDATETIME())),
       118 - (n % 3), 126 + (n % 4), 122 - (n % 2) * 0.5, 60 FROM h
UNION ALL
SELECT 'TI-301.PV', DATEADD(HOUR, -n, DATEADD(MINUTE, -DATEPART(MINUTE, SYSUTCDATETIME()), SYSUTCDATETIME())),
       412 + (n % 5), 431 + (n % 3), 421 + (n % 4) * 0.5, 60 FROM h;

-- Quality Lookup (by lot or order): LOT-24117 on MO-8812 failed fill weight, which is why the lot is on hold.
DELETE FROM dbo.IndQualityResult WHERE result_id IN ('QR-24117-1', 'QR-24117-2', 'QR-24110-1');
INSERT INTO dbo.IndQualityResult (result_id, lot_id, order_id, characteristic, value, result, defect_class, inspected_at, inspector) VALUES
 ('QR-24117-1', 'LOT-24117', 'MO-8812', 'Fill weight', 506.2, 'Fail', 'Overfill above USL 505 g', DATEADD(MINUTE, -45, SYSUTCDATETIME()), 'qc.inspector'),
 ('QR-24117-2', 'LOT-24117', 'MO-8812', 'Cap torque', 2.1, 'Pass', NULL, DATEADD(MINUTE, -40, SYSUTCDATETIME()), 'qc.inspector'),
 ('QR-24110-1', 'LOT-24110', 'MO-8830', 'Fill weight', 1001.4, 'Pass', NULL, DATEADD(HOUR, -20, SYSUTCDATETIME()), 'qc.inspector');

-- Genealogy Lookup (by child): LOT-24117 was made from a preform lot and a cap lot.
DELETE FROM dbo.IndGenealogy WHERE child_id = 'LOT-24117';
INSERT INTO dbo.IndGenealogy (child_id, parent_id, relation, record_complete, missing_records) VALUES
 ('LOT-24117', 'RM-PREF-881', 'Consumed', 1, NULL),
 ('LOT-24117', 'RM-CAP-552', 'Consumed', 0, 'Supplier certificate of analysis');

-- Warranty Lookup (by product or build lot): one field claim traced back to a build lot.
DELETE FROM dbo.IndWarranty WHERE claim_id = 'WC-3301';
INSERT INTO dbo.IndWarranty (claim_id, serial_id, product, failure, claimed_at, build_lot) VALUES
 ('WC-3301', 'SN-0042871', 'M-2205', 'Cap leaks after transport', DATEADD(DAY, -3, SYSUTCDATETIME()), 'LOT-24117');

-- Safety Observation Lookup (by area): one open observation in U100.
DELETE FROM dbo.IndSafetyObservation WHERE observation_id = 'SO-771';
INSERT INTO dbo.IndSafetyObservation (observation_id, area, description, hazard, reported_by, reported_at, status) VALUES
 ('SO-771', 'U100', 'Oil on the walkway next to P-101 seal', 'Slip', 'operator.a', DATEADD(HOUR, -2, SYSUTCDATETIME()), 'Open');

-- Energy Lookup (last 24 h): the shipped two hours for EM-UT-AC1, re-dated to now.
DELETE FROM dbo.IndEnergyHour WHERE meter_id = 'EM-UT-AC1';
INSERT INTO dbo.IndEnergyHour (meter_id, hour_start, consumption, production_qty, baseline_per_unit, demand_kw) VALUES
 ('EM-UT-AC1', DATEADD(HOUR, -2, SYSUTCDATETIME()), 852, 6000, 0.118, 860),
 ('EM-UT-AC1', DATEADD(HOUR, -1, SYSUTCDATETIME()), 852, 6000, 0.118, 855);

-- Rounds Lookup (due in the last 24 h): the shipped seal pot reading, due again five minutes ago.
UPDATE dbo.IndRound SET due_at = DATEADD(MINUTE, -5, SYSUTCDATETIME()), taken_at = NULL WHERE reading_id = 'RR-1';

-- Action Status Lookup: one request waiting for the scheduler, as the dispatcher's propose-reschedule would leave it.
DELETE FROM dbo.IndActionRequest WHERE entry_id = 'DEMO-ACT-0001';
INSERT INTO dbo.IndActionRequest (entry_id, team_id, agent_id, action_name, parameters_json, headline, status, approver_role, received_at, updated_at) VALUES
 ('DEMO-ACT-0001', 'XMPRO-IND-DISP-TEAM-001', 'IND-DISP-AGENT-001', 'propose-reschedule',
  '{"line_id":"L1","order_sequence":"MO-8830,MO-8812","reason":"LOT-24117 on quality hold"}',
  'L1: run MO-8830 next while LOT-24117 is on hold', 'PENDING_APPROVAL', 'Scheduler',
  DATEADD(MINUTE, -10, SYSUTCDATETIME()), DATEADD(MINUTE, -10, SYSUTCDATETIME()));

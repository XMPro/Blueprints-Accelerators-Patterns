-- =============================================================================
-- Synthetic demo data for the IT Support Agent (site DEMO). Labeled synthetic: no customer data,
-- no real people or companies. Run after 01_IT_Support_DDL.sql. Times are relative to now.
-- Re-runnable: it deletes its own demo rows (usernames user.alpha, user.beta, user.gamma, user.delta,
-- user.noequip) and inserts them again. Rows with other ids are not touched.
--
-- Worked example: INC-10422, laptop LT-3321 will not charge (see EXAMPLE.md), SOP-IT-007.
-- Keys to try in the lookup tools:
--   Ticket Lookup            INC-10422 (waiting for the reporter, question unanswered), INC-10300 (closed)
--   Equipment Lookup         user.alpha (laptop and docking station), user.noequip (no equipment)
--   Ticket History Lookup    user.alpha or LT-3321 (several tickets in 90 days), user.delta (none)
-- =============================================================================
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;
GO

DELETE FROM dbo.ITWorkOrder     WHERE ticket_id IN (SELECT ticket_id FROM dbo.ITTicket WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip'));
DELETE FROM dbo.ITTicketMessage WHERE ticket_id IN (SELECT ticket_id FROM dbo.ITTicket WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip'));
DELETE FROM dbo.ITTechnicianCard WHERE ticket_id IN (SELECT ticket_id FROM dbo.ITTicket WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip'));
DELETE FROM dbo.ITTicket        WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip');
DELETE FROM dbo.ITEquipment     WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip');
DELETE FROM dbo.ITUser          WHERE username IN ('user.alpha','user.beta','user.gamma','user.delta','user.noequip');
GO

INSERT INTO dbo.ITUser (username, display_name) VALUES
 ('user.alpha',   'Alex Alpha (synthetic)'),
 ('user.beta',    'Blake Beta (synthetic)'),
 ('user.gamma',   'Casey Gamma (synthetic)'),
 ('user.delta',   'Drew Delta (synthetic)'),
 ('user.noequip', 'Eli Noequip (synthetic)');

INSERT INTO dbo.ITEquipment (equipment_id, username, type, model, assigned_at) VALUES
 ('LT-3321', 'user.alpha', 'Laptop',          'Demo Laptop 14',   DATEADD(DAY, -400, SYSUTCDATETIME())),
 ('DK-1187', 'user.alpha', 'Docking station', 'Demo Dock USB-C',  DATEADD(DAY, -400, SYSUTCDATETIME())),
 ('LT-3355', 'user.beta',  'Laptop',          'Demo Laptop 16',   DATEADD(DAY, -250, SYSUTCDATETIME())),
 ('MN-2042', 'user.beta',  'Monitor',         'Demo Monitor 27',  DATEADD(DAY, -250, SYSUTCDATETIME())),
 ('LT-3402', 'user.gamma', 'Laptop',          'Demo Laptop 14',   DATEADD(DAY, -120, SYSUTCDATETIME())),
 ('PH-5510', 'user.delta', 'Phone',           'Demo Handset 5',   DATEADD(DAY, -60,  SYSUTCDATETIME()));

INSERT INTO dbo.ITTicket (ticket_id, username, message, ticket_status, sop_id, waiting_since, resolution_summary, created_at, updated_at, closed_at) VALUES
 ('INC-10422', 'user.alpha', 'My laptop will not charge. The light stays off when I plug it in.', 'Waiting for reporter', 'SOP-IT-007',
    DATEADD(HOUR, -5, SYSUTCDATETIME()), NULL, DATEADD(HOUR, -7, SYSUTCDATETIME()), DATEADD(HOUR, -5, SYSUTCDATETIME()), NULL),
 ('INC-10388', 'user.alpha', 'The docking station drops the second monitor every few minutes.', 'Waiting on work order', 'SOP-IT-012',
    NULL, NULL, DATEADD(DAY, -12, SYSUTCDATETIME()), DATEADD(DAY, -11, SYSUTCDATETIME()), NULL),
 ('INC-10300', 'user.alpha', 'Cannot connect to the office wireless network.', 'Closed', 'SOP-IT-003',
    NULL, 'Wireless profile re-created, connection verified by the reporter.', DATEADD(DAY, -40, SYSUTCDATETIME()), DATEADD(DAY, -39, SYSUTCDATETIME()), DATEADD(DAY, -39, SYSUTCDATETIME())),
 ('INC-10150', 'user.alpha', 'Laptop is very slow after the last update.', 'Closed', 'SOP-IT-005',
    NULL, 'Startup items reduced and disk space freed.', DATEADD(DAY, -75, SYSUTCDATETIME()), DATEADD(DAY, -74, SYSUTCDATETIME()), DATEADD(DAY, -74, SYSUTCDATETIME())),
 ('INC-9800',  'user.alpha', 'Keyboard has a sticking key (older than the 90 day history window).', 'Closed', 'SOP-IT-009',
    NULL, 'Keyboard replaced.', DATEADD(DAY, -150, SYSUTCDATETIME()), DATEADD(DAY, -149, SYSUTCDATETIME()), DATEADD(DAY, -149, SYSUTCDATETIME())),
 ('INC-10401', 'user.beta',  'Battery drains in about an hour.', 'Waiting on work order', 'SOP-IT-007',
    NULL, NULL, DATEADD(DAY, -9, SYSUTCDATETIME()), DATEADD(DAY, -8, SYSUTCDATETIME()), NULL),
 ('INC-10415', 'user.beta',  'Monitor flickers when the laptop wakes up.', 'New', NULL,
    NULL, NULL, DATEADD(DAY, -2, SYSUTCDATETIME()), NULL, NULL),
 ('INC-10410', 'user.gamma', 'Laptop will not charge, same as other reports this month.', 'Closed', 'SOP-IT-007',
    NULL, 'Charger replaced.', DATEADD(DAY, -5, SYSUTCDATETIME()), DATEADD(DAY, -3, SYSUTCDATETIME()), DATEADD(DAY, -3, SYSUTCDATETIME())),
 ('INC-10430', 'user.noequip', 'I would like a second monitor.', 'New', NULL,
    NULL, NULL, DATEADD(HOUR, -3, SYSUTCDATETIME()), NULL, NULL);

INSERT INTO dbo.ITTicketMessage (message_id, ticket_id, direction, message, headline, is_question, created_at, created_by) VALUES
 ('MSG-10422-1', 'INC-10422', 'ToReporter',   'Which charger are you using, the one that came with the laptop or a different one? The model number is on the label.', 'Charger model needed', 1, DATEADD(HOUR, -5, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT'),
 ('MSG-10388-1', 'INC-10388', 'ToReporter',   'Please send the docking station firmware version from the About screen.', 'Firmware version', 1, DATEADD(DAY, -12, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT'),
 ('MSG-10388-2', 'INC-10388', 'FromReporter', 'Firmware is 4.2.1.', NULL, 0, DATEADD(DAY, -11, SYSUTCDATETIME()), 'user.alpha'),
 ('MSG-10388-3', 'INC-10388', 'ToReporter',   'Thanks, a technician will update the firmware. Work order created.', 'Work order created', 0, DATEADD(DAY, -11, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT'),
 ('MSG-10300-1', 'INC-10300', 'ToReporter',   'I re-created the wireless profile. Can you confirm it connects now?', 'Please confirm', 1, DATEADD(DAY, -40, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT'),
 ('MSG-10300-2', 'INC-10300', 'FromReporter', 'Connected, thank you.', NULL, 0, DATEADD(DAY, -39, SYSUTCDATETIME()), 'user.alpha'),
 ('MSG-10401-1', 'INC-10401', 'ToReporter',   'A technician will run a battery health check. Work order created.', 'Work order created', 0, DATEADD(DAY, -8, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT'),
 ('MSG-10410-1', 'INC-10410', 'ToReporter',   'The charger looks faulty, a work order has been created to replace it.', 'Work order created', 0, DATEADD(DAY, -5, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT');

INSERT INTO dbo.ITWorkOrder (work_order_id, ticket_id, equipment_id, priority, sop_id, title, description, wo_status, completed_notes, created_at, created_by, updated_at) VALUES
 ('WO-5001', 'INC-10388', 'DK-1187', 'Medium', 'SOP-IT-012', 'Update docking station firmware', 'Firmware 4.2.1 to latest, retest dual monitors.', 'In progress', NULL, DATEADD(DAY, -11, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT', DATEADD(DAY, -2, SYSUTCDATETIME())),
 ('WO-5002', 'INC-10401', 'LT-3355', 'Medium', 'SOP-IT-007', 'Battery health check', 'Run battery diagnostics, replace if capacity below 60 percent.', 'Open', NULL, DATEADD(DAY, -8, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT', NULL),
 ('WO-5003', 'INC-10410', 'LT-3402', 'Medium', 'SOP-IT-007', 'Replace laptop charger', 'Charger output below rating.', 'Completed', 'Charger replaced and tested, laptop charging normally.', DATEADD(DAY, -5, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT', DATEADD(DAY, -3, SYSUTCDATETIME())),
 ('WO-5004', 'INC-10150', 'LT-3321', 'Low', 'SOP-IT-005', 'Clean up startup items', 'Reduce startup load and free disk space.', 'Completed', 'Done.', DATEADD(DAY, -75, SYSUTCDATETIME()), 'IT-SUPPORT-AGENT', DATEADD(DAY, -74, SYSUTCDATETIME()));
GO

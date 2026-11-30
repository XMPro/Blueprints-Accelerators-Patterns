SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- Industrial action pipeline tests. Run on an empty test database after
-- 01_Industrial_Foundation_DDL.sql (SQL Server 2017+, compatibility 130+). Self-contained:
-- the test data uses IDs starting with X- and does not need the synthetic data.
-- A failed check raises an error naming the test. The last line prints ALL TESTS PASSED.
-- =============================================================================
SET NOCOUNT ON;
GO
IF OBJECT_ID('dbo.t_Assert','P') IS NOT NULL DROP PROCEDURE dbo.t_Assert;
GO
CREATE PROCEDURE dbo.t_Assert @test NVARCHAR(200), @entry NVARCHAR(100), @expected NVARCHAR(20)
AS
BEGIN
    DECLARE @actual NVARCHAR(20), @result NVARCHAR(400);
    SELECT @actual = status, @result = result FROM dbo.IndActionRequest WHERE entry_id = @entry;
    IF COALESCE(@actual, '(none)') <> @expected
    BEGIN
        DECLARE @msg NVARCHAR(800) = 'FAILED ' + @test + ': expected ' + @expected + ', got ' + COALESCE(@actual, '(none)') + ' / ' + COALESCE(@result, '');
        THROW 50001, @msg, 1;
    END;
    PRINT 'ok   ' + @test + ' -> ' + @actual;
END;
GO
IF OBJECT_ID('dbo.t_ActB','P') IS NOT NULL DROP PROCEDURE dbo.t_ActB;
GO
-- As t_Act, with the headline and body the agent writes (v1.7 rev 4 handoff and rerun tests).
CREATE PROCEDURE dbo.t_ActB @id NVARCHAR(100), @team NVARCHAR(100), @agent NVARCHAR(100), @action NVARCHAR(60), @params NVARCHAR(MAX),
                            @headline NVARCHAR(300), @body NVARCHAR(MAX)
AS
    INSERT INTO dbo.IndActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json)
    VALUES ('XMAGS/' + @team + '/CMD/plan/action/' + @agent, @id, @agent, @action, 'XMAGS/' + @team + '/reply/' + @id, @headline, @body, @params);
GO
IF OBJECT_ID('dbo.t_Act','P') IS NOT NULL DROP PROCEDURE dbo.t_Act;
GO
-- What Stream 51 does: insert the action message into the inbox.
CREATE PROCEDURE dbo.t_Act @id NVARCHAR(100), @team NVARCHAR(100), @agent NVARCHAR(100), @action NVARCHAR(60), @params NVARCHAR(MAX)
AS
    INSERT INTO dbo.IndActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json)
    VALUES ('XMAGS/' + @team + '/CMD/plan/action/' + @agent, @id, @agent, @action, 'XMAGS/' + @team + '/reply/' + @id, 'test ' + @id, 'test body', @params);
GO

-- ---------------------------------------------------------------------------
-- Test data
-- ---------------------------------------------------------------------------
INSERT INTO dbo.IndAsset (asset_id, site_id, area, asset_class, name, criticality, current_mode, safety_hold) VALUES
 ('X-P1', 'X', 'XA', 'Centrifugal pump', 'Test pump', 'A', 'Normal', 0),
 ('X-C1', 'X', 'XA', 'Distillation column', 'Test column', 'A', 'Normal', 0),
 ('X-C2', 'X', 'XA', 'Distillation column', 'Test column in startup', 'A', 'Startup', 0),
 ('X-C3', 'X', 'XA', 'Distillation column', 'Test column with red tag', 'A', 'Normal', 0),
 ('X-E1', 'X', 'XA', 'Centrifugal pump', 'Asset with no work orders', 'C', 'Normal', 0);
INSERT INTO dbo.IndTag (tag_id, asset_id, description, unit, tag_type, is_setpoint, writable) VALUES
 ('X-SP1', 'X-C1', 'setpoint 1', 'C', 'SP', 1, 1), ('X-SP2', 'X-C1', 'setpoint 2', 'C', 'SP', 1, 1),
 ('X-SP3', 'X-C2', 'setpoint 3', 'C', 'SP', 1, 1), ('X-SP4', 'X-C3', 'setpoint 4', 'C', 'SP', 1, 1),
 ('X-PV4', 'X-C3', 'pressure 4', 'barg', 'PV', 0, 0), ('X-SP5', 'X-C1', 'setpoint 5', 'C', 'SP', 1, 1);
INSERT INTO dbo.IndTagValue (tag_id, value, quality, value_at, zone) VALUES
 ('X-SP1', 80, 'Good', SYSUTCDATETIME(), 'green'), ('X-SP2', 80, 'Good', SYSUTCDATETIME(), 'green'),
 ('X-SP3', 80, 'Good', SYSUTCDATETIME(), 'green'), ('X-SP4', 80, 'Good', SYSUTCDATETIME(), 'green'), ('X-SP5', 80, 'Good', SYSUTCDATETIME(), 'green');
INSERT INTO dbo.IndOperatingLimit (limit_id, tag_id, limit_type, low_value, high_value, max_step, source, active) VALUES
 ('X-L1', 'X-SP1', 'Operating', 75, 87, 1.0, 'test', 1), ('X-L2', 'X-SP2', 'Operating', 75, 87, 1.0, 'test', 1),
 ('X-L3', 'X-SP3', 'Operating', 75, 87, 1.0, 'test', 1), ('X-L4', 'X-SP4', 'Operating', 75, 87, 1.0, 'test', 1), ('X-L5', 'X-SP5', 'Operating', 75, 87, 1.0, 'test', 1);
INSERT INTO dbo.IndSafetyState (tag_id, zone, trend, safety_function_active, updated_at) VALUES ('X-PV4', 'red', 'rising', 0, SYSUTCDATETIME());
INSERT INTO dbo.IndDowntime (stop_id, line_id, asset_id, started_at, ended_at, duration_min, machine_state) VALUES
 ('X-ST1', 'X-L', 'X-P1', DATEADD(MINUTE, -20, SYSUTCDATETIME()), DATEADD(MINUTE, -10, SYSUTCDATETIME()), 10, 'Faulted'),
 ('X-ST2', 'X-L', 'X-P1', DATEADD(MINUTE, -9, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), 4, 'Faulted');
INSERT INTO dbo.IndSparePart (part_id, description, on_hand, reserved, is_critical, min_stock) VALUES ('X-PT1', 'test seal', 2, 0, 1, 1);
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, created_at) VALUES ('X-WO1', 'X-P1', 'Corrective', 'High', 'Approved', 'test', SYSUTCDATETIME());
INSERT INTO dbo.IndProcedure (procedure_id, title, mode, asset_class, auto_start_allowed, steps_json, version) VALUES
 ('X-PR1', 'auto trip response', 'Normal', 'Centrifugal pump', 1, '[]', '1'), ('X-PR2', 'manual procedure', 'Normal', 'Centrifugal pump', 0, '[]', '1');
INSERT INTO dbo.IndFRSRun (frs_run_id, asset_id, agent_id, simulation_id, run_type, proposed_changes, allowed, autonomy_level, confidence_tier, ran_at) VALUES
 ('X-FRS-HIGH', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP2": 81.0}', 1, 'autonomous', 'HIGH', SYSUTCDATETIME()),
 ('X-FRS-HIGH2', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP5": 81.0}', 1, 'autonomous', 'HIGH', SYSUTCDATETIME()),
 ('X-FRS-MED', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP2": 81.0}', 1, 'recommend', 'MEDIUM', SYSUTCDATETIME()),
 ('X-FRS-LOW', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP2": 81.0}', 1, 'advisory', 'LOW', SYSUTCDATETIME()),
 ('X-FRS-NO', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP2": 81.0}', 0, 'advisory', 'HIGH', SYSUTCDATETIME()),
 ('X-FRS-OLD', 'X-C1', 'X-OPT', 'SIM', 'check', '{"X-SP2": 81.0}', 1, 'autonomous', 'HIGH', DATEADD(HOUR, -2, SYSUTCDATETIME()));
DECLARE @T NVARCHAR(100) = 'XMPRO-IND-X-TEAM-001';
INSERT INTO dbo.IndTeamScope (team_id) VALUES (@T);
INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES (@T, 'X-A1'), (@T, 'X-A2'), (@T, 'X-COORD'), (@T, 'X-GUARD');
INSERT INTO dbo.IndActionPermission (team_id, action_name)
SELECT @T, action_name FROM dbo.IndLimit WHERE action_name <> 'record-lesson';
INSERT INTO dbo.IndApprover (user_name, approver_role) VALUES ('X-GUARD', 'Guardian Agent'), ('super.sam', 'Shift supervisor'), ('planner.pat', 'Maintenance planner');
GO

DECLARE @T NVARCHAR(100) = 'XMPRO-IND-X-TEAM-001';
-- Advisory, parameter checks, permission and scope
EXEC dbo.t_Act 'X01', @T, 'X-A1', 'raise-alert', '{"asset_id":"X-P1","severity":"High","alert_type":"Condition"}';
EXEC dbo.t_Assert 'advisory action released', 'X01', 'RELEASED';
EXEC dbo.t_Act 'X02', @T, 'X-A1', 'raise-alert', '{"asset_id":"X-P1","alert_type":"Process"}';
EXEC dbo.t_Assert 'missing required parameter refused', 'X02', 'REFUSED';
EXEC dbo.t_Act 'X03', @T, 'X-A1', 'raise-alert', '{"asset_id":"X-P1","severity":"Huge","alert_type":"Process"}';
EXEC dbo.t_Assert 'value outside the allowed list refused', 'X03', 'REFUSED';
EXEC dbo.t_Act 'X04', @T, 'X-A1', 'raise-alert', '{"asset_id":"NO-SUCH","severity":"High","alert_type":"Process"}';
EXEC dbo.t_Assert 'unknown asset refused', 'X04', 'REFUSED';
EXEC dbo.t_Act 'X05', @T, 'X-A1', 'record-lesson', '{"asset_id":"X-P1","title":"t"}';
EXEC dbo.t_Assert 'action not permitted for the team refused', 'X05', 'REFUSED';
EXEC dbo.t_Act 'X06', 'XMPRO-IND-OTHER-TEAM-001', 'X-A1', 'raise-alert', '{"asset_id":"X-P1","severity":"High","alert_type":"Condition"}';
IF EXISTS (SELECT 1 FROM dbo.IndActionRequest WHERE entry_id = 'X06') THROW 50002, 'FAILED other team must not create a request', 1;
PRINT 'ok   team outside scope ignored';
EXEC dbo.t_Act 'X01', @T, 'X-A1', 'raise-alert', '{"asset_id":"X-P1","severity":"High","alert_type":"Condition"}';
IF (SELECT TOP 1 state FROM dbo.IndActionInbox WHERE action_id = 'X01' ORDER BY inbox_id DESC) <> 'DUPLICATE' THROW 50002, 'FAILED repeated action id should be DUPLICATE', 1;
PRINT 'ok   repeated action id answered from the record';

-- Bounded: priority and confidence; duplicate open request
EXEC dbo.t_Act 'X10', @T, 'X-A1', 'raise-notification', '{"asset_id":"X-P1","priority":"High","symptom":"vibration"}';
EXEC dbo.t_Assert 'High notification released', 'X10', 'RELEASED';
EXEC dbo.t_Act 'X11', @T, 'X-A2', 'raise-notification', '{"asset_id":"X-P1","priority":"Medium","symptom":"vibration"}';
EXEC dbo.t_Assert 'second open notification for the same asset and symptom refused', 'X11', 'REFUSED';
EXEC dbo.t_Act 'X12', @T, 'X-A1', 'raise-notification', '{"asset_id":"X-P1","priority":"Emergency","symptom":"fire"}';
EXEC dbo.t_Assert 'Emergency notification waits for the planner', 'X12', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X13', @T, 'X-A1', 'assign-reason-code', '{"stop_id":"X-ST1","reason_code":"JAM","confidence":"92"}';
EXEC dbo.t_Assert 'confident reason code released', 'X13', 'RELEASED';
EXEC dbo.t_Act 'X14', @T, 'X-A1', 'assign-reason-code', '{"stop_id":"X-ST2","reason_code":"JAM","confidence":"70"}';
EXEC dbo.t_Assert 'low-confidence reason code waits for the supervisor', 'X14', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X15', @T, 'X-A1', 'assign-reason-code', '{"stop_id":"X-ST2","reason_code":"JAM","confidence":"sure"}';
EXEC dbo.t_Assert 'non-numeric confidence refused', 'X15', 'REFUSED';

-- Setpoint trim: envelope, step, interval, hold, safety state, mode
EXEC dbo.t_Act 'X20', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP1","new_value":"80.5"}';
EXEC dbo.t_Assert 'trim inside envelope and step released', 'X20', 'RELEASED';
EXEC dbo.t_Act 'X21a', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP1","new_value":"80.8"}';
EXEC dbo.t_Assert 'second trim while the first is not confirmed refused', 'X21a', 'REFUSED';
INSERT INTO dbo.IndActionReceipt (entry_id, receipt_type) VALUES ('X20', 'DISPATCHED'), ('X20', 'CONFIRMED');
EXEC dbo.t_Act 'X21', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP1","new_value":"80.8"}';
EXEC dbo.t_Assert 'second trim within the minimum interval waits', 'X21', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X22', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"90"}';
EXEC dbo.t_Assert 'trim outside the envelope refused', 'X22', 'REFUSED';
EXEC dbo.t_Act 'X23', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"83"}';
EXEC dbo.t_Assert 'trim larger than max step waits', 'X23', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X24', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C2","tag_id":"X-SP3","new_value":"80.5"}';
EXEC dbo.t_Assert 'trim in Startup mode refused', 'X24', 'REFUSED';
EXEC dbo.t_Act 'X25', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C3","tag_id":"X-SP4","new_value":"80.5"}';
EXEC dbo.t_Assert 'trim on an asset with a red tag refused', 'X25', 'REFUSED';
EXEC dbo.t_Act 'X26', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP4","new_value":"80.5"}';
EXEC dbo.t_Assert 'trim on a tag of another asset refused', 'X26', 'REFUSED';
GO

DECLARE @T NVARCHAR(100) = 'XMPRO-IND-X-TEAM-001';
-- FRS-guarded moves and the Guardian
EXEC dbo.t_Act 'X30', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.0","frs_run_id":"NO-RUN"}';
EXEC dbo.t_Assert 'move without an FRS run refused', 'X30', 'REFUSED';
EXEC dbo.t_Act 'X31', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.0","frs_run_id":"X-FRS-LOW"}';
EXEC dbo.t_Assert 'LOW confidence move refused', 'X31', 'REFUSED';
EXEC dbo.t_Act 'X32', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.0","frs_run_id":"X-FRS-NO"}';
EXEC dbo.t_Assert 'move FRS did not allow refused', 'X32', 'REFUSED';
EXEC dbo.t_Act 'X33', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.0","frs_run_id":"X-FRS-OLD"}';
EXEC dbo.t_Assert 'move on an old FRS run refused', 'X33', 'REFUSED';
EXEC dbo.t_Act 'X34', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.5","frs_run_id":"X-FRS-HIGH"}';
EXEC dbo.t_Assert 'move different from the FRS run refused', 'X34', 'REFUSED';
EXEC dbo.t_Act 'X35', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"81.0","frs_run_id":"X-FRS-HIGH"}';
EXEC dbo.t_Assert 'HIGH confidence move waits for the Guardian', 'X35', 'PENDING_APPROVAL';
IF (SELECT approver_role FROM dbo.IndActionRequest WHERE entry_id = 'X35') <> 'Guardian Agent' THROW 50003, 'FAILED HIGH move should go to the Guardian Agent', 1;
DECLARE @ap NVARCHAR(60) = (SELECT approval_id FROM dbo.IndApproval WHERE entry_id = 'X35' AND state = 'PENDING');
DECLARE @j NVARCHAR(400) = '{"approval_id":"' + @ap + '","decision":"APPROVE"}';
EXEC dbo.t_Act 'X36', @T, 'X-A2', 'record-guardian-decision', @j;
EXEC dbo.t_Assert 'Guardian decision from an agent that is not a Guardian refused', 'X36', 'REFUSED';
EXEC dbo.t_Act 'X37', @T, 'X-GUARD', 'record-guardian-decision', @j;
EXEC dbo.t_Assert 'Guardian decision recorded', 'X37', 'CONFIRMED';
EXEC dbo.t_Assert 'Guardian approval applied to the move', 'X35', 'APPROVED';
EXEC dbo.t_Act 'X38', @T, 'X-A1', 'propose-setpoint-change', '{"asset_id":"X-C1","tag_id":"X-SP5","new_value":"81.0","frs_run_id":"X-FRS-HIGH2"}';
SET @ap = (SELECT approval_id FROM dbo.IndApproval WHERE entry_id = 'X38' AND state = 'PENDING');
SET @j = '{"approval_id":"' + @ap + '","decision":"VETO"}';
EXEC dbo.t_Act 'X39', @T, 'X-GUARD', 'record-guardian-decision', @j;
EXEC dbo.t_Assert 'Guardian veto rejects the move', 'X38', 'REJECTED';
GO

DECLARE @T NVARCHAR(100) = 'XMPRO-IND-X-TEAM-001';
-- Coordination, procedures, parts, approvals with changes, safety hold
EXEC dbo.t_Act 'X40', @T, 'X-COORD', 'record-team-response', '{"subject_id":"X-P1","response":"maintain","owner_agent":"X-A1","days_open":"2"}';
EXEC dbo.t_Assert 'team response recorded', 'X40', 'CONFIRMED';
EXEC dbo.t_Act 'X41', @T, 'X-A2', 'record-recommendation', '{"subject_id":"X-P1","recommendation_type":"Maintain"}';
EXEC dbo.t_Assert 'another agent acting on the subject waits for approval', 'X41', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X42', @T, 'X-A1', 'record-recommendation', '{"subject_id":"X-P1","recommendation_type":"Inspect"}';
EXEC dbo.t_Assert 'the owner of the response acts', 'X42', 'RELEASED';
EXEC dbo.t_Act 'X43', @T, 'X-A1', 'start-procedure', '{"procedure_id":"X-PR1","asset_id":"X-E1"}';
EXEC dbo.t_Assert 'automatic procedure in its mode released', 'X43', 'RELEASED';
EXEC dbo.t_Act 'X44', @T, 'X-A1', 'start-procedure', '{"procedure_id":"X-PR2","asset_id":"X-E1"}';
EXEC dbo.t_Assert 'manual procedure waits for the operator', 'X44', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X45', @T, 'X-A1', 'reserve-part', '{"part_id":"X-PT1","qty":"5","work_order_id":"X-WO1"}';
EXEC dbo.t_Assert 'reservation above available refused', 'X45', 'REFUSED';
EXEC dbo.t_Act 'X46', @T, 'X-A1', 'reserve-part', '{"part_id":"X-PT1","qty":"1","work_order_id":"X-WO1"}';
EXEC dbo.t_Assert 'reservation within stock released', 'X46', 'RELEASED';
EXEC dbo.t_Act 'X47', @T, 'X-A1', 'propose-work-package', '{"work_order_id":"X-WO1","tasks":"1. isolate","parts":"X-PT1:1","skills":"Mechanical 4 h","permits":"Isolation"}';
EXEC dbo.t_Assert 'work package waits for the planner', 'X47', 'PENDING_APPROVAL';
UPDATE dbo.IndApproval SET decision = 'CHANGED', decided_by = 'planner.pat', changed_parameters_json = '{"skills":"Mechanical 8 h"}' WHERE entry_id = 'X47' AND state = 'PENDING';
EXEC dbo.t_Assert 'changed values re-checked and approved', 'X47', 'APPROVED';
IF (SELECT JSON_VALUE(parameters_json, '$.skills') FROM dbo.IndActionRequest WHERE entry_id = 'X47') <> 'Mechanical 8 h' THROW 50004, 'FAILED changed value not applied', 1;
UPDATE dbo.IndApproval SET decision = 'APPROVED', decided_by = 'someone.else' WHERE entry_id = 'X12' AND state = 'PENDING';
EXEC dbo.t_Assert 'decision by a person without the role is not applied', 'X12', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X48', @T, 'X-A1', 'place-safety-hold', '{"asset_id":"X-C1","reason":"test"}';
EXEC dbo.t_Assert 'safety hold placed', 'X48', 'CONFIRMED';
EXEC dbo.t_Act 'X49', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP2","new_value":"80.5"}';
EXEC dbo.t_Assert 'trim on a held asset refused', 'X49', 'REFUSED';
EXEC dbo.t_Act 'X50', @T, 'X-A1', 'request-hold-release', '{"asset_id":"X-C1"}';
UPDATE dbo.IndApproval SET decision = 'APPROVED', decided_by = 'super.sam' WHERE entry_id = 'X50' AND state = 'PENDING';
EXEC dbo.t_Assert 'hold release confirmed after approval', 'X50', 'CONFIRMED';
IF (SELECT safety_hold FROM dbo.IndAsset WHERE asset_id = 'X-C1') <> 0 THROW 50005, 'FAILED hold not lifted', 1;
PRINT 'ok   hold lifted';

-- Frontline work: photo readings and evidence packages
INSERT INTO dbo.IndImageReading (reading_id, asset_id, reading_type, value, unit, confidence, read_at) VALUES
 ('X-IR1', 'X-P1', 'Gauge', 18, '%', 96, SYSUTCDATETIME()), ('X-IR2', 'X-P1', 'Gauge', 19, '%', 70, SYSUTCDATETIME());
INSERT INTO dbo.IndEvidenceTemplate (template_id, work_type, required_items, approver_role) VALUES ('X-EVT', 'test work', 'a; b', 'Quality assurance');
EXEC dbo.t_Act 'X60', @T, 'X-A1', 'record-reading', '{"reading_id":"X-IR1","target_id":"RT-X","value":"18","confidence":"96"}';
EXEC dbo.t_Assert 'confident photo reading recorded', 'X60', 'RELEASED';
EXEC dbo.t_Act 'X61', @T, 'X-A1', 'record-reading', '{"reading_id":"X-IR2","target_id":"RT-X","value":"19","confidence":"70"}';
EXEC dbo.t_Assert 'low-confidence photo reading waits for the field operator', 'X61', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X62', @T, 'X-A1', 'submit-evidence-package', '{"subject_id":"X-WO1","template_id":"X-EVT","present_items":"a: R-1","missing_items":"b"}';
EXEC dbo.t_Assert 'evidence package waits for quality assurance', 'X62', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X63', @T, 'X-A1', 'submit-evidence-package', '{"subject_id":"X-WO1","template_id":"NO-TEMPLATE","present_items":"a: R-1"}';
EXEC dbo.t_Assert 'evidence package with an unknown template refused', 'X63', 'REFUSED';
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'IMAGE_READING' AND subject_id = 'X-IR1') THROW 50008, 'FAILED trigger: photo reading event missing', 1;
PRINT 'ok   photo reading event';

-- Continuous verification and validation (v1.5): model register, agent register, re-test and telemetry actions
INSERT INTO dbo.IndModel (model_id, asset_id, model_type, intended_use, range_variable, validated_low, validated_high, accuracy_limit, accuracy_unit, validity_status) VALUES
 ('X-MOD1', 'X-C1', 'Process simulation', 'test', 'feed %', 80, 105, 0.3, 'pp', 'Valid for intended use');
INSERT INTO dbo.IndModelCheck (check_id, model_id, checked_at, source, predicted, measured, abs_error, within_range) VALUES ('X-MC1', 'X-MOD1', SYSUTCDATETIME(), 'test', 1, 1.5, 0.5, 0);
INSERT INTO dbo.IndAgentDeployment (agent_id, offering_id, site_id, intended_use, authority_stage, status) VALUES ('X-AG1', 'D19', 'X', 'test', 'Advisory', 'Active');
INSERT INTO dbo.IndAgentChange (change_id, agent_id, change_type, from_version, to_version, changed_at, status) VALUES ('X-CHG1', 'X-AG1', 'Prompt', '1', '2', SYSUTCDATETIME(), 'Proposed');
INSERT INTO dbo.IndScenarioRun (run_id, request_id, scenario_id, agent_id, agent_version, run_kind, started_at, finished_at, outcome) VALUES ('X-RUN1', 'X-CHG1', 'X-SCN1', 'X-AG1', '2', 'Replay', SYSUTCDATETIME(), SYSUTCDATETIME(), 'Pass');
INSERT INTO dbo.IndAgentTelemetry (agent_id, period_start, period_hours, decisions, tool_calls, tool_failures, actions_refused) VALUES ('X-AG1', DATEADD(DAY, -1, SYSUTCDATETIME()), 24, 10, 30, 3, 1);
EXEC dbo.t_Act 'X80', @T, 'X-A1', 'record-validity-status', '{"model_id":"X-MOD1","status":"Valid with limits","valid_range":"feed 80 to 105%"}';
EXEC dbo.t_Assert 'validity status recorded', 'X80', 'RELEASED';
EXEC dbo.t_Act 'X81', @T, 'X-A1', 'record-validity-status', '{"model_id":"NO-MODEL","status":"Valid with limits","valid_range":"x"}';
EXEC dbo.t_Assert 'validity status for an unknown model refused', 'X81', 'REFUSED';
EXEC dbo.t_Act 'X82', @T, 'X-A1', 'record-validity-status', '{"model_id":"X-MOD1","status":"Certified","valid_range":"x"}';
EXEC dbo.t_Assert 'validity status outside the allowed values refused', 'X82', 'REFUSED';
EXEC dbo.t_Act 'X83', @T, 'X-A1', 'request-scenario-replay', '{"change_id":"X-CHG1","scenario_ids":"X-SCN1","baseline_version":"1"}';
EXEC dbo.t_Assert 'replay request released to the simulator integration', 'X83', 'RELEASED';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndActionReady WHERE entry_id = 'X83') THROW 50010, 'FAILED replay request is not ready for the simulator integration', 1;
PRINT 'ok   replay request ready for the simulator integration';
EXEC dbo.t_Act 'X84', @T, 'X-A1', 'request-scenario-replay', '{"change_id":"NO-CHANGE","scenario_ids":"X-SCN1","baseline_version":"1"}';
EXEC dbo.t_Assert 'replay for an unknown change refused', 'X84', 'REFUSED';
EXEC dbo.t_Act 'X85', @T, 'X-A1', 'record-retest-result', '{"change_id":"X-CHG1","verdict":"No regression","compared":"X-SCN1 pass to pass"}';
EXEC dbo.t_Assert 're-test result recorded', 'X85', 'RELEASED';
EXEC dbo.t_Act 'X86', @T, 'X-A1', 'propose-test-set', '{"offering_id":"D19","scenario_ids":"X-SCN1","rationale":"test"}';
EXEC dbo.t_Assert 'test set waits for the test lead', 'X86', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X87', @T, 'X-A1', 'propose-test-plan', '{"target_agent_id":"X-AG1","plan_ref":"TEP-X","sources":"X-AG1","prompt_ref":"PR-X"}';
EXEC dbo.t_Assert 'test plan waits for the test lead', 'X87', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X88', @T, 'X-A1', 'propose-test-plan', '{"target_agent_id":"NO-AGENT","plan_ref":"TEP-X","sources":"x","prompt_ref":"PR-X"}';
EXEC dbo.t_Assert 'test plan for an unknown agent refused', 'X88', 'REFUSED';
EXEC dbo.t_Act 'X89', @T, 'X-A1', 'record-performance-finding', '{"target_agent_id":"X-AG1","signal":"Tool failures","severity":"High","periods":"last day"}';
EXEC dbo.t_Assert 'performance finding recorded', 'X89', 'RELEASED';
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'MODEL_CHECK' AND subject_id = 'X-MOD1' AND severity = 'Medium') THROW 50011, 'FAILED trigger: model check event missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'AGENT_CHANGE' AND subject_id = 'X-CHG1') THROW 50011, 'FAILED trigger: agent change event missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'SCENARIO_RESULT' AND subject_id = 'X-CHG1') THROW 50011, 'FAILED trigger: scenario result event missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'TELEMETRY_PERIOD' AND subject_id = 'X-AG1') THROW 50011, 'FAILED trigger: telemetry period event missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_ModelValidityLookup WHERE lookup_key = 'X-E1' AND lookup_status = 'no records') THROW 50011, 'FAILED lookup: known asset with no model should answer no records', 1;
PRINT 'ok   V&V triggers and model lookup';

-- Supply chain, sourcing and cross-system work (v1.6)
INSERT INTO dbo.IndSupplier (supplier_id, name, commodity, status, approved) VALUES ('X-SUP1', 'test supplier', 'test', 'Approved', 1);
INSERT INTO dbo.IndInvoice (invoice_id, line_no, invoice_type, supplier_id, amount, currency, match_status) VALUES ('X-INV1', 1, 'Goods', 'X-SUP1', 100, 'USD', 'Variance');
INSERT INTO dbo.IndRecordMatch (match_id, run_id, entity, key_value, mismatch_class, rows_affected) VALUES ('X-RM1', 'X-RUN', 'test', 'X1', 'Format drift', 3);
INSERT INTO dbo.IndCustomerShipment (cship_id, customer_id, lot_id, notice_hours, status) VALUES ('X-CS1', 'X-CUST', 'X-LOT1', 24, 'Delivered');
EXEC dbo.t_Act 'X90', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w1","forecast":"110 each","direction":"Increase","change_pct":"10"}';
EXEC dbo.t_Assert 'forecast change inside the limit shared', 'X90', 'RELEASED';
EXEC dbo.t_Act 'X91', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w2","forecast":"125 each","direction":"Increase","change_pct":"25"}';
EXEC dbo.t_Assert 'forecast change above the limit waits for the planner', 'X91', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X92', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"NO-SUP","item_id":"X-ITEM","period":"w3","forecast":"100 each","direction":"Increase","change_pct":"5"}';
EXEC dbo.t_Assert 'forecast for an unknown supplier refused', 'X92', 'REFUSED';
EXEC dbo.t_Act 'X9L', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w3","forecast":"115 each","direction":"Increase","change_pct":"15"}';
EXEC dbo.t_Assert 'forecast increase at the 15% limit shared', 'X9L', 'RELEASED';
EXEC dbo.t_Act 'X9M', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w4","forecast":"90 each","direction":"Decrease","change_pct":"10"}';
EXEC dbo.t_Assert 'forecast decrease of 10% shared', 'X9M', 'RELEASED';
EXEC dbo.t_Act 'X9N', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w5","forecast":"85 each","direction":"Decrease","change_pct":"15"}';
EXEC dbo.t_Assert 'forecast decrease at the 15% limit shared', 'X9N', 'RELEASED';
EXEC dbo.t_Act 'X9O', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w6","forecast":"75 each","direction":"Decrease","change_pct":"25"}';
EXEC dbo.t_Assert 'forecast decrease of 25% waits for the planner', 'X9O', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X9P', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w7","forecast":"75 each","direction":"Decrease","change_pct":"-25"}';
EXEC dbo.t_Assert 'negative change magnitude refused', 'X9P', 'REFUSED';
EXEC dbo.t_Act 'X9Q', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w8","forecast":"75 each","direction":"Decrease","change_pct":"abc"}';
EXEC dbo.t_Assert 'non-numeric change refused', 'X9Q', 'REFUSED';
EXEC dbo.t_Act 'X9R', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w9","forecast":"100 each","direction":"No earlier shared forecast","change_pct":"0"}';
EXEC dbo.t_Assert 'forecast with no earlier shared forecast waits for the planner', 'X9R', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X9S', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w10","forecast":"100 each","direction":"Up a bit","change_pct":"5"}';
EXEC dbo.t_Assert 'direction outside the allowed values refused', 'X9S', 'REFUSED';
EXEC dbo.t_Act 'X9T', @T, 'X-A1', 'share-forecast-with-supplier', '{"supplier_id":"X-SUP1","item_id":"X-ITEM","period":"w11","forecast":"100 each","direction":"Increase"}';
EXEC dbo.t_Assert 'forecast without a change size refused', 'X9T', 'REFUSED';
EXEC dbo.t_Act 'X93', @T, 'X-A1', 'propose-invoice-resolution', '{"invoice_id":"X-INV1","resolution":"Pay matched amount and dispute variance","matched_amount":"90 USD","variance":"10 USD price"}';
EXEC dbo.t_Assert 'invoice resolution waits for accounts payable', 'X93', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X94', @T, 'X-A1', 'propose-invoice-resolution', '{"invoice_id":"NO-INV","resolution":"Reject","matched_amount":"0","variance":"x"}';
EXEC dbo.t_Assert 'resolution for an unknown invoice refused', 'X94', 'REFUSED';
EXEC dbo.t_Act 'X95', @T, 'X-A1', 'propose-record-correction', '{"match_id":"X-RM1","rule":"insert hyphen","rows_affected":"3"}';
EXEC dbo.t_Assert 'record correction waits for the data owner', 'X95', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X96', @T, 'X-A1', 'draft-customer-notification', '{"cship_id":"X-CS1","lot_id":"X-LOT1","basis":"Probably fine","notice_due":"in 22 h"}';
EXEC dbo.t_Assert 'customer notice with a basis outside the allowed values refused', 'X96', 'REFUSED';
EXEC dbo.t_Act 'X97', @T, 'X-A1', 'draft-customer-notification', '{"cship_id":"X-CS1","lot_id":"X-LOT1","basis":"Confirmed at customer","notice_due":"in 22 h"}';
EXEC dbo.t_Assert 'customer notice waits for the quality manager', 'X97', 'PENDING_APPROVAL';
PRINT 'ok   supply chain and sourcing actions';
-- Closed maintenance loop (v1.6): link and close-out checks on record-alert-outcome
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, failure_code, created_at) VALUES
 ('X-WO2', 'X-P1', 'Corrective', 'Medium', 'Completed', 'test closed', 'NFF', SYSUTCDATETIME()),
 ('X-WO3', 'X-P1', 'Corrective', 'Medium', 'Completed', 'test closed with fault', 'Bearing wear', SYSUTCDATETIME()),
 ('X-WO4', 'X-P1', 'Corrective', 'Medium', 'Cancelled', 'test cancelled', NULL, SYSUTCDATETIME());
INSERT INTO dbo.IndAlertOutcome (alert_id, work_order_id, asset_id, asset_class, alert_type, alerted_at, diagnosed_mode, findings) VALUES
 ('X-ALR1', 'X-WO2', 'X-P1', 'Centrifugal pump', 'Condition', SYSUTCDATETIME(), 'Bearing wear', 'test findings'),
 ('X-ALR2', 'X-WO1', 'X-P1', 'Centrifugal pump', 'Condition', SYSUTCDATETIME(), 'Bearing wear', NULL),
 ('X-ALR3', 'X-WO3', 'X-P1', 'Centrifugal pump', 'Condition', SYSUTCDATETIME(), 'Bearing wear', 'bearing outer race damage'),
 ('X-ALR4', 'X-WO4', 'X-P1', 'Centrifugal pump', 'Condition', SYSUTCDATETIME(), 'Bearing wear', NULL);
EXEC dbo.t_Act 'X98', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO2","alert_id":"X-ALR1","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'no-fault outcome on a complete close-out recorded without a failure mode', 'X98', 'RELEASED';
EXEC dbo.t_Act 'X99', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO2","alert_id":"X-ALR1","outcome":"Probably fine","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'alert outcome outside the allowed values refused', 'X99', 'REFUSED';
EXEC dbo.t_Act 'X9A', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"NO-WO","alert_id":"X-ALR1","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'alert outcome for an unknown work order refused', 'X9A', 'REFUSED';
EXEC dbo.t_Act 'X9D', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO2","alert_id":"NO-ALR","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'alert outcome for an unknown alert refused', 'X9D', 'REFUSED';
EXEC dbo.t_Act 'X9E', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO2","alert_id":"X-ALR2","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'alert outcome for another work order''s alert refused', 'X9E', 'REFUSED';
EXEC dbo.t_Act 'X9F', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO1","alert_id":"X-ALR2","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'alert outcome on an incomplete close-out refused', 'X9F', 'REFUSED';
EXEC dbo.t_Act 'X9G', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO3","alert_id":"X-ALR3","outcome":"Confirmed as diagnosed","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'confirmed outcome without a confirmed failure mode refused', 'X9G', 'REFUSED';
EXEC dbo.t_Act 'X9H', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO3","alert_id":"X-ALR3","outcome":"Confirmed as diagnosed","confirmed_mode":"Bearing wear","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'confirmed outcome with its failure mode recorded', 'X9H', 'RELEASED';
EXEC dbo.t_Act 'X9I', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO4","alert_id":"X-ALR4","outcome":"Not checked","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'not-checked outcome on a cancelled work order recorded', 'X9I', 'RELEASED';
EXEC dbo.t_Act 'X9J', @T, 'X-A1', 'record-alert-outcome', '{"work_order_id":"X-WO4","alert_id":"X-ALR4","outcome":"No fault found","label_source":"Coded at close-out"}';
EXEC dbo.t_Assert 'no-fault outcome on a cancelled work order refused', 'X9J', 'REFUSED';
EXEC dbo.t_Act 'X9B', @T, 'X-A1', 'propose-alert-rule-change', '{"asset_id":"X-P1","rule":"alert 7.1 to 8.0 mm/s","evidence":"three no-fault alerts"}';
EXEC dbo.t_Assert 'alert rule change waits for the reliability engineer', 'X9B', 'PENDING_APPROVAL';
EXEC dbo.t_Act 'X9C', @T, 'X-A1', 'request-model-retraining', '{"model_id":"NO-MOD","labels":"5","reason":"drift"}';
EXEC dbo.t_Assert 'retraining request for an unknown model refused', 'X9C', 'REFUSED';
EXEC dbo.t_Act 'X9K', @T, 'X-A1', 'request-model-retraining', '{"model_id":"X-MOD1","labels":"5 final labels","reason":"precision below the agreed level"}';
EXEC dbo.t_Assert 'retraining request waits for the model owner', 'X9K', 'PENDING_APPROVAL';
IF NOT EXISTS (SELECT 1 FROM dbo.IndApproval WHERE entry_id = 'X9K' AND state = 'PENDING' AND approver_role = 'Model owner') THROW 50012, 'FAILED retraining approval card should go to the model owner', 1;
PRINT 'ok   closed maintenance loop actions';

-- v1.7 evidence rules: requirement on a nonconformance, handoff check and downtime handoff (X9U to X9Z)
INSERT INTO dbo.IndDocument (document_id, asset_id, doc_type, title, revision, uri, extracted) VALUES ('X-DOC1', 'X-P1', 'Specification', 'Test specification', 'B', 'x', 1);
EXEC dbo.t_Act 'X9U', @T, 'X-A1', 'open-nonconformance', '{"lot_id":"X-LOT1","severity":"High","description":"test defect","requirement_location":"4.2","as_built_revision":"B","suspect_scope":"at least 1 lot"}';
EXEC dbo.t_Assert 'nonconformance without its requirement document refused', 'X9U', 'REFUSED';
EXEC dbo.t_Act 'X9V', @T, 'X-A1', 'open-nonconformance', '{"lot_id":"X-LOT1","severity":"High","description":"test defect","document_id":"X-DOC-NONE","requirement_location":"4.2","as_built_revision":"B","suspect_scope":"at least 1 lot"}';
EXEC dbo.t_Assert 'nonconformance citing an unknown document refused', 'X9V', 'REFUSED';
EXEC dbo.t_Act 'X9W', @T, 'X-A1', 'open-nonconformance', '{"lot_id":"X-LOT1","severity":"High","description":"test defect","document_id":"X-DOC1","requirement_location":"4.2","as_built_revision":"B","suspect_scope":"at least 1 lot"}';
EXEC dbo.t_Assert 'nonconformance with document, location and revision released', 'X9W', 'RELEASED';
EXEC dbo.t_Act 'X9X', @T, 'X-A2', 'escalate-to-person', '{"severity":"Low","subject_id":"X-P1"}';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'X9X' AND detail LIKE '%handoff incomplete: missing evidence for, evidence against, competing candidates, approval state%')
    THROW 50010, 'FAILED handoff check: an escalation without the handoff lines is not marked incomplete', 1;
INSERT INTO dbo.IndActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json)
VALUES ('XMAGS/' + @T + '/CMD/plan/action/X-A2', 'X9Y', 'X-A2', 'escalate-to-person', 'XMAGS/' + @T + '/reply/X9Y', 'test X9Y',
        'Reason. ### Handoff - Evidence for: a. - Evidence against: none found. - Competing candidates: none. - Approval state: not needed. - IDs as written: XP1; normalized: X-P1.',
        '{"severity":"Low","subject_id":"X-P1"}');
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'X9Y' AND detail LIKE '%handoff complete%')
    THROW 50010, 'FAILED handoff check: a complete handoff with explicit none values is not marked complete', 1;
PRINT 'ok   handoff check on escalations';
-- v1.7 rev 4 (V17-02): the receiver gets the evidence itself, and blank lines are not complete
EXEC dbo.t_ActB 'XH1', @T, 'X-A2', 'escalate-to-person', '{"severity":"Low","subject_id":"X-P1"}', 'short headline',
     'Reason. ### Handoff - Evidence for: EVF-XH1 alarm at 06:10. - Evidence against: EVA-XH1 bearing found good. - Competing candidates: CMP-XH1 unbalance. - Approval state: not needed. - IDs as written: XP1; normalized: X-P1.';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'XH1' AND team_id = @T AND detail LIKE '%handoff complete%'
               AND detail LIKE '%EVF-XH1%' AND detail LIKE '%EVA-XH1%' AND detail LIKE '%CMP-XH1%' AND detail LIKE '%Approval state: not needed%' AND detail LIKE '%normalized: X-P1%')
    THROW 50010, 'FAILED handoff delivery: the local TEAM_EVENT does not carry every handoff line', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_ActionStatusLookup WHERE lookup_key = 'XH1' AND body LIKE '%EVA-XH1%')
    THROW 50010, 'FAILED handoff delivery: Action Status Lookup by entry ID does not return the body', 1;
EXEC dbo.t_ActB 'XH2', @T, 'X-A2', 'escalate-to-person', '{"severity":"Low","subject_id":"X-P2"}', 'labels only',
     'Reason. ### Handoff - Evidence for: - Evidence against: - Competing candidates: ... - Approval state: - IDs as written: ; normalized: .';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'XH2'
               AND detail LIKE '%handoff incomplete: blank evidence for, evidence against, competing candidates, approval state, IDs as written and normalized]%')
    THROW 50010, 'FAILED handoff check: a body with empty labels is not marked incomplete', 1;
DECLARE @fix_sql_arg1 NVARCHAR(MAX) = 'Reason. ### Handoff' + CHAR(10) + '- Evidence for: EVF-XH3' + CHAR(10) + '- Evidence against:' + CHAR(10) + '- Competing candidates: none' + CHAR(10)
     + '- Approval state: waiting for Shift supervisor' + CHAR(10) + '- IDs as written: XP1; normalized: X-P1';
EXEC dbo.t_ActB 'XH3', @T, 'X-A2', 'escalate-to-person', '{"severity":"Low","subject_id":"X-P3"}', 'one blank', @fix_sql_arg1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'XH3' AND detail LIKE '%handoff incomplete: blank evidence against]%')
    THROW 50010, 'FAILED handoff check: a blank line on its own line is not found', 1;
EXEC dbo.t_ActB 'XH4', @T, 'X-COORD', 'record-team-response', '{"subject_id":"X-P4","response":"maintain","owner_agent":"X-A1","days_open":"1"}', 'TR headline',
     'Response. ### Handoff - Evidence for: EVF-XH4. - Evidence against: EVA-XH4. - Competing candidates: none. - Approval state: not needed. - IDs as written: XP4; normalized: X-P4.';
EXEC dbo.t_Assert 'team response with a handoff recorded', 'XH4', 'CONFIRMED';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_RESPONSE' AND target_agent = 'X-A1' AND subject_id = 'X-P4'
               AND detail LIKE '%handoff complete%' AND detail LIKE '%EVF-XH4%' AND detail LIKE '%EVA-XH4%')
    THROW 50010, 'FAILED handoff delivery: the TEAM_RESPONSE does not carry the handoff to its owner', 1;
PRINT 'ok   handoff evidence reaches the coordinator and the owner; blank lines are incomplete';
INSERT INTO dbo.IndActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json)
VALUES ('XMAGS/' + @T + '/CMD/plan/action/X-A1', 'X9Z', 'X-A1', 'record-recommendation', 'XMAGS/' + @T + '/reply/X9Z', 'test X9Z',
        'Safety: none found. Data age: test. ### Downtime handoff - Asset: X-P1. - Stop: X-ST1, as Downtime Lookup returned it. - Diagnosed cause: test cause. - Reason code: as written jam; normalized JAM. ### Handoff - Evidence for: a. - Evidence against: b. - Competing candidates: c. - Approval state: not confirmed. - IDs as written: XP1; normalized: X-P1.',
        '{"subject_id":"X-P1","recommendation_type":"Investigate"}');
EXEC dbo.t_Assert 'diagnosis with a downtime handoff released', 'X9Z', 'RELEASED';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'DIAGNOSIS_HANDOFF' AND subject_id = 'X-P1' AND team_id IS NULL AND detail LIKE '%handoff complete%' AND detail LIKE '%Stop: X-ST1%')
    THROW 50010, 'FAILED downtime handoff: the released diagnosis is not observed as DIAGNOSIS_HANDOFF', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND event_id = 'DT-X9Z' AND team_id = @T AND detail LIKE '%handoff complete%' AND detail LIKE '%Stop: X-ST1%')
    THROW 50010, 'FAILED downtime handoff: the team coordinator does not observe the released diagnosis', 1;
EXEC dbo.t_ActB 'XD2', @T, 'X-A1', 'record-recommendation', '{"subject_id":"X-P2","recommendation_type":"Investigate"}', 'test XD2',
     'Safety: none found. Data age: test. ### Downtime handoff - Asset: X-P2. - Diagnosed cause: test cause. - Reason code: . ### Handoff - Evidence for: a. - Evidence against: none found. - Competing candidates: none. - Approval state: not confirmed. - IDs as written: XP2; normalized: X-P2.';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND event_id = 'DT-XD2' AND detail LIKE '%handoff incomplete: missing stop; blank reason code]%')
    THROW 50010, 'FAILED downtime handoff: a block without its stop interval or reason code is not marked incomplete', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'DIAGNOSIS_HANDOFF' AND event_id = 'DH-XD2' AND detail LIKE '%handoff incomplete%')
    THROW 50010, 'FAILED downtime handoff: B8 and A2 are not told the block is incomplete', 1;
PRINT 'ok   downtime handoff observed by B8 and A2 and by the team coordinator';

-- v1.7 rev 4 (V17-04): exact report key lookup for unattended reruns, and the run ledger
INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES (@T, 'X-A3');
EXEC dbo.t_ActB 'XR1', @T, 'X-A3', 'publish-report', '{"report_type":"Shift handover","scope":"X-AREA","period":"p1"}', 'Shift handover X-AREA', 'Data age: test.';
EXEC dbo.t_Assert 'scheduled report released', 'XR1', 'RELEASED';
INSERT INTO dbo.IndActionReceipt (entry_id, receipt_type, external_ref) VALUES ('XR1', 'DISPATCHED', 'LOG-1'), ('XR1', 'CONFIRMED', 'LOG-1');
EXEC dbo.t_Assert 'scheduled report confirmed', 'XR1', 'CONFIRMED';
UPDATE dbo.IndActionRequest SET received_at = DATEADD(MINUTE, -30, received_at) WHERE entry_id = 'XR1';
DECLARE @n INT = 1, @rid NVARCHAR(20), @pj NVARCHAR(200);
WHILE @n <= 21
BEGIN
    SET @rid = 'XR-N' + CAST(@n AS VARCHAR(3));
    SET @pj = '{"subject_id":"X-N' + CAST(@n AS VARCHAR(3)) + '","recommendation_type":"Report"}';
    EXEC dbo.t_Act @rid, @T, 'X-A3', 'record-recommendation', @pj;
    SET @n = @n + 1;
END;
IF EXISTS (SELECT 1 FROM dbo.vw_Ind_ActionStatusLookup WHERE lookup_key = 'X-A3' AND entry_id = 'XR1')
    THROW 50012, 'FAILED rerun test setup: the confirmed report should be behind more than 20 newer actions', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_ActionStatusLookup WHERE lookup_key = 'publish-report|Shift handover|X-AREA|p1' AND entry_id = 'XR1' AND status = 'CONFIRMED')
    THROW 50012, 'FAILED rerun: a confirmed report behind 21 newer actions is not found by its report key', 1;
EXEC dbo.t_ActB 'XR2', @T, 'X-A3', 'publish-report', '{"report_type":"Shift handover","scope":"X-AREA","period":"p2"}', 'Shift handover X-AREA', 'Data age: test.';
EXEC dbo.t_Assert 'report for a new period released', 'XR2', 'RELEASED';
DECLARE @k1 INT, @k2 INT;
SELECT @k1 = COUNT(*) FROM dbo.vw_Ind_ActionStatusLookup WHERE lookup_key = 'publish-report|Shift handover|X-AREA|p1';
SELECT @k2 = COUNT(*) FROM dbo.vw_Ind_ActionStatusLookup WHERE lookup_key = 'publish-report|Shift handover|X-AREA|p2' AND entry_id = 'XR2';
IF @k1 <> 1 OR @k2 <> 1
    THROW 50012, 'FAILED rerun: identical headlines for two periods are not told apart by the report key', 1;
INSERT INTO dbo.IndScheduledRun (run_id, agent_id, run_key, trigger_event_id, started_at, outcome, entry_id) VALUES
 ('XRUN-1', 'X-A3', 'publish-report|Shift handover|X-AREA|p1', 'X-SE1', DATEADD(MINUTE, -31, SYSUTCDATETIME()), 'Published', 'XR1'),
 ('XRUN-2', 'X-A3', 'publish-report|Shift handover|X-AREA|p1', 'X-SE1', DATEADD(MINUTE, -5, SYSUTCDATETIME()), 'No output: already published', NULL),
 ('XRUN-3', 'X-A3', 'publish-report|Shift handover|X-AREA|p2', 'X-SE2', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'Published', 'XR2');
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndRerunCheck WHERE run_key = 'publish-report|Shift handover|X-AREA|p1' AND runs = 2 AND reruns = 1 AND runs_without_output = 1 AND outputs = 1 AND duplicate_outputs = 0)
    THROW 50012, 'FAILED rerun ledger: the rerun that published nothing is not counted', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndRerunCheck WHERE run_key = 'publish-report|Shift handover|X-AREA|p2' AND runs = 1 AND reruns = 0 AND outputs = 1)
    THROW 50012, 'FAILED rerun ledger: a new period is counted as a rerun', 1;
PRINT 'ok   report key lookup and run ledger';

-- v1.7 rev 4 (V17-07): source freshness never calls an unknown interval Current
INSERT INTO dbo.IndSourceFeed (source_id, site_id, system_name, data_kind, expected_every_min, last_arrived_at, last_rows) VALUES
 ('X-F-NULL', 'X', 'test', 'no interval', NULL, DATEADD(DAY, -7, SYSUTCDATETIME()), 1),
 ('X-F-ZERO', 'X', 'test', 'zero interval', 0, DATEADD(MINUTE, -1, SYSUTCDATETIME()), 1),
 ('X-F-NEG', 'X', 'test', 'negative interval', -5, DATEADD(MINUTE, -1, SYSUTCDATETIME()), 1),
 ('X-F-NONE', 'X', 'test', 'never arrived', 60, NULL, NULL),
 ('X-F-NONE-NULL', 'X', 'test', 'never arrived, no interval', NULL, NULL, NULL),
 ('X-F-CUR', 'X', 'test', 'current', 60, DATEADD(MINUTE, -10, SYSUTCDATETIME()), 1),
 ('X-F-LATE', 'X', 'test', 'late', 60, DATEADD(MINUTE, -90, SYSUTCDATETIME()), 1),
 ('X-F-MISS', 'X', 'test', 'missing', 60, DATEADD(MINUTE, -420, SYSUTCDATETIME()), 1);
IF EXISTS (SELECT 1 FROM dbo.vw_Ind_SourceFreshnessLookup WHERE source_id IN ('X-F-NULL', 'X-F-ZERO', 'X-F-NEG') AND status <> 'Unknown')
    THROW 50013, 'FAILED freshness: a missing or invalid expected interval is not Unknown', 1;
IF EXISTS (SELECT 1 FROM dbo.vw_Ind_SourceFreshnessLookup WHERE source_id IN ('X-F-NONE', 'X-F-NONE-NULL', 'X-F-MISS') AND status <> 'Missing')
    THROW 50013, 'FAILED freshness: a source that never arrived or is two intervals old is not Missing', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_SourceFreshnessLookup WHERE source_id = 'X-F-CUR' AND status = 'Current')
   OR NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_SourceFreshnessLookup WHERE source_id = 'X-F-LATE' AND status = 'Late')
    THROW 50013, 'FAILED freshness: current or late source misclassified', 1;
PRINT 'ok   source freshness with unknown, missing, late and current sources'

-- Receipts, expiry, audit, outbox and lookup answers
INSERT INTO dbo.IndActionReceipt (entry_id, receipt_type, external_ref) VALUES ('X10', 'DISPATCHED', 'NOTIF-1'), ('X10', 'CONFIRMED', 'NOTIF-1');
EXEC dbo.t_Assert 'notification confirmed by the site integration', 'X10', 'CONFIRMED';
INSERT INTO dbo.IndActionReceipt (entry_id, receipt_type) VALUES ('X10', 'DISPATCHED');
IF (SELECT TOP 1 state FROM dbo.IndActionReceipt WHERE entry_id = 'X10' ORDER BY receipt_id DESC) <> 'REJECTED' THROW 50006, 'FAILED out-of-order receipt should be rejected', 1;
PRINT 'ok   out-of-order receipt rejected';
-- Late safety check: a hold placed while a bounded move waits for approval, and an FRS run
-- that passes its maximum age after the Guardian approved, both block execution.
EXEC dbo.t_Act 'X70', @T, 'X-A1', 'trim-setpoint', '{"asset_id":"X-C1","tag_id":"X-SP5","new_value":"82"}';
EXEC dbo.t_Assert 'larger trim waits for approval', 'X70', 'PENDING_APPROVAL';
-- Parent team conflict scope: a response recorded by the parent (plant) team applies to
-- actions from a member team's agents on the same subject.
INSERT INTO dbo.IndTeamScope (team_id, parent_team_id) VALUES ('XMPRO-IND-X-CHILD-001', @T);
INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-X-CHILD-001', 'X-CH1');
INSERT INTO dbo.IndActionPermission (team_id, action_name) SELECT 'XMPRO-IND-X-CHILD-001', action_name FROM dbo.IndLimit WHERE action_name <> 'record-lesson';
EXEC dbo.t_Act 'X72', @T, 'X-COORD', 'record-team-response', '{"subject_id":"X-E1","response":"maintain","owner_agent":"X-A1","days_open":"1"}';
EXEC dbo.t_Assert 'plant response recorded', 'X72', 'CONFIRMED';
EXEC dbo.t_Act 'X73', 'XMPRO-IND-X-CHILD-001', 'X-CH1', 'record-recommendation', '{"subject_id":"X-E1","recommendation_type":"Inspect"}';
EXEC dbo.t_Assert 'member team action on a plant-owned subject waits for approval', 'X73', 'PENDING_APPROVAL';
EXEC dbo.t_ActB 'XH5', 'XMPRO-IND-X-CHILD-001', 'X-CH1', 'escalate-to-person', '{"severity":"Low","subject_id":"X-P5"}', 'child escalation',
     'Reason. ### Handoff - Evidence for: EVF-XH5. - Evidence against: EVA-XH5. - Competing candidates: CMP-XH5. - Approval state: waiting for Operations lead. - IDs as written: XP5; normalized: X-P5.';
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'XH5' AND team_id = @T AND event_id LIKE 'TP-%'
               AND detail LIKE '%handoff complete%' AND detail LIKE '%EVA-XH5%' AND detail LIKE '%CMP-XH5%')
    THROW 50010, 'FAILED handoff delivery: the parent team does not receive the member team escalation with its evidence', 1;
IF EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_EVENT' AND subject_id = 'XH5' AND team_id NOT IN (@T, 'XMPRO-IND-X-CHILD-001'))
    THROW 50010, 'FAILED team isolation: a member team escalation reaches a team outside its scope', 1;
PRINT 'ok   member team escalation reaches the parent team with its evidence';
UPDATE dbo.IndFRSRun SET ran_at = DATEADD(HOUR, -2, SYSUTCDATETIME()) WHERE frs_run_id = 'X-FRS-HIGH';
IF EXISTS (SELECT 1 FROM dbo.vw_IndActionReady WHERE entry_id = 'X35') THROW 50009, 'FAILED late FRS: approved move with an expired FRS run is ready for execution', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndActionLateBlock WHERE entry_id = 'X35' AND reason LIKE '%FRS run passed%') THROW 50009, 'FAILED late FRS: wrong reason', 1;
PRINT 'ok   approved move with an expired FRS run is not ready for execution';
EXEC dbo.t_Act 'X71', @T, 'X-A1', 'place-safety-hold', '{"asset_id":"X-C1","reason":"late hold test"}';
EXEC dbo.t_Assert 'hold placed while the trim waits', 'X71', 'CONFIRMED';
IF NOT EXISTS (SELECT 1 FROM dbo.IndApprover a JOIN dbo.IndApproval c ON c.approver_role = a.approver_role WHERE c.entry_id = 'X70' AND c.state = 'PENDING')
    INSERT INTO dbo.IndApprover (user_name, approver_role) SELECT 'late.tester', approver_role FROM dbo.IndApproval WHERE entry_id = 'X70' AND state = 'PENDING';
UPDATE c SET decision = 'APPROVED', decided_by = (SELECT TOP 1 a.user_name FROM dbo.IndApprover a WHERE a.approver_role = c.approver_role)
  FROM dbo.IndApproval c WHERE c.entry_id = 'X70' AND c.state = 'PENDING';
EXEC dbo.t_Assert 'approval applied to the waiting trim', 'X70', 'APPROVED';
IF EXISTS (SELECT 1 FROM dbo.vw_IndActionReady WHERE entry_id = 'X70') THROW 50009, 'FAILED late hold: approved trim on a held asset is ready for execution', 1;
PRINT 'ok   approved trim on a held asset is not ready for execution';
UPDATE dbo.IndActionRequest SET approval_expires_at = DATEADD(MINUTE, -1, SYSUTCDATETIME()) WHERE entry_id = 'X44';
INSERT INTO dbo.IndHousekeepingTick (tick) VALUES ('test');
EXEC dbo.t_Assert 'undecided approval expires', 'X44', 'EXPIRED';
EXEC dbo.t_Assert 'late hold refuses the approved trim', 'X70', 'REFUSED';
EXEC dbo.t_Assert 'late FRS expiry refuses the approved move', 'X35', 'REFUSED';
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionEvent WHERE entry_id = 'X70' AND event_type = 'OUTCOME' AND req_status = 'REFUSED') THROW 50009, 'FAILED late hold: the agent is not told', 1;
PRINT 'ok   the agent sees the late refusal';
IF EXISTS (SELECT 1 FROM dbo.IndActionRequest r WHERE r.status <> 'RECEIVED' AND NOT EXISTS (SELECT 1 FROM dbo.IndAuditLog l WHERE l.entry_id = r.entry_id))
    THROW 50007, 'FAILED audit: a decided request has no audit row', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndActionReplyOutbox WHERE entry_id = 'X01' AND status = 'Completed') THROW 50007, 'FAILED outbox: released alert has no unsent reply', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_Ind_WorkOrderLookup WHERE lookup_key = 'X-E1' AND lookup_status = 'no records') THROW 50007, 'FAILED lookup: known asset with no work orders should answer no records', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_IndEventFeed WHERE event_type = 'TEAM_RESPONSE' AND target_agent = 'X-A1') THROW 50007, 'FAILED feed: team response not observed by its owner', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_type = 'STOP_UNCODED' AND subject_id = 'X-ST1') THROW 50007, 'FAILED trigger: uncoded stop event missing', 1;
PRINT 'ok   audit rows, reply outbox, lookup answer, event feed and triggers';
PRINT 'ALL TESTS PASSED';
GO

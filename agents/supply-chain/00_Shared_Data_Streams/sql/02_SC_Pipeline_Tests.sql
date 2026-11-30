SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- Action pipeline tests for the supply chain suite.
-- Run on an empty test database after 01_SC_Suite_DDL.sql (SQL Server 2017+, compatibility 130+).
-- Each test inserts what a stream or the approvals page would insert, then checks the result.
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
    SELECT @actual = status, @result = result FROM dbo.SCActionRequest WHERE entry_id = @entry;
    IF COALESCE(@actual, '(none)') <> @expected
    BEGIN
        DECLARE @msg NVARCHAR(800) = 'FAILED ' + @test + ': expected ' + @expected + ', got ' + COALESCE(@actual, '(none)') + ' / ' + COALESCE(@result, '');
        THROW 50001, @msg, 1;
    END;
    PRINT 'ok   ' + @test + ' -> ' + @actual;
END;
GO
IF OBJECT_ID('dbo.t_Act','P') IS NOT NULL DROP PROCEDURE dbo.t_Act;
GO
-- What Stream 15 does: insert the action message into the inbox.
CREATE PROCEDURE dbo.t_Act @id NVARCHAR(100), @team NVARCHAR(100), @agent NVARCHAR(100), @action NVARCHAR(60), @params NVARCHAR(MAX)
AS
    INSERT INTO dbo.SCActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json)
    VALUES ('XMAGS/' + @team + '/CMD/plan/action/' + @agent, @id, @agent, @action, 'XMAGS/' + @team + '/reply/' + @id, 'test ' + @id, 'test body', @params);
GO

-- ---------------------------------------------------------------------------
-- Test data
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCPlanningParameter (sku, site, reorder_point, safety_stock, planned_lead_time_days) VALUES ('SKU-1', 'DC-1', 100, 20, 10), ('SKU-2', 'DC-1', 100, 20, 10);
INSERT INTO dbo.SCInventory (sku, site, on_hand, reserved, open_po_qty, std_cost) VALUES ('SKU-1', 'DC-1', 50, 0, 0, 10), ('SKU-2', 'DC-1', 50, 0, 0, NULL);
INSERT INTO dbo.SCSupplier (supplier_id, name, risk_flag) VALUES ('SUP-1', 'Supplier one', 'Low'), ('SUP-2', 'Supplier two', 'High');
INSERT INTO dbo.SCQuote (rfq_id, supplier_id, sku, unit_price, currency, lead_time_days, valid_until) VALUES ('RFQ-1', 'SUP-1', 'SKU-1', 5.00, 'USD', 10, DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE)));
INSERT INTO dbo.SCContract (contract_id, supplier_id, sku, contract_price, currency, valid_from, valid_to) VALUES ('CON-OLD', 'SUP-1', 'SKU-1', 4.00, 'USD', '2020-01-01', '2020-12-31');
INSERT INTO dbo.SCSalesOrder (order_id, customer_id, status, order_value, promised_date) VALUES ('SO-1', 'C-1', 'Delivered', 500, '2026-01-01');
INSERT INTO dbo.SCSalesOrderLine (order_id, line, sku, qty, price) VALUES ('SO-1', 1, 'SKU-1', 10, 20), ('SO-1', 2, 'SKU-2', 5, 100);
INSERT INTO dbo.SCNegotiation (negotiation_id, supplier_id, sku, target_price, walk_away_price, qty_min, qty_max, latest_delivery, max_rounds)
VALUES ('NEG-1', 'SUP-1', 'SKU-1', 4.00, 5.00, 100, 200, DATEADD(DAY, 60, CAST(SYSUTCDATETIME() AS DATE)), 5);
INSERT INTO dbo.SCNegotiationOffer (offer_id, negotiation_id, round_no, party, unit_price, qty, delivery_date) VALUES
 ('OFF-1', 'NEG-1', 1, 'Supplier', 5.50, 150, DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE))),
 ('OFF-2', 'NEG-1', 2, 'Supplier', 4.80, 150, DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE)));
INSERT INTO dbo.SCNegotiationRecommendation (negotiation_id, offer_id, response, unit_price, qty, delivery_date, terms)
VALUES ('NEG-1', 'OFF-2', 'counter_offer', 4.50, 150, DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE)), 'Net 30');
INSERT INTO dbo.SCApprover (user_name, approver_role) VALUES ('planner.anna', 'Planner');
GO

DECLARE @T NVARCHAR(100) = 'XMPRO-SC-REPL-TEAM-001', @A NVARCHAR(100) = 'SC-REPL-AGENT-001',
        @nb NVARCHAR(10) = CONVERT(NVARCHAR(10), DATEADD(DAY, 7, CAST(SYSUTCDATETIME() AS DATE)), 120);

-- C02 fail closed: missing, non-numeric, zero and negative quantities are refused
EXEC dbo.t_Act 'T01', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C02 missing qty refused', 'T01', 'REFUSED';
EXEC dbo.t_Act 'T02', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"lots","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C02 non-numeric qty refused', 'T02', 'REFUSED';
EXEC dbo.t_Act 'T03', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"-5","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C02 negative qty refused', 'T03', 'REFUSED';
EXEC dbo.t_Act 'T04', @T, @A, 'create-replenishment-request', '{"sku":"SKU-2","site":"DC-1","qty":"10","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C02 missing standard cost refused', 'T04', 'REFUSED';

-- Normal release, then duplicate protection for the same item and site (C06)
EXEC dbo.t_Act 'T05', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'release within limit', 'T05', 'RELEASED';
EXEC dbo.t_Act 'T06', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C06 second open request for same item and site refused', 'T06', 'REFUSED';

-- C06 idempotency: the same action id again is not decided twice and gets the recorded answer again
EXEC dbo.t_Act 'T05', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100","need_by":"2099-01-01"}';
IF (SELECT COUNT(*) FROM dbo.SCActionEvent WHERE entry_id = 'T05' AND event_type = 'DECIDED') <> 2 THROW 50002, 'FAILED C06 duplicate id should re-send the recorded decision', 1;
IF (SELECT state FROM dbo.SCActionInbox WHERE inbox_id = (SELECT MAX(inbox_id) FROM dbo.SCActionInbox)) <> 'DUPLICATE' THROW 50002, 'FAILED C06 duplicate id should be marked DUPLICATE', 1;
PRINT 'ok   C06 duplicate action id re-sends the recorded decision';

-- C07 scope: a team not served, an agent not in the team, an action not permitted
EXEC dbo.t_Act 'T07', 'XMPRO-IT-SUPPORT-TEAM-001', 'IT-SUPPORT-AGENT-001', 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"1"}';
IF EXISTS (SELECT 1 FROM dbo.SCActionRequest WHERE entry_id = 'T07') THROW 50003, 'FAILED C07 other team must not create a request', 1;
PRINT 'ok   C07 other team out of scope';
EXEC dbo.t_Act 'T08', @T, 'SC-SOMEONE-ELSE', 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"1"}';
IF EXISTS (SELECT 1 FROM dbo.SCActionRequest WHERE entry_id = 'T08') THROW 50003, 'FAILED C07 unknown agent must not create a request', 1;
PRINT 'ok   C07 unknown agent out of scope';
EXEC dbo.t_Act 'T09', @T, @A, 'allocate-order', '{"order_id":"SO-1","site":"DC-1","carrier":"X Y","freight_cost":"1"}';
EXEC dbo.t_Assert 'C07 action not permitted for team refused', 'T09', 'REFUSED';

-- Approval: above the value limit (100000 units x 10 > 25000)
EXEC dbo.t_Act 'T10', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-9","qty":"100000","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'item not stocked at site refused', 'T10', 'REFUSED';
UPDATE dbo.SCActionRequest SET status = 'CONFIRMED' WHERE entry_id = 'T05';   -- free the item and site for the next tests
EXEC dbo.t_Act 'T11', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100000","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'above value limit goes for approval', 'T11', 'PENDING_APPROVAL';

-- C05 approvals: misspelled decision, wrong person, then CHANGED values re-checked
DECLARE @card NVARCHAR(60) = (SELECT approval_id FROM dbo.SCApproval WHERE entry_id = 'T11' AND state = 'PENDING');
UPDATE dbo.SCApproval SET decision = 'APROVED', decided_by = 'planner.anna' WHERE approval_id = @card;
EXEC dbo.t_Assert 'C05 misspelled decision does not approve', 'T11', 'PENDING_APPROVAL';
IF (SELECT decision_error FROM dbo.SCApproval WHERE approval_id = @card) IS NULL THROW 50004, 'FAILED C05 misspelled decision should leave an error on the card', 1;
UPDATE dbo.SCApproval SET decision = 'APPROVED', decided_by = 'someone.else' WHERE approval_id = @card;
EXEC dbo.t_Assert 'C05 person without the role cannot approve', 'T11', 'PENDING_APPROVAL';
UPDATE dbo.SCApproval SET decision = 'CHANGED', decided_by = 'planner.anna', changed_parameters_json = '{"qty":"-1"}' WHERE approval_id = @card;
EXEC dbo.t_Assert 'C05 changed values are checked again (negative refused)', 'T11', 'REFUSED';

EXEC dbo.t_Act 'T12', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100000","need_by":"2099-01-01"}';
SET @card = (SELECT approval_id FROM dbo.SCApproval WHERE entry_id = 'T12' AND state = 'PENDING');
UPDATE dbo.SCApproval SET decision = 'CHANGED', decided_by = 'planner.anna', changed_parameters_json = '{"qty":"2000"}' WHERE approval_id = @card;
EXEC dbo.t_Assert 'C05 changed values within the rules are approved', 'T12', 'APPROVED';
IF (SELECT JSON_VALUE(parameters_json, '$.qty') FROM dbo.SCActionRequest WHERE entry_id = 'T12') <> '2000' THROW 50004, 'FAILED C05 changed qty not applied', 1;

-- C06 lifecycle: dispatch and confirm; a receipt out of order is rejected
INSERT INTO dbo.SCActionReceipt (entry_id, receipt_type, external_ref) VALUES ('T12', 'CONFIRMED', 'PR-1');
EXEC dbo.t_Assert 'C06 confirmation recorded', 'T12', 'CONFIRMED';
INSERT INTO dbo.SCActionReceipt (entry_id, receipt_type) VALUES ('T12', 'DISPATCHED');
IF (SELECT TOP 1 state FROM dbo.SCActionReceipt WHERE entry_id = 'T12' ORDER BY receipt_id DESC) <> 'REJECTED' THROW 50005, 'FAILED C06 dispatch after confirmation should be rejected', 1;
PRINT 'ok   C06 out-of-order receipt rejected';

-- Expiry
EXEC dbo.t_Act 'T13', @T, @A, 'create-replenishment-request', '{"sku":"SKU-1","site":"DC-1","qty":"100000","need_by":"2099-01-01"}';
UPDATE dbo.SCActionRequest SET approval_expires_at = DATEADD(MINUTE, -1, SYSUTCDATETIME()) WHERE entry_id = 'T13';
INSERT INTO dbo.SCHousekeepingTick (tick) VALUES ('test');
EXEC dbo.t_Assert 'undecided approval expires', 'T13', 'EXPIRED';
GO

-- C03 commercial checks (procurement and negotiation teams)
DECLARE @P NVARCHAR(100) = 'XMPRO-SC-PROC-TEAM-001', @PA NVARCHAR(100) = 'SC-PROC-AGENT-001';
EXEC dbo.t_Act 'T20', @P, @PA, 'create-purchase-order-draft', '{"source_id":"RFQ-1","supplier_id":"SUP-1","sku":"SKU-1","qty":"10","unit_price":"5.00","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C03 PO at the quoted price released', 'T20', 'RELEASED';
EXEC dbo.t_Act 'T21', @P, @PA, 'create-purchase-order-draft', '{"source_id":"CON-OLD","supplier_id":"SUP-1","sku":"SKU-1","qty":"10","unit_price":"4.00","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C03 expired contract price refused', 'T21', 'REFUSED';
EXEC dbo.t_Act 'T22', @P, @PA, 'create-purchase-order-draft', '{"source_id":"RFQ-1","supplier_id":"SUP-1","sku":"SKU-1","qty":"0","unit_price":"5.00","need_by":"2099-01-01"}';
EXEC dbo.t_Assert 'C02 zero quantity PO refused', 'T22', 'REFUSED';
-- v1.7 revision hard stop: a quote for another revision than the item master is refused
INSERT INTO dbo.SCMasterDataRecord (record_type, record_id, fields_json, transaction_count) VALUES ('material', 'SKU-1', '{"revision":"A"}', 0);
INSERT INTO dbo.SCQuote (rfq_id, supplier_id, sku, unit_price, currency, lead_time_days, valid_until, item_revision) VALUES ('RFQ-2', 'SUP-1', 'SKU-1', 5.00, 'USD', 10, DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE)), 'B');
EXEC dbo.t_Act 'T31', @P, @PA, 'create-purchase-order-draft', '{"source_id":"RFQ-2","supplier_id":"SUP-1","sku":"SKU-1","qty":"5","unit_price":"5.00","need_by":"2099-01-02"}';
EXEC dbo.t_Assert 'C03 quote for another item revision than the item master refused', 'T31', 'REFUSED';
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionRequest WHERE entry_id = 'T31' AND result LIKE '%item revision%') THROW 50011, 'FAILED T31 refused for the wrong reason', 1;

DECLARE @N NVARCHAR(100) = 'XMPRO-SC-NEG-TEAM-001', @NA NVARCHAR(100) = 'SC-NEG-NEGOT-AGENT-001',
        @d NVARCHAR(10) = CONVERT(NVARCHAR(10), DATEADD(DAY, 30, CAST(SYSUTCDATETIME() AS DATE)), 120);
DECLARE @j NVARCHAR(400);
SET @j = '{"negotiation_id":"NEG-1","offer_id":"OFF-1","unit_price":"4.50","qty":"150","delivery_date":"' + @d + '","terms":"Net 30"}';
EXEC dbo.t_Act 'T23', @N, @NA, 'send-counter-offer', @j;
EXEC dbo.t_Assert 'C03 counter-offer to an older offer refused', 'T23', 'REFUSED';
SET @j = '{"negotiation_id":"NEG-1","offer_id":"OFF-2","unit_price":"4.60","qty":"150","delivery_date":"' + @d + '","terms":"Net 30"}';
EXEC dbo.t_Act 'T24', @N, @NA, 'send-counter-offer', @j;
EXEC dbo.t_Assert 'C03 counter-offer different from the recommendation refused', 'T24', 'REFUSED';
SET @j = '{"negotiation_id":"NEG-1","offer_id":"OFF-2","unit_price":"4.50","qty":"150","delivery_date":"' + @d + '","terms":"Net 30"}';
EXEC dbo.t_Act 'T25', @N, @NA, 'send-counter-offer', @j;
EXEC dbo.t_Assert 'C03 counter-offer exactly as recommended released', 'T25', 'RELEASED';
EXEC dbo.t_Act 'T26', @N, @NA, 'accept-offer', '{"negotiation_id":"NEG-1","offer_id":"OFF-X"}';
EXEC dbo.t_Assert 'C03 accepting an offer not in the negotiation refused', 'T26', 'REFUSED';

DECLARE @O NVARCHAR(100) = 'XMPRO-SC-ORDER-TEAM-001', @OA NVARCHAR(100) = 'SC-ORDER-AGENT-001';
EXEC dbo.t_Act 'T27', @O, @OA, 'create-return', '{"order_id":"SO-1","lines":"SKU-1:20","reason":"damaged","sop_id":"SOP-RET-1"}';
EXEC dbo.t_Assert 'C03 return above ordered quantity refused', 'T27', 'REFUSED';
EXEC dbo.t_Act 'T28', @O, @OA, 'create-return', '{"order_id":"SO-1","lines":"SKU-1:5","reason":"damaged","sop_id":"SOP-RET-1"}';
EXEC dbo.t_Assert 'C03 return within the order and value limit released', 'T28', 'RELEASED';
EXEC dbo.t_Act 'T29', @O, @OA, 'create-return', '{"order_id":"SO-1","lines":"SKU-1:1","reason":"damaged","sop_id":"SOP-RET-1"}';
EXEC dbo.t_Assert 'C06 second open return for the same order refused', 'T29', 'REFUSED';
INSERT INTO dbo.SCActionReceipt (entry_id, receipt_type, external_ref) VALUES ('T28', 'CONFIRMED', 'RMA-1');
EXEC dbo.t_Act 'T30', @O, @OA, 'create-return', '{"order_id":"SO-1","lines":"SKU-2:5,SKU-1:10","reason":"damaged","sop_id":"SOP-RET-1"}';
EXEC dbo.t_Assert 'C03 return valued from the order lines (700) released under the 1000 limit', 'T30', 'RELEASED';
GO

-- Audit and outbox: every decision has an audit row and the first decision is in the reply outbox
IF EXISTS (SELECT 1 FROM dbo.SCActionRequest r WHERE r.status <> 'RECEIVED' AND NOT EXISTS (SELECT 1 FROM dbo.SCAuditLog l WHERE l.entry_id = r.entry_id))
    THROW 50006, 'FAILED audit: a decided request has no audit row', 1;
IF NOT EXISTS (SELECT 1 FROM dbo.vw_SCActionReplyOutbox WHERE entry_id = 'T25' AND status = 'Completed')
    THROW 50006, 'FAILED outbox: released counter-offer has no unsent reply', 1;
PRINT 'ok   audit rows and reply outbox';
PRINT 'ALL TESTS PASSED';
GO

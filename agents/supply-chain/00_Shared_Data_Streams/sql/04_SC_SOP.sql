-- =============================================================================
-- SOP Lookup for the supply chain agents (tool TOOL-SC-010-SOP-LOOKUP, stream 24_Tool_SopLookup).
-- Synthetic demo SOPs, no customer content. Run after 01_SC_Suite_DDL.sql.
-- Re-runnable: creates the table and function if missing and reloads the demo SOPs below.
--
-- dbo.fn_SC_SopSearch(@query) returns up to 3 SOPs: an exact SOP ID first, then the SOPs whose
-- ID, process area or keywords contain the most whole words of the query (words of 3 letters or
-- more), so "damaged return" finds SOP-RET-1. Replace this table with your own SOPs, or swap the
-- stream's SQL reader for a call to your SOP service; the tool contract stays the same.
-- IDs follow the package examples: SOP-RET-1 is the returns SOP the create-return action requires
-- (02_SC_Pipeline_Tests.sql); LOT-77812, PO-450012, SUP-0193 and depot D-07 are in 03_SC_Demo_Data.sql.
-- =============================================================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('dbo.SCSop','U') IS NULL
CREATE TABLE dbo.SCSop (
    sop_id        NVARCHAR(50)   NOT NULL,
    title         NVARCHAR(200)  NOT NULL,
    revision      NVARCHAR(20)   NOT NULL,
    process_area  NVARCHAR(100)  NOT NULL,
    keywords      NVARCHAR(400)  NOT NULL,  -- words the search matches, space separated
    steps_json    NVARCHAR(MAX)  NOT NULL,  -- JSON array of steps, in the order they must be done
    warnings_json NVARCHAR(MAX)  NULL,      -- JSON array of limits and cautions
    owner_role    NVARCHAR(100)  NULL,
    updated_at    DATETIME2      NOT NULL CONSTRAINT DF_SCSop_updated DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCSop PRIMARY KEY (sop_id));
GO
CREATE OR ALTER FUNCTION dbo.fn_SC_SopSearch (@query NVARCHAR(400))
RETURNS TABLE AS RETURN
SELECT TOP (3) s.sop_id, s.title, s.revision, s.process_area, s.steps_json, s.warnings_json, s.owner_role,
       m.hits AS match_score
FROM dbo.SCSop s
CROSS APPLY (SELECT COUNT(*) AS hits
             FROM (SELECT DISTINCT LTRIM(RTRIM(value)) AS w
                   FROM STRING_SPLIT(REPLACE(REPLACE(REPLACE(ISNULL(@query, N''), N',', N' '), N';', N' '), N'.', N' '), N' ')) q
             WHERE LEN(q.w) >= 3
               AND CONCAT(N' ', s.sop_id, N' ', s.process_area, N' ', s.keywords, N' ') LIKE N'% ' + q.w + N' %') m
WHERE s.sop_id = LTRIM(RTRIM(@query)) OR m.hits > 0
ORDER BY CASE WHEN s.sop_id = LTRIM(RTRIM(@query)) THEN 0 ELSE 1 END, m.hits DESC, s.sop_id;
GO
DELETE FROM dbo.SCSop WHERE sop_id IN ('SOP-RET-1','SOP-QH-2','SOP-PO-3','SOP-NEG-4','SOP-RISK-5','SOP-DEP-6');
INSERT INTO dbo.SCSop (sop_id, title, revision, process_area, keywords, steps_json, warnings_json, owner_role) VALUES
 ('SOP-RET-1', 'Customer return of damaged or wrong goods', 'B', 'Returns',
  'return returns returned damaged damage wrong refund credit RMA customer order delivery late',
  '["Confirm the sales order was delivered","Check the quantity returned is not more than the quantity ordered on each line","Ask for photos when the reason is damaged","Create the return with the order, lines, reason and this SOP ID","Credit or replace only after the goods are received and inspected"]',
  '["A return worth more than 1,000 needs customer service to approve","Never refund before the return is created"]', 'Customer service'),
 ('SOP-QH-2', 'Quality hold and release of a lot', 'C', 'Quality',
  'quality hold lot inspection fail failed failing torque test release quarantine block defect',
  '["Block the lot in stock so it cannot be picked","Check which open orders and shipments use the lot","Ask the supplier for its test record when the lot came from a supplier","Quality decides: release, rework, return to supplier or scrap","Release the block only on the quality decision, record the reason"]',
  '["Never release a lot that failed a safety-related test without quality sign-off"]', 'Quality engineer'),
 ('SOP-PO-3', 'Unconfirmed purchase order follow-up', 'A', 'Procurement',
  'purchase order unconfirmed confirmation follow-up supplier reply late expedite',
  '["Check the order is open and not confirmed after 2 working days","Send the supplier a reminder with the order number, item, quantity and date needed","After 2 more working days with no reply, phone the supplier contact","If the date cannot be met, check other approved suppliers for the item","Tell the planner when the receipt date is at risk"]',
  '["Do not place a second order for the same need without the buyer agreeing"]', 'Buyer'),
 ('SOP-NEG-4', 'Supplier price negotiation limits', 'A', 'Procurement',
  'negotiation negotiate price quote RFQ contract expired renewal discount supplier',
  '["Check the last agreed price and the contract status","Compare the quote with the target price and other quotes","Negotiate only inside the limits the buyer set for this negotiation","Bring any offer outside those limits to the buyer","Record the agreed price, terms and expiry date"]',
  '["The agent proposes, a buyer accepts: no agreement is binding without a person"]', 'Buyer'),
 ('SOP-RISK-5', 'Supply disruption escalation', 'A', 'Supply risk',
  'disruption risk port closure delay late supplier stockout shortage dual source escalation',
  '["Find the items and orders that depend on the affected supplier or route","Check stock cover in days for each item","Check whether an approved second source exists","Escalate to the supply chain manager when cover is under 7 days","Record the decision and the expected recovery date"]',
  '["Switching supplier needs the buyer and quality to agree"]', 'Supply chain manager'),
 ('SOP-DEP-6', 'Depot below minimum stock', 'A', 'Distribution',
  'depot below minimum days supply stock transfer rebalance replenish override plan',
  '["Confirm the depot days of supply against its minimum","Check open transfers and receipts into the depot","Find a depot or warehouse with stock above its maximum","Propose a transfer that keeps the sending site above its minimum","Record why when the planner overrides the optimizer plan"]',
  '["A change beyond 10 percent of the planned quantity, or any date or source change, needs a planner"]', 'Distribution planner');
PRINT 'Supply chain SOPs loaded: ' + CAST(@@ROWCOUNT AS NVARCHAR(10));
GO

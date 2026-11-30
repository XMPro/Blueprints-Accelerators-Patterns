-- =============================================================================
-- Synthetic demo data for the supply chain agent suite (site DEMO). Labeled synthetic: no customer
-- data, no real companies or people (Supplier A to D, Carrier A to C, CUST-nnnn are made up).
-- Run after 01_SC_Suite_DDL.sql on a test database. Times are relative to now (SYSUTCDATETIME).
-- Re-runnable: it deletes its own demo rows (by the SKUs, suppliers, customers, depots and id
-- prefixes below) and inserts them again. Rows with other ids are not touched.
--
-- It fills the business tables and engine result tables that the lookup tool views read, so every
-- lookup tool returns rows for a real key. IDs follow the worked examples of the packages, so the
-- data, the simulator packs and the docs tell the same story:
--   SKU-7421 at DC-1: available 120 against reorder point 300, no confirmed receipt, minimum order 250,
--     lot size 50, lead time 10 days, standard cost 19 (03 Replenishment, 01 Assistant, 10 Demand)
--   PO-450012: SKU-7421 at DC-1, 500 units from SUP-0418, Open and unconfirmed for 3 days, two messages
--     out and no reply (02 Supplier Follow-up, 01 Assistant)
--   SO-10422 (customer CUST-0042): delivered yesterday, 6 days late, lines at 80 per unit (04, 11);
--     SO-10500 (CUST-0077): 60,000 order that DC-1 cannot fill, freight quote 640 for 2 days (08)
--   LOT-77812: CAP-TORQUE 1.2 Nm against a lower limit of 1.6 Nm, 4,800 units from SUP-0418 (05)
--   SKU-9001: planned lead time 0 days, no primary supplier, 14 transactions (06)
--   RFQ-1: SUP-0418 quote of 5.00 for SKU-7421, expired contract (07); NEG-1001 agreed at 4.50 (13)
--   SUP-0193: on-time delivery 71 percent, six late POs, port closure signal, dual source for
--     SKU-7421 (09, 14); stockout of SKU-7421 at DC-1 caused by supply delay 70 / demand 30 (12)
--   Depot D-07: below minimum days of supply, 4 optimizer runs with overrides (15)
-- The worked examples are not fully consistent with each other (the Assistant example calls
-- PO-450012 confirmed, the Supplier Follow-up example calls it unconfirmed). This data follows
-- the Supplier Follow-up example, so open receipts at DC-1 are 0 as in the Replenishment example.
-- Dates in the examples are made relative so the views' time windows keep returning rows.
-- =============================================================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO

-- ---------------------------------------------------------------------------
-- Delete this script's own rows
-- ---------------------------------------------------------------------------
DELETE FROM dbo.SCCausalCause WHERE run_id LIKE 'CR-DEMO-%';
DELETE FROM dbo.SCCausalRun WHERE run_id LIKE 'CR-DEMO-%';
DELETE FROM dbo.SCNegotiationRecommendation WHERE negotiation_id IN ('NEG-1001', 'NEG-1002');
DELETE FROM dbo.SCNegotiationOffer WHERE negotiation_id IN ('NEG-1001', 'NEG-1002');
DELETE FROM dbo.SCNegotiation WHERE negotiation_id IN ('NEG-1001', 'NEG-1002');
DELETE FROM dbo.SCPlanException WHERE run_id LIKE 'RUN-DEMO-%';
DELETE FROM dbo.SCPlanOverride WHERE override_id LIKE 'OVR-DEMO-%';
DELETE FROM dbo.SCPlanLine WHERE run_id LIKE 'RUN-DEMO-%';
DELETE FROM dbo.SCPlanRun WHERE run_id LIKE 'RUN-DEMO-%';
DELETE FROM dbo.SCDepotStatus WHERE depot_id IN ('D-03', 'D-07', 'D-12', 'D-15');
DELETE FROM dbo.SCDepot WHERE depot_id IN ('D-03', 'D-07', 'D-12', 'D-15');
DELETE FROM dbo.SCBudget WHERE budget_id LIKE 'BUD-DEMO-%';
DELETE FROM dbo.SCSupplierItem WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCRiskSignal WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCMasterDataIssue WHERE issue_id LIKE 'MDI-DEMO-%';
DELETE FROM dbo.SCMasterDataRecord WHERE record_id IN ('SKU-7421', 'SKU-9001', 'SKU-9002', 'SUP-0418', 'SUP-0193');
DELETE FROM dbo.SCInspectionResult WHERE lot_id IN ('LOT-77812', 'LOT-77790', 'LOT-77805');
DELETE FROM dbo.SCContract WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCQuote WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCRequisition WHERE req_id LIKE 'REQ-DEMO-%';
DELETE FROM dbo.SCFreightQuote WHERE order_id IN ('SO-10500', 'SO-10501');
DELETE FROM dbo.SCCustomerMessage WHERE message_id LIKE 'CMSG-DEMO-%';
DELETE FROM dbo.SCSalesOrderLine WHERE order_id IN (SELECT order_id FROM dbo.SCSalesOrder WHERE customer_id IN ('CUST-0042', 'CUST-0077', 'CUST-0105'));
DELETE FROM dbo.SCSalesOrder WHERE customer_id IN ('CUST-0042', 'CUST-0077', 'CUST-0105');
DELETE FROM dbo.SCSupplierMessage WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCPurchaseOrder WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCSupplier WHERE supplier_id IN ('SUP-0418', 'SUP-0193', 'SUP-0207', 'SUP-0300');
DELETE FROM dbo.SCDemandHistory WHERE sku IN ('SKU-7421', 'SKU-5530', 'SKU-3310', 'SKU-9001');
DELETE FROM dbo.SCPlanningParameter WHERE sku IN ('SKU-7421', 'SKU-5530', 'SKU-3310', 'SKU-9001');
DELETE FROM dbo.SCInventory WHERE sku IN ('SKU-7421', 'SKU-5530', 'SKU-3310', 'SKU-9001');
GO

DECLARE @d DATE = CAST(SYSUTCDATETIME() AS DATE);
DECLARE @now DATETIME2 = SYSUTCDATETIME();

-- ---------------------------------------------------------------------------
-- Planning parameters, inventory (the replenishment story: SKU-7421 at DC-1)
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCPlanningParameter (sku, site, reorder_point, safety_stock, planned_lead_time_days, min_order_qty, lot_size, last_changed_at, last_change_reason) VALUES
 ('SKU-7421', 'DC-1', 300, 50, 10, 250, 50, DATEADD(DAY, -45, @now), 'Quarterly planning review, no change to the reorder point'),
 ('SKU-7421', 'DC-2', 400, 80, 10, 250, 50, DATEADD(DAY, -45, @now), 'Quarterly planning review'),
 ('SKU-5530', 'DC-1', 500, 100, 14, 200, 100, DATEADD(DAY, -30, @now), 'Safety stock raised after two late receipts'),
 ('SKU-5530', 'DC-2', 400, 80, 14, 200, 100, NULL, NULL),
 ('SKU-3310', 'DC-1', 800, 150, 7, 500, 100, DATEADD(DAY, -90, @now), 'Lead time confirmed with Supplier D'),
 ('SKU-3310', 'DC-2', 600, 100, 7, 500, 100, NULL, NULL),
 ('SKU-9001', 'DC-1', 20, 5, 0, NULL, NULL, NULL, NULL);

INSERT INTO dbo.SCInventory (sku, site, on_hand, reserved, open_po_qty, next_receipt_date, std_cost) VALUES
 ('SKU-7421', 'DC-1', 120, 0, 0, NULL, 19.00),
 ('SKU-7421', 'DC-2', 2400, 300, 1000, DATEADD(DAY, -6, @d), 19.00),
 ('SKU-5530', 'DC-1', 640, 90, 800, DATEADD(DAY, -2, @d), 7.50),
 ('SKU-5530', 'DC-2', 410, 60, 600, DATEADD(DAY, -4, @d), 7.50),
 ('SKU-3310', 'DC-1', 1500, 200, 600, DATEADD(DAY, 8, @d), 2.10),
 ('SKU-3310', 'DC-2', 950, 0, 0, NULL, 2.10),
 ('SKU-9001', 'DC-1', 40, 0, 0, NULL, 12.00);

-- Demand history: 26 weeks. SKU-7421 at DC-1 runs 40 percent above forecast for the last 3 weeks.
INSERT INTO dbo.SCDemandHistory (sku, site, week_start, demand, forecast)
SELECT 'SKU-7421', 'DC-1', DATEADD(DAY, -7 * n.n, @d),
       CASE WHEN n.n <= 2 THEN 140 ELSE 100 + ((n.n * 7) % 5) * 3 - 6 END, 100
  FROM (SELECT TOP 26 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_objects) n;
INSERT INTO dbo.SCDemandHistory (sku, site, week_start, demand, forecast)
SELECT 'SKU-7421', 'DC-2', DATEADD(DAY, -7 * n.n, @d), 240 + ((n.n * 3) % 7) * 6 - 18, 250
  FROM (SELECT TOP 26 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_objects) n;
INSERT INTO dbo.SCDemandHistory (sku, site, week_start, demand, forecast)
SELECT 'SKU-5530', 'DC-1', DATEADD(DAY, -7 * n.n, @d), 180 + ((n.n * 5) % 6) * 8 - 20, 190
  FROM (SELECT TOP 20 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_objects) n;
INSERT INTO dbo.SCDemandHistory (sku, site, week_start, demand, forecast)
SELECT 'SKU-3310', 'DC-1', DATEADD(DAY, -7 * n.n, @d), 350 + ((n.n * 2) % 5) * 10 - 20, 360
  FROM (SELECT TOP 12 ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1 AS n FROM sys.all_objects) n;

-- ---------------------------------------------------------------------------
-- Suppliers, purchase orders, supplier messages
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCSupplier (supplier_id, name, contact_email, quoted_lead_time_days, actual_lead_time_days, on_time_delivery_pct, risk_flag) VALUES
 ('SUP-0418', 'Supplier A (synthetic)', 'orders@supplier-a.example', 10, 11, 96.0, 'Low'),
 ('SUP-0193', 'Supplier B (synthetic)', 'sales@supplier-b.example', 14, 22, 71.0, 'High'),
 ('SUP-0207', 'Supplier C (synthetic)', 'desk@supplier-c.example', 14, 16, 88.0, 'Medium'),
 ('SUP-0300', 'Supplier D (synthetic)', 'service@supplier-d.example', 7, 7, 99.0, 'None');

INSERT INTO dbo.SCPurchaseOrder (po_number, line, supplier_id, sku, site, qty, unit_price, requested_date, confirmed_date, confirmed_qty, status, sent_at, confirmation_due_at) VALUES
 ('PO-449870', 1, 'SUP-0418', 'SKU-7421', 'DC-1', 4800, 5.00, DATEADD(DAY, -10, @d), DATEADD(DAY, -10, @d), 4800, 'Received', DATEADD(DAY, -30, @now), DATEADD(DAY, -29, @now)),
 ('PO-450012', 1, 'SUP-0418', 'SKU-7421', 'DC-1', 500, 5.00, DATEADD(DAY, 6, @d), NULL, NULL, 'Open', DATEADD(DAY, -3, @now), DATEADD(DAY, -2, @now)),
 ('PO-450012', 2, 'SUP-0418', 'SKU-3310', 'DC-1', 300, 2.10, DATEADD(DAY, 6, @d), NULL, NULL, 'Open', DATEADD(DAY, -3, @now), DATEADD(DAY, -2, @now)),
 ('PO-450013', 1, 'SUP-0300', 'SKU-3310', 'DC-1', 600, 2.05, DATEADD(DAY, 8, @d), DATEADD(DAY, 8, @d), 600, 'Confirmed', DATEADD(DAY, -4, @now), DATEADD(DAY, -3, @now)),
 ('PO-450020', 1, 'SUP-0207', 'SKU-5530', 'DC-2', 200, 7.40, DATEADD(DAY, 4, @d), DATEADD(DAY, 11, @d), 150, 'Changed', DATEADD(DAY, -6, @now), DATEADD(DAY, -5, @now)),
 ('PO-450101', 1, 'SUP-0193', 'SKU-7421', 'DC-2', 1000, 5.40, DATEADD(DAY, -12, @d), DATEADD(DAY, -6, @d), 1000, 'Confirmed', DATEADD(DAY, -28, @now), DATEADD(DAY, -27, @now)),
 ('PO-450102', 1, 'SUP-0193', 'SKU-5530', 'DC-1', 400, 7.20, DATEADD(DAY, -9, @d), NULL, NULL, 'Open', DATEADD(DAY, -25, @now), DATEADD(DAY, -24, @now)),
 ('PO-450103', 1, 'SUP-0193', 'SKU-5530', 'DC-2', 600, 7.20, DATEADD(DAY, -7, @d), DATEADD(DAY, -4, @d), 600, 'Confirmed', DATEADD(DAY, -24, @now), DATEADD(DAY, -23, @now)),
 ('PO-450104', 1, 'SUP-0193', 'SKU-3310', 'DC-1', 500, 2.30, DATEADD(DAY, -3, @d), NULL, NULL, 'Open', DATEADD(DAY, -20, @now), DATEADD(DAY, -19, @now)),
 ('PO-450105', 1, 'SUP-0193', 'SKU-5530', 'DC-1', 800, 7.20, DATEADD(DAY, -6, @d), DATEADD(DAY, -2, @d), 800, 'Confirmed', DATEADD(DAY, -22, @now), DATEADD(DAY, -21, @now)),
 ('PO-450106', 1, 'SUP-0193', 'SKU-3310', 'DC-2', 450, 2.30, DATEADD(DAY, -5, @d), DATEADD(DAY, -1, @d), 450, 'Changed', DATEADD(DAY, -21, @now), DATEADD(DAY, -20, @now)),
 ('PO-450107', 1, 'SUP-0193', 'SKU-7421', 'DC-2', 800, 5.40, DATEADD(DAY, -45, @d), DATEADD(DAY, -44, @d), 800, 'Received', DATEADD(DAY, -60, @now), DATEADD(DAY, -59, @now)),
 ('PO-450108', 1, 'SUP-0193', 'SKU-3310', 'DC-1', 100, 2.30, DATEADD(DAY, -15, @d), NULL, NULL, 'Cancelled', DATEADD(DAY, -30, @now), DATEADD(DAY, -29, @now));

INSERT INTO dbo.SCSupplierMessage (message_id, po_number, supplier_id, direction, received_at, subject, body) VALUES
 ('SMSG-450012-1', 'PO-450012', 'SUP-0418', 'Outbound', DATEADD(DAY, -3, @now), 'Purchase order PO-450012', 'Please find purchase order PO-450012 attached (SKU-7421, 500 units, required in 9 days) and confirm quantity and date within 24 hours.'),
 ('SMSG-450012-2', 'PO-450012', 'SUP-0418', 'Outbound', DATEADD(DAY, -1, @now), 'Reminder: please confirm PO-450012', 'We have not received a confirmation for PO-450012 yet. Please confirm the delivery date and quantity.'),
 ('SMSG-450101-1', 'PO-450101', 'SUP-0193', 'Outbound', DATEADD(DAY, -9, @now), 'PO-450101 is past its date', 'PO-450101 was due 12 days ago. Please give us a firm delivery date.'),
 ('SMSG-450101-2', 'PO-450101', 'SUP-0193', 'Inbound', DATEADD(DAY, -8, @now), 'RE: PO-450101 is past its date', 'The port serving our plant is closed and our shipment is held. We expect to ship in about 6 days and will confirm the new date.'),
 ('SMSG-450101-3', 'PO-450101', 'SUP-0193', 'Outbound', DATEADD(DAY, -7, @now), 'RE: PO-450101 is past its date', 'Thank you. We have recorded the delay. Please send tracking as soon as it ships.'),
 ('SMSG-450020-1', 'PO-450020', 'SUP-0207', 'Inbound', DATEADD(DAY, -2, @now), 'PO-450020 date change', 'We can deliver only 150 of the 200 units on the 11th. The balance follows two weeks later. Please confirm if this is acceptable.');

-- ---------------------------------------------------------------------------
-- Sales orders, customer messages, freight quotes
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCSalesOrder (order_id, customer_id, status, order_value, promised_date, ship_site, carrier, tracking_number, shipment_status, eta_date, delivery_date, created_at, updated_at) VALUES
 ('SO-10422', 'CUST-0042', 'Delivered', 4900.00, DATEADD(DAY, -7, @d), 'DC-2', 'Carrier A', 'TRK-A-884201', 'Delivered', DATEADD(DAY, -1, @d), DATEADD(DAY, -1, @d), DATEADD(DAY, -20, @now), DATEADD(DAY, -1, @now)),
 ('SO-10431', 'CUST-0042', 'Shipped', 1600.00, DATEADD(DAY, 2, @d), 'DC-1', 'Carrier B', 'TRK-B-552310', 'In transit', DATEADD(DAY, 2, @d), NULL, DATEADD(DAY, -4, @now), DATEADD(DAY, -1, @now)),
 ('SO-10440', 'CUST-0042', 'Allocated', 3200.00, DATEADD(DAY, 6, @d), 'DC-2', NULL, NULL, NULL, NULL, NULL, DATEADD(DAY, -2, @now), DATEADD(DAY, -1, @now)),
 ('SO-10500', 'CUST-0077', 'Ready to allocate', 60000.00, DATEADD(DAY, 4, @d), NULL, NULL, NULL, NULL, NULL, NULL, DATEADD(HOUR, -6, @now), DATEADD(HOUR, -6, @now)),
 ('SO-10501', 'CUST-0077', 'Ready to allocate', 2500.00, DATEADD(DAY, 7, @d), NULL, NULL, NULL, NULL, NULL, NULL, DATEADD(HOUR, -3, @now), DATEADD(HOUR, -3, @now)),
 ('SO-10388', 'CUST-0105', 'Cancelled', 900.00, DATEADD(DAY, -10, @d), NULL, NULL, NULL, NULL, NULL, NULL, DATEADD(DAY, -25, @now), DATEADD(DAY, -22, @now));

INSERT INTO dbo.SCSalesOrderLine (order_id, line, sku, qty, price) VALUES
 ('SO-10422', 1, 'SKU-7421', 50, 80.00), ('SO-10422', 2, 'SKU-5530', 20, 45.00),
 ('SO-10431', 1, 'SKU-7421', 20, 80.00),
 ('SO-10440', 1, 'SKU-5530', 40, 80.00),
 ('SO-10500', 1, 'SKU-7421', 600, 100.00),
 ('SO-10501', 1, 'SKU-3310', 250, 10.00),
 ('SO-10388', 1, 'SKU-3310', 90, 10.00);

INSERT INTO dbo.SCCustomerMessage (message_id, order_id, customer_id, direction, received_at, body) VALUES
 ('CMSG-DEMO-1', 'SO-10422', 'CUST-0042', 'Inbound', DATEADD(HOUR, -5, @now), 'Our order SO-10422 arrived yesterday and 5 of the SKU-7421 units are damaged. Where is the order status and how do we return them?');

INSERT INTO dbo.SCFreightQuote (order_id, site, carrier, service, cost, currency, est_delivery_date, quoted_at) VALUES
 ('SO-10500', 'DC-2', 'Carrier A', 'Express', 640.00, 'USD', DATEADD(DAY, 2, @d), DATEADD(HOUR, -5, @now)),
 ('SO-10500', 'DC-2', 'Carrier B', 'Ground', 410.00, 'USD', DATEADD(DAY, 5, @d), DATEADD(HOUR, -5, @now)),
 ('SO-10500', 'DC-2', 'Carrier C', 'Economy', 380.00, 'USD', DATEADD(DAY, 7, @d), DATEADD(HOUR, -5, @now)),
 ('SO-10500', 'DC-1', 'Carrier B', 'Ground', 290.00, 'USD', DATEADD(DAY, 3, @d), DATEADD(HOUR, -5, @now)),
 ('SO-10501', 'DC-1', 'Carrier B', 'Ground', 120.00, 'USD', DATEADD(DAY, 4, @d), DATEADD(HOUR, -2, @now));

-- ---------------------------------------------------------------------------
-- Requisition, quotes, contracts, supplier items, budgets
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCRequisition (req_id, sku, site, qty, need_by, rfq_id, status, created_at) VALUES
 ('REQ-DEMO-1', 'SKU-7421', 'DC-1', 2000, DATEADD(DAY, 25, @d), 'RFQ-1', 'Open', DATEADD(HOUR, -8, @now));

INSERT INTO dbo.SCQuote (rfq_id, supplier_id, sku, unit_price, currency, lead_time_days, valid_until, payment_terms) VALUES
 ('RFQ-1', 'SUP-0418', 'SKU-7421', 5.00, 'USD', 10, DATEADD(DAY, 30, @d), 'Net 30'),
 ('RFQ-1', 'SUP-0193', 'SKU-7421', 5.40, 'USD', 14, DATEADD(DAY, 21, @d), 'Net 45'),
 ('RFQ-2', 'SUP-0207', 'SKU-5530', 7.40, 'USD', 14, DATEADD(DAY, 14, @d), 'Net 30'),
 ('RFQ-3', 'SUP-0300', 'SKU-3310', 2.05, 'USD', 7, DATEADD(DAY, 40, @d), 'Net 30'),
 ('RFQ-0', 'SUP-0418', 'SKU-7421', 4.90, 'USD', 10, DATEADD(DAY, -20, @d), 'Net 30');   -- expired, not returned

INSERT INTO dbo.SCContract (contract_id, supplier_id, sku, contract_price, currency, valid_from, valid_to, terms) VALUES
 ('CON-0007', 'SUP-0418', 'SKU-7421', 4.80, 'USD', DATEADD(DAY, -400, @d), DATEADD(DAY, -35, @d), 'Annual volume agreement, expired'),
 ('CON-0051', 'SUP-0207', 'SKU-5530', 7.10, 'USD', DATEADD(DAY, -120, @d), DATEADD(DAY, 245, @d), 'Net 30, minimum 200 per order'),
 ('CON-0052', 'SUP-0300', 'SKU-5530', 7.25, 'USD', DATEADD(DAY, -60, @d), DATEADD(DAY, 300, @d), 'Net 30, free freight above 500 units'),
 ('CON-0060', 'SUP-0300', 'SKU-3310', 2.05, 'USD', DATEADD(DAY, -200, @d), DATEADD(DAY, 165, @d), 'Net 30');

INSERT INTO dbo.SCSupplierItem (supplier_id, sku, site, is_primary, quoted_lead_time_days, actual_lead_time_days_90d, receipts_90d, last_receipt_date) VALUES
 ('SUP-0418', 'SKU-7421', 'DC-1', 1, 10, 11.2, 6, DATEADD(DAY, -10, @d)),
 ('SUP-0193', 'SKU-7421', 'DC-1', 0, 14, 21.5, 3, DATEADD(DAY, -45, @d)),
 ('SUP-0418', 'SKU-7421', 'DC-2', 0, 10, 11.0, 2, DATEADD(DAY, -20, @d)),
 ('SUP-0193', 'SKU-7421', 'DC-2', 1, 14, 22.4, 4, DATEADD(DAY, -45, @d)),
 ('SUP-0207', 'SKU-5530', 'DC-1', 1, 14, 16.0, 5, DATEADD(DAY, -12, @d)),
 ('SUP-0300', 'SKU-5530', 'DC-1', 0, 7, 7.0, 2, DATEADD(DAY, -30, @d)),
 ('SUP-0300', 'SKU-3310', 'DC-1', 1, 7, 7.0, 8, DATEADD(DAY, -6, @d)),
 ('SUP-0193', 'SKU-3310', 'DC-2', 1, 14, 20.0, 2, DATEADD(DAY, -50, @d));

INSERT INTO dbo.SCBudget (budget_id, category, sku, period_start, period_end, currency, approved_amount, committed_amount, max_unit_price) VALUES
 ('BUD-DEMO-PKG', 'Packaging', NULL, DATEADD(DAY, -47, @d), DATEADD(DAY, 44, @d), 'USD', 500000.00, 210000.00, NULL),   -- category budget, applies to every item
 ('BUD-DEMO-7421', 'Packaging', 'SKU-7421', DATEADD(DAY, -47, @d), DATEADD(DAY, 44, @d), 'USD', 100000.00, 62000.00, 5.00),
 ('BUD-DEMO-5530', 'Components', 'SKU-5530', DATEADD(DAY, -47, @d), DATEADD(DAY, 44, @d), 'USD', 40000.00, 31000.00, 7.50),
 ('BUD-DEMO-OLD', 'Packaging', 'SKU-7421', DATEADD(DAY, -140, @d), DATEADD(DAY, -48, @d), 'USD', 90000.00, 88000.00, 5.20);   -- past period, not returned

-- ---------------------------------------------------------------------------
-- Quality inspections, master data, risk signals
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCInspectionResult (lot_id, characteristic, sku, supplier_id, measured_value, lower_limit, upper_limit, result, inspector, inspected_at) VALUES
 ('LOT-77812', 'CAP-TORQUE', 'SKU-7421', 'SUP-0418', 1.200000, 1.600000, 2.400000, 'FAIL', 'Inspector 1 (synthetic)', DATEADD(MINUTE, 460, CAST(DATEADD(DAY, -9, @d) AS DATETIME2))),
 ('LOT-77812', 'FILL-VOLUME', 'SKU-7421', 'SUP-0418', 500.200000, 495.000000, 505.000000, 'PASS', 'Inspector 1 (synthetic)', DATEADD(MINUTE, 460, CAST(DATEADD(DAY, -9, @d) AS DATETIME2))),
 ('LOT-77790', 'CAP-TORQUE', 'SKU-7421', 'SUP-0418', 1.900000, 1.600000, 2.400000, 'PASS', 'Inspector 2 (synthetic)', DATEADD(DAY, -25, @now)),
 ('LOT-77790', 'FILL-VOLUME', 'SKU-7421', 'SUP-0418', 499.800000, 495.000000, 505.000000, 'PASS', 'Inspector 2 (synthetic)', DATEADD(DAY, -25, @now)),
 ('LOT-77805', 'SEAL-WIDTH', 'SKU-5530', 'SUP-0207', 2.100000, 2.000000, 3.000000, 'PASS', 'Inspector 2 (synthetic)', DATEADD(DAY, -12, @now));

INSERT INTO dbo.SCMasterDataRecord (record_type, record_id, fields_json, transaction_count, updated_at) VALUES
 ('material', 'SKU-9001', '{"description":"Gasket kit 40 mm","base_unit":"EA","planned_lead_time_days":0,"primary_supplier":null,"std_cost":12.00,"plant":"DC-1"}', 14, DATEADD(DAY, -1, @now)),
 ('material', 'SKU-9002', '{"description":"Gasket kit 40mm","base_unit":"EA","planned_lead_time_days":21,"primary_supplier":"SUP-0207","std_cost":12.00,"plant":"DC-1"}', 2, DATEADD(DAY, -1, @now)),
 ('material', 'SKU-7421', '{"description":"Cap assembly 28 mm","base_unit":"EA","planned_lead_time_days":10,"primary_supplier":"SUP-0418","std_cost":19.00,"plant":"DC-1"}', 220, DATEADD(DAY, -1, @now)),
 ('supplier', 'SUP-0193', '{"name":"Supplier B (synthetic)","payment_terms":"Net 45","contact_email":null,"country":"n/a"}', 31, DATEADD(DAY, -1, @now)),
 ('supplier', 'SUP-0418', '{"name":"Supplier A (synthetic)","payment_terms":"Net 30","contact_email":"orders@supplier-a.example","country":"n/a"}', 58, DATEADD(DAY, -1, @now));

INSERT INTO dbo.SCMasterDataIssue (issue_id, record_type, record_id, check_name, detail, duplicate_of, match_score, found_at, resolved_at) VALUES
 ('MDI-DEMO-1', 'material', 'SKU-9001', 'planned lead time is zero', 'Planned lead time is 0 days, the supplier record says 21 days', NULL, NULL, DATEADD(DAY, -1, @now), NULL),
 ('MDI-DEMO-2', 'material', 'SKU-9001', 'primary supplier missing', 'No primary supplier on the source list', NULL, NULL, DATEADD(DAY, -1, @now), NULL),
 ('MDI-DEMO-3', 'material', 'SKU-9001', 'likely duplicate', 'Same description apart from a space', 'SKU-9002', 96.00, DATEADD(DAY, -1, @now), NULL),
 ('MDI-DEMO-4', 'material', 'SKU-9002', 'likely duplicate', 'Same description apart from a space', 'SKU-9001', 96.00, DATEADD(DAY, -1, @now), NULL),
 ('MDI-DEMO-5', 'supplier', 'SUP-0193', 'missing field', 'Contact e-mail is empty', NULL, NULL, DATEADD(DAY, -3, @now), NULL),
 ('MDI-DEMO-6', 'supplier', 'SUP-0193', 'invalid value', 'Payment terms Net 45 differ from the contract (Net 30); resolved after review', NULL, NULL, DATEADD(DAY, -20, @now), DATEADD(DAY, -10, @now));

INSERT INTO dbo.SCRiskSignal (signal_id, supplier_id, signal_type, source, signal_date, summary, severity, ingested_at) VALUES
 ('RS-DEMO-1', 'SUP-0193', 'logistics', 'Port authority notice (synthetic)', DATEADD(DAY, -8, @d), 'Port closure affecting the lanes Supplier B ships on, no reopening date announced', 'High', DATEADD(DAY, -8, @now)),
 ('RS-DEMO-2', 'SUP-0193', 'financial', 'Credit rating feed (synthetic)', DATEADD(DAY, -4, @d), 'Credit outlook lowered from stable to negative', 'Medium', DATEADD(DAY, -4, @now)),
 ('RS-DEMO-3', 'SUP-0193', 'weather', 'Weather service (synthetic)', DATEADD(DAY, -50, @d), 'Storm delayed shipments last quarter (older than the 30 day window)', 'Low', DATEADD(DAY, -50, @now)),
 ('RS-DEMO-4', 'SUP-0207', 'weather', 'Weather service (synthetic)', DATEADD(DAY, -2, @d), 'Heavy rain forecast near the plant for the coming week', 'Low', DATEADD(DAY, -2, @now));

-- ---------------------------------------------------------------------------
-- Engine results: causal runs, negotiation
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCCausalRun (run_id, run_at, target_type, target_id) VALUES
 ('CR-DEMO-1', DATEADD(HOUR, -20, @now), 'late_delivery', 'SO-10422'),
 ('CR-DEMO-2', DATEADD(DAY, -2, @now), 'stockout', 'SKU-7421@DC-1'),
 ('CR-DEMO-2OLD', DATEADD(DAY, -30, @now), 'stockout', 'SKU-7421@DC-1'),   -- older run for the same target, not returned
 ('CR-DEMO-3', DATEADD(DAY, -7, @now), 'late_po', 'PO-450101');

INSERT INTO dbo.SCCausalCause (run_id, rank_no, factor, attribution_pct, evidence) VALUES
 ('CR-DEMO-1', 1, 'Supplier delay', 58.0, 'PO-450101 from SUP-0193 arrived 6 days after its confirmed date'),
 ('CR-DEMO-1', 2, 'Allocation rule', 27.0, 'Order waited 2 days for allocation because the rule held stock for higher priority orders'),
 ('CR-DEMO-1', 3, 'Carrier', 15.0, 'Carrier A transit took 1 day longer than quoted'),
 ('CR-DEMO-2', 1, 'Supply delay', 70.0, 'Open receipts arrived late at DC-1 for three weeks in a row'),
 ('CR-DEMO-2', 2, 'Demand', 30.0, 'Weekly demand ran 40 percent above forecast'),
 ('CR-DEMO-2OLD', 1, 'Demand', 100.0, 'Earlier run, superseded'),
 ('CR-DEMO-3', 1, 'Port closure', 64.0, 'Port serving the supplier plant closed, shipment held'),
 ('CR-DEMO-3', 2, 'Supplier capacity', 36.0, 'Supplier on-time delivery fell to 71 percent over 90 days');

INSERT INTO dbo.SCNegotiation (negotiation_id, supplier_id, sku, target_price, walk_away_price, qty_min, qty_max, latest_delivery, max_rounds, status, opening_price, agreed_price, started_at, updated_at) VALUES
 ('NEG-1001', 'SUP-0418', 'SKU-7421', 4.50, 5.00, 1500, 2000, DATEADD(DAY, 45, @d), 5, 'Agreed', 5.40, 4.50, DATEADD(DAY, -2, @now), DATEADD(HOUR, -4, @now)),
 ('NEG-1002', 'SUP-0207', 'SKU-5530', 7.00, 7.40, 400, 600, DATEADD(DAY, 30, @d), 4, 'Running', 7.90, NULL, DATEADD(DAY, -1, @now), DATEADD(HOUR, -2, @now));

INSERT INTO dbo.SCNegotiationOffer (offer_id, negotiation_id, round_no, party, unit_price, qty, delivery_date, terms, received_at) VALUES
 ('OFF-1001-S1', 'NEG-1001', 1, 'Supplier', 5.40, 2000, DATEADD(DAY, 30, @d), 'Net 30', DATEADD(DAY, -2, @now)),
 ('OFF-1001-A1', 'NEG-1001', 1, 'Agent',    4.60, 2000, DATEADD(DAY, 30, @d), 'Net 30', DATEADD(DAY, -2, @now)),
 ('OFF-1001-S2', 'NEG-1001', 2, 'Supplier', 4.80, 2000, DATEADD(DAY, 30, @d), 'Net 30', DATEADD(DAY, -1, @now)),
 ('OFF-1001-A2', 'NEG-1001', 2, 'Agent',    4.50, 2000, DATEADD(DAY, 30, @d), 'Net 30', DATEADD(DAY, -1, @now)),
 ('OFF-1001-S3', 'NEG-1001', 3, 'Supplier', 4.50, 2000, DATEADD(DAY, 30, @d), 'Net 30', DATEADD(HOUR, -5, @now)),
 ('OFF-1002-S1', 'NEG-1002', 1, 'Supplier', 7.90, 500, DATEADD(DAY, 20, @d), 'Net 30', DATEADD(DAY, -1, @now)),
 ('OFF-1002-S2', 'NEG-1002', 2, 'Supplier', 7.60, 500, DATEADD(DAY, 20, @d), 'Net 30', DATEADD(HOUR, -2, @now));

INSERT INTO dbo.SCNegotiationRecommendation (negotiation_id, offer_id, response, unit_price, qty, delivery_date, terms, utility_buyer, utility_supplier, rounds_remaining, computed_at) VALUES
 ('NEG-1001', 'OFF-1001-S1', 'counter_offer', 4.60, 2000, DATEADD(DAY, 30, @d), 'Net 30', 0.5200, 0.8100, 4, DATEADD(DAY, -2, @now)),
 ('NEG-1001', 'OFF-1001-S2', 'counter_offer', 4.50, 2000, DATEADD(DAY, 30, @d), 'Net 30', 0.6400, 0.7300, 3, DATEADD(DAY, -1, @now)),
 ('NEG-1001', 'OFF-1001-S3', 'accept', 4.50, 2000, DATEADD(DAY, 30, @d), 'Net 30', 0.7000, 0.6800, 2, DATEADD(HOUR, -5, @now)),
 ('NEG-1002', 'OFF-1002-S1', 'counter_offer', 7.10, 500, DATEADD(DAY, 20, @d), 'Net 30', 0.4800, 0.8500, 3, DATEADD(DAY, -1, @now)),
 ('NEG-1002', 'OFF-1002-S2', 'counter_offer', 7.20, 500, DATEADD(DAY, 20, @d), 'Net 30', 0.5500, 0.7600, 2, DATEADD(HOUR, -2, @now));

-- ---------------------------------------------------------------------------
-- Distribution depots: master, status, optimizer runs, plan lines, overrides, exceptions
-- ---------------------------------------------------------------------------
INSERT INTO dbo.SCDepot (depot_id, name, region, depot_type, manager_role) VALUES
 ('D-03', 'Depot 03 (synthetic)', 'North', 'Tank and cylinder', 'Depot manager'),
 ('D-07', 'Depot 07 (synthetic)', 'East', 'Tank and cylinder', 'Depot manager'),
 ('D-12', 'Depot 12 (synthetic)', 'South', 'Cylinder', 'Depot manager'),
 ('D-15', 'Depot 15 (synthetic)', 'West', 'Tank', 'Depot manager');

INSERT INTO dbo.SCDepotStatus (depot_id, product, container_type, tank_level_pct, capacity, unit, full_cylinders, empty_cylinders, days_of_supply, minimum_days_of_supply, open_customer_orders, next_planned_delivery, snapshot_at) VALUES
 ('D-07', 'Propane', 'tank', 18.0, 30000, 'L', NULL, NULL, 2.10, 3.00, 4, DATEADD(DAY, 1, @d), DATEADD(MINUTE, -10, @now)),
 ('D-07', 'Propane', 'cylinder', NULL, NULL, NULL, 40, 120, 4.50, 3.00, 7, DATEADD(DAY, 2, @d), DATEADD(MINUTE, -10, @now)),
 ('D-03', 'Propane', 'tank', 64.0, 20000, 'L', NULL, NULL, 9.40, 3.00, 2, DATEADD(DAY, 5, @d), DATEADD(MINUTE, -10, @now)),
 ('D-03', 'Butane', 'tank', 52.0, 12000, 'L', NULL, NULL, 7.80, 3.00, 1, DATEADD(DAY, 6, @d), DATEADD(MINUTE, -10, @now)),
 ('D-12', 'Propane', 'cylinder', NULL, NULL, NULL, 210, 95, 6.20, 3.00, 5, NULL, DATEADD(MINUTE, -10, @now)),
 ('D-15', 'Propane', 'tank', 45.0, 25000, 'L', NULL, NULL, 6.00, 3.00, 0, DATEADD(DAY, 7, @d), DATEADD(MINUTE, -10, @now));

-- Four earlier runs (adherence history) and the latest run
INSERT INTO dbo.SCPlanRun (run_id, run_at, horizon_days, status, plan_lines, infeasible_lines, written_to_sap_at) VALUES
 ('RUN-DEMO-H1', DATEADD(DAY, -20, @now), 7, 'Completed', 6, 0, DATEADD(DAY, -20, @now)),
 ('RUN-DEMO-H2', DATEADD(DAY, -13, @now), 7, 'Completed', 6, 0, DATEADD(DAY, -13, @now)),
 ('RUN-DEMO-H3', DATEADD(DAY, -6, @now),  7, 'Completed', 6, 0, DATEADD(DAY, -6, @now)),
 ('RUN-DEMO-H4', DATEADD(DAY, -3, @now),  7, 'Completed', 6, 1, DATEADD(DAY, -3, @now)),
 ('RUN-DEMO-L1', DATEADD(HOUR, -2, @now), 7, 'Completed', 5, 1, DATEADD(HOUR, -2, @now));

-- Earlier lines: two per run and depot; D-07 is overridden often, D-03 once, D-12 never
INSERT INTO dbo.SCPlanLine (plan_line_id, run_id, depot_id, product, container_type, plan_date, action_type, qty, unit, source_id, sap_document, line_status)
SELECT 'PL-DEMO-' + r.run_id + '-' + r.depot_id + '-' + CAST(n.n AS VARCHAR(2)), r.run_id, r.depot_id, 'Propane', 'tank',
       DATEADD(DAY, 2, CAST(pr.run_at AS DATE)), 'deliver', 10000, 'L', 'D-01', 'SAP-' + RIGHT(r.run_id, 2) + RIGHT(r.depot_id, 2) + CAST(n.n AS VARCHAR(2)),
       CASE n.n WHEN 1 THEN r.s1 ELSE r.s2 END
  FROM (VALUES
        ('RUN-DEMO-H1', 'D-07', 'Executed', 'Overridden'), ('RUN-DEMO-H2', 'D-07', 'Overridden', 'Overridden'),
        ('RUN-DEMO-H3', 'D-07', 'Executed', 'Overridden'), ('RUN-DEMO-H4', 'D-07', 'Overridden', 'Executed'),
        ('RUN-DEMO-H1', 'D-03', 'Executed', 'Executed'),   ('RUN-DEMO-H2', 'D-03', 'Executed', 'Overridden'),
        ('RUN-DEMO-H3', 'D-03', 'Executed', 'Executed'),   ('RUN-DEMO-H4', 'D-03', 'Executed', 'Executed'),
        ('RUN-DEMO-H1', 'D-12', 'Executed', 'Executed'),   ('RUN-DEMO-H2', 'D-12', 'Executed', 'Executed'),
        ('RUN-DEMO-H3', 'D-12', 'Executed', 'Executed'),   ('RUN-DEMO-H4', 'D-12', 'Executed', 'Executed')
       ) r(run_id, depot_id, s1, s2)
  JOIN dbo.SCPlanRun pr ON pr.run_id = r.run_id
 CROSS JOIN (VALUES (1), (2)) n(n);

-- Latest run: D-07 and D-03 have lines, D-12 and D-15 have none (the view then says so)
INSERT INTO dbo.SCPlanLine (plan_line_id, run_id, depot_id, product, container_type, plan_date, action_type, qty, unit, source_id, sap_document, line_status) VALUES
 ('PL-DEMO-L1-D-07-1', 'RUN-DEMO-L1', 'D-07', 'Propane', 'tank',     DATEADD(DAY, 1, @d), 'deliver',  12000, 'L',   'D-01', 'SAP-90001', 'Written to SAP'),
 ('PL-DEMO-L1-D-07-2', 'RUN-DEMO-L1', 'D-07', 'Propane', 'cylinder', DATEADD(DAY, 2, @d), 'deliver',  60,    'EA',  'D-01', 'SAP-90002', 'Written to SAP'),
 ('PL-DEMO-L1-D-07-3', 'RUN-DEMO-L1', 'D-07', 'Propane', 'cylinder', DATEADD(DAY, 3, @d), 'collect',  80,    'EA',  NULL,   'SAP-90003', 'Written to SAP'),
 ('PL-DEMO-L1-D-03-1', 'RUN-DEMO-L1', 'D-03', 'Propane', 'tank',     DATEADD(DAY, 5, @d), 'deliver',  9000,  'L',   'D-01', 'SAP-90004', 'Written to SAP'),
 ('PL-DEMO-L1-D-03-2', 'RUN-DEMO-L1', 'D-03', 'Butane',  'tank',     DATEADD(DAY, 6, @d), 'deliver',  5000,  'L',   'D-01', NULL,        'Planned');

INSERT INTO dbo.SCPlanOverride (override_id, plan_line_id, depot_id, product, original_qty, new_qty, override_type, reason, overridden_at) VALUES
 ('OVR-DEMO-1', 'PL-DEMO-RUN-DEMO-H1-D-07-2', 'D-07', 'Propane', 10000, 6000, 'changed', 'Customer asked for a later and smaller delivery', DATEADD(DAY, -19, @now)),
 ('OVR-DEMO-2', 'PL-DEMO-RUN-DEMO-H2-D-07-1', 'D-07', 'Propane', 10000, 14000, 'changed', 'Tank ran lower than the telemetry showed, larger delivery needed', DATEADD(DAY, -12, @now)),
 ('OVR-DEMO-3', 'PL-DEMO-RUN-DEMO-H2-D-07-2', 'D-07', 'Propane', 10000, 14000, 'changed', 'Tank ran lower than the telemetry showed, larger delivery needed', DATEADD(DAY, -12, @now)),
 ('OVR-DEMO-4', 'PL-DEMO-RUN-DEMO-H3-D-07-2', 'D-07', 'Propane', 10000, NULL, 'rejected', 'Road closed on the planned day', DATEADD(DAY, -5, @now)),
 ('OVR-DEMO-5', 'PL-DEMO-RUN-DEMO-H4-D-07-1', 'D-07', 'Propane', 10000, 12000, 'changed', 'Tank ran lower than the telemetry showed, larger delivery needed', DATEADD(DAY, -2, @now)),
 ('OVR-DEMO-6', 'PL-DEMO-RUN-DEMO-H2-D-03-2', 'D-03', 'Propane', 10000, 8000, 'changed', 'Depot has less storage room than the plan assumes', DATEADD(DAY, -12, @now)),
 ('OVR-DEMO-7', NULL, 'D-12', 'Propane', NULL, 40, 'added', 'Added a delivery for an urgent customer (older than the 90 day window)', DATEADD(DAY, -120, @now));

INSERT INTO dbo.SCPlanException (exception_id, run_id, depot_id, product, exception_type, detail, raised_at) VALUES
 ('EXC-DEMO-1', 'RUN-DEMO-L1', 'D-07', 'Propane', 'supply_shortfall', 'Source depot D-01 cannot supply the 12000 L needed before day 2', DATEADD(HOUR, -2, @now)),
 ('EXC-DEMO-2', 'RUN-DEMO-H4', 'D-07', 'Propane', 'cylinder_shortage', 'Only 40 full cylinders against 7 open orders', DATEADD(DAY, -3, @now));
GO

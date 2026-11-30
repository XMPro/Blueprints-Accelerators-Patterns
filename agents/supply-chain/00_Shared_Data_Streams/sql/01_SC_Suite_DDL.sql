SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- XMPro Supply Chain Agent Suite: data model behind the shared Data Streams
-- Database: Masterdata. Requires SQL Server 2017 or later, database compatibility level 130 or higher
-- (STRING_AGG, STRING_SPLIT, JSON_VALUE, OPENJSON).
--
-- Part 1  Business staging tables, fed from the site's systems (ERP, WMS, TMS, QMS,
--         MDM, mail, depot telemetry) by collector Data Streams that are site-specific and not included.
-- Part 2  Engine result tables (causal runs, negotiation engine, inventory optimizer plans),
--         written by those engines' integrations.
-- Part 3  Action pipeline: scope and permissions, inbox, requests, approvals, receipts,
--         event outbox, audit log, limits, and the procedures that move a request through
--         its life (received, decided, approved, dispatched, confirmed or failed).
-- Part 4  Tool views (one per lookup tool, each with lookup_key for the tool stream).
-- Part 5  Action decision view (validation and approval limits for every action).
-- Part 6  Observation views (one per agent profile), generated below.
--
-- Times are UTC. Views give text times so the JSON Serializer does not handle DATETIME2.
-- Tables are created only if missing; views and triggers are dropped and re-created.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- Part 1  Business staging tables
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.SCInventory','U') IS NULL
CREATE TABLE dbo.SCInventory (            -- ERP / WMS, every 15 min
    sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL,
    on_hand DECIMAL(18,3) NOT NULL, reserved DECIMAL(18,3) NOT NULL DEFAULT 0,
    available AS (on_hand - reserved),
    open_po_qty DECIMAL(18,3) NOT NULL DEFAULT 0, next_receipt_date DATE NULL,
    std_cost DECIMAL(18,4) NULL,
    below_rop_since DATETIME2 NULL,       -- set by trg_SCInventory_Crossing
    stockout_since  DATETIME2 NULL,       -- set by trg_SCInventory_Crossing
    snapshot_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCInventory PRIMARY KEY (sku, site));

IF OBJECT_ID('dbo.SCPlanningParameter','U') IS NULL
CREATE TABLE dbo.SCPlanningParameter (    -- ERP planning master, daily
    sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL,
    reorder_point DECIMAL(18,3) NOT NULL, safety_stock DECIMAL(18,3) NOT NULL,
    planned_lead_time_days INT NOT NULL, min_order_qty DECIMAL(18,3) NULL, lot_size DECIMAL(18,3) NULL,
    last_changed_at DATETIME2 NULL, last_change_reason NVARCHAR(400) NULL,
    CONSTRAINT PK_SCPlanningParameter PRIMARY KEY (sku, site));

IF OBJECT_ID('dbo.SCDemandHistory','U') IS NULL
CREATE TABLE dbo.SCDemandHistory (        -- ERP sales history and planning forecast, weekly
    sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL, week_start DATE NOT NULL,
    demand DECIMAL(18,3) NOT NULL, forecast DECIMAL(18,3) NOT NULL,
    loaded_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCDemandHistory PRIMARY KEY (sku, site, week_start));

IF OBJECT_ID('dbo.SCSupplier','U') IS NULL
CREATE TABLE dbo.SCSupplier (             -- ERP vendor master plus delivery statistics, daily
    supplier_id NVARCHAR(30) NOT NULL PRIMARY KEY, name NVARCHAR(200) NOT NULL,
    contact_email NVARCHAR(200) NULL, quoted_lead_time_days INT NULL, actual_lead_time_days INT NULL,
    on_time_delivery_pct DECIMAL(5,1) NULL, risk_flag NVARCHAR(10) NULL,   -- None | Low | Medium | High | Critical
    updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCPurchaseOrder','U') IS NULL
CREATE TABLE dbo.SCPurchaseOrder (        -- ERP purchasing, every 15 min
    po_number NVARCHAR(30) NOT NULL, line INT NOT NULL,
    supplier_id NVARCHAR(30) NOT NULL, sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL,
    qty DECIMAL(18,3) NOT NULL, unit_price DECIMAL(18,4) NOT NULL,
    requested_date DATE NOT NULL, confirmed_date DATE NULL, confirmed_qty DECIMAL(18,3) NULL,
    status NVARCHAR(20) NOT NULL,         -- Open | Confirmed | Changed | Received | Cancelled
    sent_at DATETIME2 NULL, confirmation_due_at DATETIME2 NULL,   -- sent_at + agreed reply window
    updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCPurchaseOrder PRIMARY KEY (po_number, line));

IF OBJECT_ID('dbo.SCSupplierMessage','U') IS NULL
CREATE TABLE dbo.SCSupplierMessage (      -- purchasing mailbox or supplier portal, every 5 min
    message_id NVARCHAR(60) NOT NULL PRIMARY KEY, po_number NVARCHAR(30) NOT NULL, supplier_id NVARCHAR(30) NOT NULL,
    direction NVARCHAR(10) NOT NULL,      -- Inbound | Outbound
    received_at DATETIME2 NOT NULL, subject NVARCHAR(300) NULL, body NVARCHAR(MAX) NOT NULL);

IF OBJECT_ID('dbo.SCSalesOrder','U') IS NULL
CREATE TABLE dbo.SCSalesOrder (           -- ERP sales plus TMS tracking, every 15 min
    order_id NVARCHAR(30) NOT NULL PRIMARY KEY, customer_id NVARCHAR(30) NOT NULL,
    status NVARCHAR(30) NOT NULL,         -- Ready to allocate | Allocated | Shipped | Delivered | Cancelled
    order_value DECIMAL(18,2) NOT NULL, promised_date DATE NOT NULL,
    ship_site NVARCHAR(20) NULL, carrier NVARCHAR(60) NULL, tracking_number NVARCHAR(60) NULL,
    shipment_status NVARCHAR(30) NULL, eta_date DATE NULL, delivery_date DATE NULL,
    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCSalesOrderLine','U') IS NULL
CREATE TABLE dbo.SCSalesOrderLine (
    order_id NVARCHAR(30) NOT NULL, line INT NOT NULL, sku NVARCHAR(50) NOT NULL,
    qty DECIMAL(18,3) NOT NULL, price DECIMAL(18,4) NOT NULL,
    CONSTRAINT PK_SCSalesOrderLine PRIMARY KEY (order_id, line));

IF OBJECT_ID('dbo.SCCustomerMessage','U') IS NULL
CREATE TABLE dbo.SCCustomerMessage (      -- customer service mailbox or portal, every 5 min
    message_id NVARCHAR(60) NOT NULL PRIMARY KEY, order_id NVARCHAR(30) NULL, customer_id NVARCHAR(30) NOT NULL,
    direction NVARCHAR(10) NOT NULL, received_at DATETIME2 NOT NULL, body NVARCHAR(MAX) NOT NULL);

IF OBJECT_ID('dbo.SCFreightQuote','U') IS NULL
CREATE TABLE dbo.SCFreightQuote (         -- TMS or carrier rate API, on order release
    order_id NVARCHAR(30) NOT NULL, site NVARCHAR(20) NOT NULL, carrier NVARCHAR(60) NOT NULL, service NVARCHAR(60) NOT NULL,
    cost DECIMAL(18,2) NOT NULL, currency NCHAR(3) NOT NULL, est_delivery_date DATE NOT NULL,
    quoted_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCFreightQuote PRIMARY KEY (order_id, site, carrier, service));

IF OBJECT_ID('dbo.SCRequisition','U') IS NULL
CREATE TABLE dbo.SCRequisition (          -- ERP requisitions, including released replenishment requests
    req_id NVARCHAR(30) NOT NULL PRIMARY KEY, sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL,
    qty DECIMAL(18,3) NOT NULL, need_by DATE NOT NULL, rfq_id NVARCHAR(30) NULL,
    status NVARCHAR(20) NOT NULL DEFAULT 'Open', created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCQuote','U') IS NULL
CREATE TABLE dbo.SCQuote (                -- sourcing tool or ERP RFQ, on receipt
    rfq_id NVARCHAR(30) NOT NULL, supplier_id NVARCHAR(30) NOT NULL, sku NVARCHAR(50) NOT NULL,
    unit_price DECIMAL(18,4) NOT NULL, currency NCHAR(3) NOT NULL, lead_time_days INT NOT NULL,
    valid_until DATE NOT NULL, payment_terms NVARCHAR(60) NULL,
    item_revision NVARCHAR(10) NULL,      -- drawing or specification revision the supplier quoted against (v1.7)
    CONSTRAINT PK_SCQuote PRIMARY KEY (rfq_id, supplier_id, sku));
IF COL_LENGTH('dbo.SCQuote', 'item_revision') IS NULL ALTER TABLE dbo.SCQuote ADD item_revision NVARCHAR(10) NULL;

IF OBJECT_ID('dbo.SCContract','U') IS NULL
CREATE TABLE dbo.SCContract (             -- contract management or ERP, daily
    contract_id NVARCHAR(30) NOT NULL, supplier_id NVARCHAR(30) NOT NULL, sku NVARCHAR(50) NOT NULL,
    contract_price DECIMAL(18,4) NOT NULL, currency NCHAR(3) NOT NULL, valid_from DATE NOT NULL, valid_to DATE NOT NULL,
    terms NVARCHAR(400) NULL, CONSTRAINT PK_SCContract PRIMARY KEY (contract_id, sku));

IF OBJECT_ID('dbo.SCInspectionResult','U') IS NULL
CREATE TABLE dbo.SCInspectionResult (     -- QMS or LIMS, on result
    lot_id NVARCHAR(40) NOT NULL, characteristic NVARCHAR(100) NOT NULL, sku NVARCHAR(50) NOT NULL, supplier_id NVARCHAR(30) NULL,
    measured_value DECIMAL(18,6) NULL, lower_limit DECIMAL(18,6) NULL, upper_limit DECIMAL(18,6) NULL,
    result NVARCHAR(4) NOT NULL,          -- PASS | FAIL
    inspector NVARCHAR(100) NULL, inspected_at DATETIME2 NOT NULL,
    CONSTRAINT PK_SCInspectionResult PRIMARY KEY (lot_id, characteristic));

IF OBJECT_ID('dbo.SCMasterDataRecord','U') IS NULL
CREATE TABLE dbo.SCMasterDataRecord (     -- ERP or MDM material and vendor masters, daily
    record_type NVARCHAR(10) NOT NULL, record_id NVARCHAR(50) NOT NULL, fields_json NVARCHAR(MAX) NOT NULL,
    transaction_count INT NOT NULL DEFAULT 0, updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCMasterDataRecord PRIMARY KEY (record_type, record_id));

IF OBJECT_ID('dbo.SCMasterDataIssue','U') IS NULL
CREATE TABLE dbo.SCMasterDataIssue (      -- data quality rules job (site rules), daily
    issue_id NVARCHAR(60) NOT NULL PRIMARY KEY, record_type NVARCHAR(10) NOT NULL, record_id NVARCHAR(50) NOT NULL,
    check_name NVARCHAR(100) NOT NULL, detail NVARCHAR(400) NULL, duplicate_of NVARCHAR(50) NULL, match_score DECIMAL(5,2) NULL,
    found_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), resolved_at DATETIME2 NULL);

IF OBJECT_ID('dbo.SCRiskSignal','U') IS NULL
CREATE TABLE dbo.SCRiskSignal (           -- risk data provider, news or weather feeds, hourly
    signal_id NVARCHAR(60) NOT NULL PRIMARY KEY, supplier_id NVARCHAR(30) NOT NULL,
    signal_type NVARCHAR(20) NOT NULL,    -- financial | weather | geopolitical | logistics | quality
    source NVARCHAR(100) NOT NULL, signal_date DATE NOT NULL, summary NVARCHAR(1000) NOT NULL,
    severity NVARCHAR(10) NOT NULL, ingested_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCDepot','U') IS NULL
CREATE TABLE dbo.SCDepot (                -- distribution network master (ERP), daily
    depot_id NVARCHAR(30) NOT NULL PRIMARY KEY, name NVARCHAR(200) NOT NULL, region NVARCHAR(60) NOT NULL,
    depot_type NVARCHAR(30) NULL, manager_role NVARCHAR(60) NULL);

IF OBJECT_ID('dbo.SCDepotStatus','U') IS NULL
CREATE TABLE dbo.SCDepotStatus (          -- tank telemetry and cylinder counts (ERP, WMS, telemetry), every 15 min
    depot_id NVARCHAR(30) NOT NULL, product NVARCHAR(50) NOT NULL, container_type NVARCHAR(10) NOT NULL,  -- tank | cylinder
    tank_level_pct DECIMAL(5,1) NULL, capacity DECIMAL(18,3) NULL, unit NVARCHAR(10) NULL,
    full_cylinders INT NULL, empty_cylinders INT NULL,
    days_of_supply DECIMAL(9,2) NOT NULL, minimum_days_of_supply DECIMAL(9,2) NOT NULL,
    open_customer_orders INT NOT NULL DEFAULT 0, next_planned_delivery DATE NULL,
    low_supply_since DATETIME2 NULL,      -- set by trg_SCDepotStatus_Low
    snapshot_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCDepotStatus PRIMARY KEY (depot_id, product, container_type));

-- ---------------------------------------------------------------------------
-- Part 2  Engine result tables
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.SCCausalRun','U') IS NULL
CREATE TABLE dbo.SCCausalRun (            -- causal engine, one run per disruption
    run_id NVARCHAR(60) NOT NULL PRIMARY KEY, run_at DATETIME2 NOT NULL,
    target_type NVARCHAR(20) NOT NULL,    -- late_po | stockout | late_delivery
    target_id NVARCHAR(80) NOT NULL);     -- po_number | sku@site | order_id

IF OBJECT_ID('dbo.SCCausalCause','U') IS NULL
CREATE TABLE dbo.SCCausalCause (
    run_id NVARCHAR(60) NOT NULL, rank_no INT NOT NULL, factor NVARCHAR(100) NOT NULL,
    attribution_pct DECIMAL(5,1) NOT NULL, evidence NVARCHAR(1000) NULL,
    CONSTRAINT PK_SCCausalCause PRIMARY KEY (run_id, rank_no));

IF OBJECT_ID('dbo.SCNegotiation','U') IS NULL
CREATE TABLE dbo.SCNegotiation (          -- created from start-negotiation, updated by the engine integration
    negotiation_id NVARCHAR(30) NOT NULL PRIMARY KEY, supplier_id NVARCHAR(30) NOT NULL, sku NVARCHAR(50) NOT NULL,
    target_price DECIMAL(18,4) NOT NULL, walk_away_price DECIMAL(18,4) NOT NULL,
    qty_min DECIMAL(18,3) NOT NULL, qty_max DECIMAL(18,3) NOT NULL, latest_delivery DATE NOT NULL, max_rounds INT NOT NULL,
    status NVARCHAR(20) NOT NULL DEFAULT 'Running',   -- Running | Agreed | Ended
    opening_price DECIMAL(18,4) NULL, agreed_price DECIMAL(18,4) NULL,
    started_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCNegotiationOffer','U') IS NULL
CREATE TABLE dbo.SCNegotiationOffer (     -- supplier offers (portal or mail) and agent counter-offers
    offer_id NVARCHAR(40) NOT NULL PRIMARY KEY, negotiation_id NVARCHAR(30) NOT NULL, round_no INT NOT NULL,
    party NVARCHAR(10) NOT NULL,          -- Supplier | Agent
    unit_price DECIMAL(18,4) NOT NULL, qty DECIMAL(18,3) NOT NULL, delivery_date DATE NOT NULL, terms NVARCHAR(400) NULL,
    received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCNegotiationRecommendation','U') IS NULL
CREATE TABLE dbo.SCNegotiationRecommendation (   -- negotiation engine output, one per supplier offer
    negotiation_id NVARCHAR(30) NOT NULL, offer_id NVARCHAR(40) NOT NULL PRIMARY KEY,
    response NVARCHAR(20) NOT NULL,       -- counter_offer | accept | end
    unit_price DECIMAL(18,4) NULL, qty DECIMAL(18,3) NULL, delivery_date DATE NULL, terms NVARCHAR(400) NULL,
    utility_buyer DECIMAL(9,4) NULL, utility_supplier DECIMAL(9,4) NULL, rounds_remaining INT NULL,
    computed_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCPlanRun','U') IS NULL
CREATE TABLE dbo.SCPlanRun (              -- short-term inventory optimizer, one row per run
    run_id NVARCHAR(40) NOT NULL PRIMARY KEY, run_at DATETIME2 NOT NULL, horizon_days INT NOT NULL,
    status NVARCHAR(20) NOT NULL,         -- Completed | Partial | Failed
    plan_lines INT NOT NULL DEFAULT 0, infeasible_lines INT NOT NULL DEFAULT 0, written_to_sap_at DATETIME2 NULL);

IF OBJECT_ID('dbo.SCPlanLine','U') IS NULL
CREATE TABLE dbo.SCPlanLine (             -- optimizer plan lines, as written to SAP
    plan_line_id NVARCHAR(40) NOT NULL PRIMARY KEY, run_id NVARCHAR(40) NOT NULL, depot_id NVARCHAR(30) NOT NULL,
    product NVARCHAR(50) NOT NULL, container_type NVARCHAR(10) NOT NULL, plan_date DATE NOT NULL,
    action_type NVARCHAR(20) NOT NULL,    -- deliver | collect | transfer_in | transfer_out | fill
    qty DECIMAL(18,3) NOT NULL, unit NVARCHAR(10) NOT NULL, source_id NVARCHAR(30) NULL, sap_document NVARCHAR(30) NULL,
    line_status NVARCHAR(20) NOT NULL DEFAULT 'Planned');   -- Planned | Written to SAP | Overridden | Executed

IF OBJECT_ID('dbo.SCPlanOverride','U') IS NULL
CREATE TABLE dbo.SCPlanOverride (         -- changes depot managers make to plan lines in SAP
    override_id NVARCHAR(40) NOT NULL PRIMARY KEY, plan_line_id NVARCHAR(40) NULL, depot_id NVARCHAR(30) NOT NULL,
    product NVARCHAR(50) NOT NULL, original_qty DECIMAL(18,3) NULL, new_qty DECIMAL(18,3) NULL,
    override_type NVARCHAR(10) NOT NULL,  -- changed | rejected | added
    reason NVARCHAR(400) NULL, overridden_at DATETIME2 NOT NULL);

IF OBJECT_ID('dbo.SCPlanException','U') IS NULL
CREATE TABLE dbo.SCPlanException (        -- lines the optimizer could not plan, or shortfalls it flagged
    exception_id NVARCHAR(40) NOT NULL PRIMARY KEY, run_id NVARCHAR(40) NOT NULL, depot_id NVARCHAR(30) NOT NULL,
    product NVARCHAR(50) NOT NULL, exception_type NVARCHAR(40) NOT NULL,   -- infeasible | supply_shortfall | cylinder_shortage | urgent_order
    detail NVARCHAR(1000) NULL, raised_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());


-- Budgets, supplier-item lead times and coordinated team responses
IF OBJECT_ID('dbo.SCBudget','U') IS NULL
CREATE TABLE dbo.SCBudget (               -- ERP or planning tool: approved spend per category and period, daily
    budget_id NVARCHAR(40) NOT NULL PRIMARY KEY, category NVARCHAR(60) NOT NULL, sku NVARCHAR(50) NULL,
    period_start DATE NOT NULL, period_end DATE NOT NULL, currency NCHAR(3) NOT NULL,
    approved_amount DECIMAL(18,2) NOT NULL, committed_amount DECIMAL(18,2) NOT NULL DEFAULT 0,
    max_unit_price DECIMAL(18,4) NULL,    -- optional ceiling for negotiated unit prices
    updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCSupplierItem','U') IS NULL
CREATE TABLE dbo.SCSupplierItem (         -- ERP source list / purchasing info records plus receipt history, daily
    supplier_id NVARCHAR(30) NOT NULL, sku NVARCHAR(50) NOT NULL, site NVARCHAR(20) NOT NULL,
    is_primary BIT NOT NULL DEFAULT 0, quoted_lead_time_days INT NULL,
    actual_lead_time_days_90d DECIMAL(9,1) NULL, receipts_90d INT NOT NULL DEFAULT 0, last_receipt_date DATE NULL,
    updated_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_SCSupplierItem PRIMARY KEY (supplier_id, sku, site));

IF OBJECT_ID('dbo.SCResponseCase','U') IS NULL
CREATE TABLE dbo.SCResponseCase (         -- written when the Control Tower Coordinator's record-team-response is released
    case_id NVARCHAR(100) NOT NULL PRIMARY KEY,      -- the action's entry_id
    team_id NVARCHAR(100) NOT NULL, subject_type NVARCHAR(20) NOT NULL,   -- sku_site | order | po | supplier
    subject_id NVARCHAR(100) NOT NULL, response NVARCHAR(40) NOT NULL,     -- replenish | renegotiate | reallocate | change_parameters | hold
    owner_agent NVARCHAR(100) NOT NULL,   -- the specialist agent that carries out the response
    status NVARCHAR(10) NOT NULL DEFAULT 'Open',     -- Open | Closed
    opened_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), closes_at DATETIME2 NOT NULL, note NVARCHAR(400) NULL);

-- ---------------------------------------------------------------------------
-- Part 3  Action pipeline tables
--
-- Life of an agent action (one row in dbo.SCActionRequest):
--   RECEIVED -> REFUSED                                   (checks failed; agent told, re-plans)
--   RECEIVED -> RELEASED -> DISPATCHED -> CONFIRMED | FAILED | UNKNOWN
--   RECEIVED -> PENDING_APPROVAL -> APPROVED -> DISPATCHED -> ...
--                                -> REJECTED | EXPIRED
--                                -> (CHANGED) RECEIVED again with the person's values, re-checked
-- RELEASED and APPROVED mean "allowed and handed to the site integration", not "done".
-- Only CONFIRMED means the change was made in the customer's system.
--
-- Every state change is made by a procedure in one transaction, which also writes
-- dbo.SCAuditLog and an event to the outbox dbo.SCActionEvent. Data Streams only
-- move messages: they never decide.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.SCSetting','U') IS NULL
CREATE TABLE dbo.SCSetting (              -- pipeline settings, maintained by the business
    name NVARCHAR(60) NOT NULL PRIMARY KEY, value NVARCHAR(200) NOT NULL, note NVARCHAR(200) NULL);
GO
IF NOT EXISTS (SELECT 1 FROM dbo.SCSetting)
INSERT INTO dbo.SCSetting (name, value, note) VALUES
 ('approval_hours',        '24', 'An approval card not decided within this many hours expires'),
 ('outcome_timeout_hours', '24', 'A dispatched action with no confirmation within this many hours becomes UNKNOWN'),
 ('currency',              'USD', 'Currency of value limits; prices in another currency are refused');
GO

IF OBJECT_ID('dbo.SCTeamScope','U') IS NULL
CREATE TABLE dbo.SCTeamScope (            -- MAGS teams whose actions this pipeline accepts
    team_id NVARCHAR(100) NOT NULL PRIMARY KEY,
    reply_topic_prefix NVARCHAR(200) NULL, -- reply_to must start with this; NULL = not checked
    active BIT NOT NULL DEFAULT 1);

IF OBJECT_ID('dbo.SCTeamAgent','U') IS NULL
CREATE TABLE dbo.SCTeamAgent (            -- agents of each team; an action is accepted only from a listed agent
    team_id NVARCHAR(100) NOT NULL, agent_id NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_SCTeamAgent PRIMARY KEY (team_id, agent_id));

IF OBJECT_ID('dbo.SCActionPermission','U') IS NULL
CREATE TABLE dbo.SCActionPermission (     -- which actions each team's agents may request
    team_id NVARCHAR(100) NOT NULL, action_name NVARCHAR(60) NOT NULL,
    CONSTRAINT PK_SCActionPermission PRIMARY KEY (team_id, action_name));

IF OBJECT_ID('dbo.SCApprover','U') IS NULL
CREATE TABLE dbo.SCApprover (             -- people allowed to decide approval cards, by role
    user_name NVARCHAR(100) NOT NULL, approver_role NVARCHAR(40) NOT NULL,
    CONSTRAINT PK_SCApprover PRIMARY KEY (user_name, approver_role));

IF OBJECT_ID('dbo.SCActionInbox','U') IS NULL
CREATE TABLE dbo.SCActionInbox (          -- written by Stream 15, one row per MQTT message received
    inbox_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    topic NVARCHAR(300) NULL, team_id NVARCHAR(100) NULL, topic_agent NVARCHAR(100) NULL,
    action_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL, plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NULL, reply_to NVARCHAR(300) NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    parameters_json NVARCHAR(MAX) NULL,
    state NVARCHAR(20) NOT NULL DEFAULT 'NEW',   -- NEW | ACCEPTED | DUPLICATE | OUT_OF_SCOPE | INVALID
    note NVARCHAR(400) NULL);

IF OBJECT_ID('dbo.SCActionRequest','U') IS NULL
CREATE TABLE dbo.SCActionRequest (
    entry_id NVARCHAR(100) NOT NULL PRIMARY KEY,   -- MAGS action id; also the idempotency key
    team_id NVARCHAR(100) NOT NULL, agent_id NVARCHAR(100) NOT NULL, plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NOT NULL, reply_to NVARCHAR(300) NULL,
    parameters_json NVARCHAR(MAX) NOT NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    revision INT NOT NULL DEFAULT 1,      -- +1 each time a person changes the values
    changed_by NVARCHAR(100) NULL,        -- the approver who changed the values (revision > 1)
    dedupe_key NVARCHAR(200) NULL,        -- what makes two requests the same (e.g. sku@site); see usp_SCActionIntake
    status NVARCHAR(20) NOT NULL DEFAULT 'RECEIVED',
        -- RECEIVED | REFUSED | RELEASED | PENDING_APPROVAL | APPROVED | REJECTED | EXPIRED
        -- | DISPATCHED | CONFIRMED | FAILED | UNKNOWN
    result NVARCHAR(400) NULL, approver_role NVARCHAR(40) NULL, approval_expires_at DATETIME2 NULL,
    external_ref NVARCHAR(100) NULL,      -- the document number in the customer's system (from the receipt)
    received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), decided_at DATETIME2 NULL,
    dispatched_at DATETIME2 NULL, outcome_at DATETIME2 NULL, updated_at DATETIME2 NULL);
GO
-- Two open requests for the same thing cannot exist: enforced by the database, not by a lookup.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_SCActionRequest_Open')
CREATE UNIQUE INDEX UX_SCActionRequest_Open ON dbo.SCActionRequest (action_name, dedupe_key)
    WHERE dedupe_key IS NOT NULL AND status IN ('RELEASED', 'PENDING_APPROVAL', 'APPROVED', 'DISPATCHED');
GO

IF OBJECT_ID('dbo.SCApproval','U') IS NULL
CREATE TABLE dbo.SCApproval (             -- one card per approval-gated request revision; decided in the approvals app
    approval_id NVARCHAR(60) NOT NULL PRIMARY KEY, entry_id NVARCHAR(100) NOT NULL, revision INT NOT NULL,
    agent_id NVARCHAR(100) NOT NULL, action_name NVARCHAR(60) NOT NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    parameters_json NVARCHAR(MAX) NOT NULL,   -- the values the person is deciding on
    approver_role NVARCHAR(40) NOT NULL, expires_at DATETIME2 NOT NULL,
    state NVARCHAR(10) NOT NULL DEFAULT 'PENDING',  -- PENDING | DECIDED | EXPIRED | VOID
    -- written by the approvals app:
    decision NVARCHAR(20) NULL,           -- APPROVED | CHANGED | REJECTED (anything else is refused)
    changed_parameters_json NVARCHAR(MAX) NULL,   -- CHANGED only: JSON object of the parameters the person changed
    decision_note NVARCHAR(MAX) NULL, decided_by NVARCHAR(100) NULL, decided_at DATETIME2 NULL,
    -- written by usp_SCApplyApproval when a decision cannot be applied:
    decision_error NVARCHAR(400) NULL,
    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.SCActionReceipt','U') IS NULL
CREATE TABLE dbo.SCActionReceipt (        -- written by Stream 17 from the site integration
    receipt_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    entry_id NVARCHAR(100) NOT NULL, receipt_type NVARCHAR(20) NOT NULL,   -- DISPATCHED | CONFIRMED | FAILED
    external_ref NVARCHAR(100) NULL, detail NVARCHAR(1000) NULL,
    state NVARCHAR(10) NOT NULL DEFAULT 'NEW',   -- NEW | APPLIED | REJECTED
    note NVARCHAR(400) NULL);

IF OBJECT_ID('dbo.SCActionEvent','U') IS NULL
CREATE TABLE dbo.SCActionEvent (          -- outbox: written in the same transaction as each state change
    event_seq BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    event_type NVARCHAR(20) NOT NULL,     -- DECIDED | APPROVAL_DECIDED | DISPATCHED | OUTCOME | EXPIRED
    entry_id NVARCHAR(100) NOT NULL, team_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NULL, reply_to NVARCHAR(300) NULL, headline NVARCHAR(300) NULL,
    req_status NVARCHAR(20) NOT NULL, mags_status NVARCHAR(20) NULL,   -- MAGS action status for DECIDED replies
    result NVARCHAR(400) NULL,
    published_at DATETIME2 NULL);         -- set by Stream 16 after the reply is sent (DECIDED events only)

IF OBJECT_ID('dbo.SCAuditLog','U') IS NULL
CREATE TABLE dbo.SCAuditLog (             -- one row per state change, written by the procedures
    audit_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, audit_timestamp DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    entry_id NVARCHAR(100) NOT NULL, revision INT NULL, team_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL,
    plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL, action_name NVARCHAR(60) NULL,
    from_status NVARCHAR(20) NULL, to_status NVARCHAR(20) NOT NULL, result NVARCHAR(400) NULL,
    actor NVARCHAR(100) NOT NULL,         -- pipeline | approver user name | site integration
    parameters_json NVARCHAR(MAX) NULL);

IF OBJECT_ID('dbo.SCLimit','U') IS NULL
CREATE TABLE dbo.SCLimit (                -- approval limits per action, maintained by the business
    action_name NVARCHAR(60) NOT NULL PRIMARY KEY, value_limit DECIMAL(18,2) NULL,
    approver_role NVARCHAR(40) NOT NULL, note NVARCHAR(200) NULL);
GO

IF NOT EXISTS (SELECT 1 FROM dbo.SCLimit)
INSERT INTO dbo.SCLimit (action_name, value_limit, approver_role, note) VALUES
 ('create-replenishment-request', 25000, 'Planner',          'Above this order value a planner approves'),
 ('create-purchase-order-draft',  50000, 'Buyer',            'Above this PO value, or a High/Critical supplier risk flag'),
 ('allocate-order',               100000,'Supervisor',       'Above this order value, or a short order'),
 ('record-supplier-response',     NULL,  'Buyer',            'Changes and rejections always'),
 ('propose-quality-hold',         NULL,  'Quality',          'Always'),
 ('propose-master-data-correction',NULL, 'Data owner',       'Always'),
 ('propose-planning-change',      NULL,  'Planner',          'Always'),
 ('accept-offer',                 NULL,  'Buyer',            'Outside the negotiation limits'),
 ('create-return',                1000,  'Customer service', 'Above this return value'),
 ('propose-plan-adjustment',      10,    'Planner',          'Quantity tolerance in percent of the planned line; beyond it, or any date or source change, a planner approves'),
 ('start-negotiation',            NULL,  'Buyer',            'Limits outside the approved budget'),
 ('record-team-response',         NULL,  'Supply chain lead','Specialist actions that conflict with an open coordinated response');
GO

-- Inventory crossings drive the replenishment and causal inventory events
IF OBJECT_ID('dbo.trg_SCInventory_Crossing','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCInventory_Crossing;
GO
CREATE TRIGGER dbo.trg_SCInventory_Crossing ON dbo.SCInventory AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE i SET
        below_rop_since = CASE WHEN i.available + i.open_po_qty < p.reorder_point
                               THEN COALESCE(i.below_rop_since, SYSUTCDATETIME()) ELSE NULL END,
        stockout_since  = CASE WHEN i.available <= 0 THEN COALESCE(i.stockout_since, SYSUTCDATETIME()) ELSE NULL END
      FROM dbo.SCInventory i
      JOIN inserted n ON n.sku = i.sku AND n.site = i.site
      LEFT JOIN dbo.SCPlanningParameter p ON p.sku = i.sku AND p.site = i.site;
END;
GO

-- Depot low-supply crossing drives the distribution planning events
IF OBJECT_ID('dbo.trg_SCDepotStatus_Low','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCDepotStatus_Low;
GO
CREATE TRIGGER dbo.trg_SCDepotStatus_Low ON dbo.SCDepotStatus AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE d SET low_supply_since = CASE WHEN d.days_of_supply < d.minimum_days_of_supply
                                         THEN COALESCE(d.low_supply_since, SYSUTCDATETIME()) ELSE NULL END
      FROM dbo.SCDepotStatus d JOIN inserted n ON n.depot_id = d.depot_id AND n.product = d.product AND n.container_type = d.container_type;
END;
GO

-- ---------------------------------------------------------------------------
-- Part 4  Tool views (lookup_key is what the tool stream filters on)
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_SC_InventoryLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_InventoryLookup;
GO
CREATE VIEW dbo.vw_SC_InventoryLookup AS
SELECT i.sku AS lookup_key, i.site, i.on_hand, i.reserved, i.available, COALESCE(p.reorder_point, 0) AS reorder_point,
       COALESCE(p.safety_stock, 0) AS safety_stock, i.open_po_qty,
       COALESCE(CONVERT(VARCHAR(10), i.next_receipt_date, 120), '') AS next_receipt_date,
       CONVERT(VARCHAR(19), i.snapshot_at, 120) AS snapshot_utc
  FROM dbo.SCInventory i LEFT JOIN dbo.SCPlanningParameter p ON p.sku = i.sku AND p.site = i.site;
GO

IF OBJECT_ID('dbo.vw_SC_PurchaseOrderLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_PurchaseOrderLookup;
GO
CREATE VIEW dbo.vw_SC_PurchaseOrderLookup AS
WITH po AS (
    SELECT po_number, line, supplier_id, sku, site, qty, unit_price,
           CONVERT(VARCHAR(10), requested_date, 120) AS requested_date,
           COALESCE(CONVERT(VARCHAR(10), confirmed_date, 120), '') AS confirmed_date,
           COALESCE(confirmed_qty, 0) AS confirmed_qty,
           CASE WHEN status IN ('Open','Confirmed','Changed') AND COALESCE(confirmed_date, requested_date) < CAST(SYSUTCDATETIME() AS DATE)
                THEN 'Late' ELSE status END AS status,
           CASE WHEN status IN ('Open','Confirmed','Changed')
                THEN DATEDIFF(DAY, COALESCE(confirmed_date, requested_date), CAST(SYSUTCDATETIME() AS DATE)) ELSE 0 END AS days_late
      FROM dbo.SCPurchaseOrder WHERE status <> 'Cancelled')
SELECT po_number AS lookup_key, * FROM po
UNION ALL SELECT sku, * FROM po WHERE status <> 'Received'
UNION ALL SELECT supplier_id, * FROM po WHERE status <> 'Received';
GO

IF OBJECT_ID('dbo.vw_SC_SalesOrderLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_SalesOrderLookup;
GO
CREATE VIEW dbo.vw_SC_SalesOrderLookup AS
WITH so AS (
    SELECT o.order_id, o.customer_id, o.status, o.order_value, CONVERT(VARCHAR(10), o.promised_date, 120) AS promised_date,
           COALESCE(o.ship_site, '') AS ship_site, COALESCE(o.carrier, '') AS carrier, COALESCE(o.tracking_number, '') AS tracking_number,
           COALESCE(o.shipment_status, '') AS shipment_status, COALESCE(CONVERT(VARCHAR(10), o.eta_date, 120), '') AS eta_date,
           COALESCE(CONVERT(VARCHAR(10), o.delivery_date, 120), '') AS delivery_date,
           COALESCE((SELECT l.line, l.sku, l.qty, l.price FROM dbo.SCSalesOrderLine l WHERE l.order_id = o.order_id FOR JSON PATH), '[]') AS lines_json
      FROM dbo.SCSalesOrder o)
SELECT order_id AS lookup_key, * FROM so
UNION ALL SELECT customer_id, * FROM so WHERE status NOT IN ('Delivered','Cancelled');
GO

IF OBJECT_ID('dbo.vw_SC_SupplierLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_SupplierLookup;
GO
CREATE VIEW dbo.vw_SC_SupplierLookup AS
SELECT s.supplier_id AS lookup_key, s.name, COALESCE(s.contact_email, '') AS contact_email,
       COALESCE(s.on_time_delivery_pct, 0) AS on_time_delivery_pct, COALESCE(s.quoted_lead_time_days, 0) AS quoted_lead_time_days,
       COALESCE(s.actual_lead_time_days, 0) AS actual_lead_time_days,
       (SELECT COUNT(DISTINCT p.po_number) FROM dbo.SCPurchaseOrder p WHERE p.supplier_id = s.supplier_id AND p.status IN ('Open','Confirmed','Changed')) AS open_po_count,
       (SELECT COUNT(DISTINCT p.po_number) FROM dbo.SCPurchaseOrder p WHERE p.supplier_id = s.supplier_id AND p.status IN ('Open','Confirmed','Changed')
           AND COALESCE(p.confirmed_date, p.requested_date) < CAST(SYSUTCDATETIME() AS DATE)) AS late_po_count,
       COALESCE(s.risk_flag, 'None') AS risk_flags
  FROM dbo.SCSupplier s;
GO

IF OBJECT_ID('dbo.vw_SC_SupplierMessageLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_SupplierMessageLookup;
GO
CREATE VIEW dbo.vw_SC_SupplierMessageLookup AS
SELECT m.po_number AS lookup_key, m.message_id, m.direction, CONVERT(VARCHAR(19), m.received_at, 120) AS received_utc,
       COALESCE(m.subject, '') AS subject, m.body
  FROM dbo.SCSupplierMessage m
UNION ALL
SELECT DISTINCT p.po_number, 'NONE', '', '', 'No messages for this PO', ''
  FROM dbo.SCPurchaseOrder p WHERE NOT EXISTS (SELECT 1 FROM dbo.SCSupplierMessage m WHERE m.po_number = p.po_number);
GO

IF OBJECT_ID('dbo.vw_SC_DemandHistoryLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_DemandHistoryLookup;
GO
CREATE VIEW dbo.vw_SC_DemandHistoryLookup AS
SELECT d.sku + '@' + d.site AS lookup_key, CONVERT(VARCHAR(10), d.week_start, 120) AS week_start, d.demand, d.forecast,
       CASE WHEN d.demand = 0 THEN NULL ELSE CAST(100.0 * (d.demand - d.forecast) / d.demand AS DECIMAL(9,1)) END AS forecast_error_pct
  FROM dbo.SCDemandHistory d WHERE d.week_start >= DATEADD(WEEK, -26, CAST(SYSUTCDATETIME() AS DATE));
GO

IF OBJECT_ID('dbo.vw_SC_PlanningParameterLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_PlanningParameterLookup;
GO
CREATE VIEW dbo.vw_SC_PlanningParameterLookup AS
SELECT p.sku + '@' + p.site AS lookup_key, p.reorder_point, p.safety_stock, p.planned_lead_time_days,
       COALESCE(p.min_order_qty, 0) AS min_order_qty, COALESCE(p.lot_size, 0) AS lot_size,
       COALESCE(CONVERT(VARCHAR(19), p.last_changed_at, 120), '') AS last_changed_utc, COALESCE(p.last_change_reason, '') AS last_change_reason
  FROM dbo.SCPlanningParameter p;
GO

IF OBJECT_ID('dbo.vw_SC_InspectionResultLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_InspectionResultLookup;
GO
CREATE VIEW dbo.vw_SC_InspectionResultLookup AS
SELECT r.lot_id AS lookup_key, r.sku, COALESCE(r.supplier_id, '') AS supplier_id, r.characteristic, r.measured_value,
       r.lower_limit, r.upper_limit, r.result, COALESCE(r.inspector, '') AS inspector, CONVERT(VARCHAR(19), r.inspected_at, 120) AS inspected_utc
  FROM dbo.SCInspectionResult r;
GO

IF OBJECT_ID('dbo.vw_SC_MasterDataLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_MasterDataLookup;
GO
CREATE VIEW dbo.vw_SC_MasterDataLookup AS
SELECT r.record_type + ':' + r.record_id AS lookup_key, r.record_type, r.record_id, r.fields_json, r.transaction_count,
       COALESCE((SELECT i.check_name, i.detail, i.duplicate_of, i.match_score FROM dbo.SCMasterDataIssue i
                  WHERE i.record_type = r.record_type AND i.record_id = r.record_id AND i.resolved_at IS NULL FOR JSON PATH), '[]') AS open_issues_json
  FROM dbo.SCMasterDataRecord r;
GO

IF OBJECT_ID('dbo.vw_SC_QuoteContractLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_QuoteContractLookup;
GO
CREATE VIEW dbo.vw_SC_QuoteContractLookup AS
SELECT q.rfq_id AS lookup_key, 'quote' AS kind, q.rfq_id AS source_id, q.supplier_id, q.sku, q.unit_price, q.currency, q.lead_time_days,
       CONVERT(VARCHAR(10), q.valid_until, 120) AS valid_until, COALESCE(q.payment_terms, '') AS terms, q.item_revision
  FROM dbo.SCQuote q WHERE q.valid_until >= CAST(SYSUTCDATETIME() AS DATE)
UNION ALL
SELECT c.sku, 'contract', c.contract_id, c.supplier_id, c.sku, c.contract_price, c.currency, NULL,
       CONVERT(VARCHAR(10), c.valid_to, 120), COALESCE(c.terms, ''), NULL
  FROM dbo.SCContract c WHERE CAST(SYSUTCDATETIME() AS DATE) BETWEEN c.valid_from AND c.valid_to;
GO

IF OBJECT_ID('dbo.vw_SC_FreightQuoteLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_FreightQuoteLookup;
GO
CREATE VIEW dbo.vw_SC_FreightQuoteLookup AS
SELECT f.order_id + '@' + f.site AS lookup_key, f.carrier, f.service, f.cost, f.currency, CONVERT(VARCHAR(10), f.est_delivery_date, 120) AS est_delivery_date
  FROM dbo.SCFreightQuote f;
GO

IF OBJECT_ID('dbo.vw_SC_RiskSignalLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_RiskSignalLookup;
GO
CREATE VIEW dbo.vw_SC_RiskSignalLookup AS
SELECT r.supplier_id AS lookup_key, r.signal_type, r.source, CONVERT(VARCHAR(10), r.signal_date, 120) AS signal_date, r.summary, r.severity
  FROM dbo.SCRiskSignal r WHERE r.signal_date >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS DATE))
UNION ALL
SELECT s.supplier_id, 'none', '', '', 'No risk signals in the last 30 days', 'None'
  FROM dbo.SCSupplier s WHERE NOT EXISTS (SELECT 1 FROM dbo.SCRiskSignal r WHERE r.supplier_id = s.supplier_id
                                            AND r.signal_date >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS DATE)));
GO

IF OBJECT_ID('dbo.vw_SC_CausalInvestigation','V') IS NOT NULL DROP VIEW dbo.vw_SC_CausalInvestigation;
GO
CREATE VIEW dbo.vw_SC_CausalInvestigation AS
WITH latest AS (
    SELECT r.*, ROW_NUMBER() OVER (PARTITION BY r.target_type, r.target_id ORDER BY r.run_at DESC) AS rn FROM dbo.SCCausalRun r)
SELECT l.target_type + ':' + l.target_id AS lookup_key, l.run_id, CONVERT(VARCHAR(19), l.run_at, 120) AS run_utc,
       l.target_type, l.target_id, c.rank_no, c.factor, c.attribution_pct, COALESCE(c.evidence, '') AS evidence
  FROM latest l JOIN dbo.SCCausalCause c ON c.run_id = l.run_id
 WHERE l.rn = 1;
GO

IF OBJECT_ID('dbo.vw_SC_NegotiationEngine','V') IS NOT NULL DROP VIEW dbo.vw_SC_NegotiationEngine;
GO
CREATE VIEW dbo.vw_SC_NegotiationEngine AS
SELECT r.negotiation_id + ':' + r.offer_id AS lookup_key, r.negotiation_id, r.offer_id, r.response,
       COALESCE(r.unit_price, 0) AS unit_price, COALESCE(r.qty, 0) AS qty,
       COALESCE(CONVERT(VARCHAR(10), r.delivery_date, 120), '') AS delivery_date, COALESCE(r.terms, '') AS terms,
       r.utility_buyer, r.utility_supplier, r.rounds_remaining,
       n.target_price, n.walk_away_price, n.qty_min, n.qty_max, CONVERT(VARCHAR(10), n.latest_delivery, 120) AS latest_delivery
  FROM dbo.SCNegotiationRecommendation r JOIN dbo.SCNegotiation n ON n.negotiation_id = r.negotiation_id;
GO

IF OBJECT_ID('dbo.vw_SC_DepotPlanLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_DepotPlanLookup;
GO
CREATE VIEW dbo.vw_SC_DepotPlanLookup AS
WITH latest AS (SELECT TOP 1 run_id, run_at FROM dbo.SCPlanRun WHERE status IN ('Completed','Partial') ORDER BY run_at DESC)
SELECT l.depot_id AS lookup_key, r.run_id, CONVERT(VARCHAR(19), r.run_at, 120) AS run_utc, l.plan_line_id, l.product, l.container_type,
       CONVERT(VARCHAR(10), l.plan_date, 120) AS plan_date, l.action_type, l.qty, l.unit, COALESCE(l.source_id, '') AS source_id,
       COALESCE(l.sap_document, '') AS sap_document, l.line_status
  FROM dbo.SCPlanLine l JOIN latest r ON r.run_id = l.run_id
UNION ALL
SELECT d.depot_id, COALESCE((SELECT run_id FROM latest), ''), '', 'NONE', '', '', '', 'none', 0, '', '', '', 'No plan lines for this depot in the latest run'
  FROM dbo.SCDepot d WHERE NOT EXISTS (SELECT 1 FROM dbo.SCPlanLine l JOIN latest r ON r.run_id = l.run_id WHERE l.depot_id = d.depot_id);
GO

IF OBJECT_ID('dbo.vw_SC_DepotStatusLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_DepotStatusLookup;
GO
CREATE VIEW dbo.vw_SC_DepotStatusLookup AS
SELECT s.depot_id AS lookup_key, s.product, s.container_type, COALESCE(s.tank_level_pct, 0) AS tank_level_pct, COALESCE(s.capacity, 0) AS capacity,
       COALESCE(s.unit, '') AS unit, COALESCE(s.full_cylinders, 0) AS full_cylinders, COALESCE(s.empty_cylinders, 0) AS empty_cylinders,
       s.days_of_supply, s.minimum_days_of_supply, s.open_customer_orders,
       COALESCE(CONVERT(VARCHAR(10), s.next_planned_delivery, 120), '') AS next_planned_delivery, CONVERT(VARCHAR(19), s.snapshot_at, 120) AS snapshot_utc
  FROM dbo.SCDepotStatus s;
GO

IF OBJECT_ID('dbo.vw_SC_PlanOverrideHistory','V') IS NOT NULL DROP VIEW dbo.vw_SC_PlanOverrideHistory;
GO
CREATE VIEW dbo.vw_SC_PlanOverrideHistory AS
WITH adh AS (
    SELECT l.depot_id,
           CAST(100.0 * SUM(CASE WHEN l.line_status = 'Executed' THEN 1 ELSE 0 END) / NULLIF(SUM(CASE WHEN l.line_status IN ('Executed','Overridden') THEN 1 ELSE 0 END), 0) AS DECIMAL(5,1)) AS plan_adherence_pct
      FROM dbo.SCPlanLine l JOIN dbo.SCPlanRun r ON r.run_id = l.run_id
     WHERE r.run_at >= DATEADD(DAY, -90, SYSUTCDATETIME()) GROUP BY l.depot_id),
net AS (SELECT CAST(AVG(plan_adherence_pct) AS DECIMAL(5,1)) AS network_adherence_pct FROM adh)
SELECT o.depot_id AS lookup_key, o.override_id, COALESCE(o.plan_line_id, '') AS plan_line_id, o.product,
       COALESCE(o.original_qty, 0) AS original_qty, COALESCE(o.new_qty, 0) AS new_qty, o.override_type, COALESCE(o.reason, '') AS reason,
       CONVERT(VARCHAR(19), o.overridden_at, 120) AS overridden_utc, COALESCE(a.plan_adherence_pct, 0) AS plan_adherence_pct, n.network_adherence_pct
  FROM dbo.SCPlanOverride o LEFT JOIN adh a ON a.depot_id = o.depot_id CROSS JOIN net n
 WHERE o.overridden_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
UNION ALL
SELECT d.depot_id, 'NONE', '', '', 0, 0, 'none', 'No overrides in the last 90 days', '', COALESCE(a.plan_adherence_pct, 0), n.network_adherence_pct
  FROM dbo.SCDepot d LEFT JOIN adh a ON a.depot_id = d.depot_id CROSS JOIN net n
 WHERE NOT EXISTS (SELECT 1 FROM dbo.SCPlanOverride o WHERE o.depot_id = d.depot_id AND o.overridden_at >= DATEADD(DAY, -90, SYSUTCDATETIME()));
GO


IF OBJECT_ID('dbo.vw_SC_BudgetLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_BudgetLookup;
GO
CREATE VIEW dbo.vw_SC_BudgetLookup AS
SELECT COALESCE(b.sku, s.sku) AS lookup_key, b.budget_id, b.category, CONVERT(VARCHAR(10), b.period_start, 120) AS period_start,
       CONVERT(VARCHAR(10), b.period_end, 120) AS period_end, b.currency, b.approved_amount, b.committed_amount,
       b.approved_amount - b.committed_amount AS remaining_amount, COALESCE(CONVERT(VARCHAR(30), b.max_unit_price), '') AS max_unit_price
  FROM dbo.SCBudget b
  LEFT JOIN (SELECT DISTINCT sku FROM dbo.SCInventory) s ON b.sku IS NULL     -- a category budget with no item applies to every item
 WHERE CAST(SYSUTCDATETIME() AS DATE) BETWEEN b.period_start AND b.period_end AND COALESCE(b.sku, s.sku) IS NOT NULL;
GO

IF OBJECT_ID('dbo.vw_SC_SupplierItemLookup','V') IS NOT NULL DROP VIEW dbo.vw_SC_SupplierItemLookup;
GO
CREATE VIEW dbo.vw_SC_SupplierItemLookup AS
SELECT si.sku + '@' + si.site AS lookup_key, si.supplier_id, CASE WHEN si.is_primary = 1 THEN 'yes' ELSE 'no' END AS is_primary,
       COALESCE(si.quoted_lead_time_days, 0) AS quoted_lead_time_days, COALESCE(si.actual_lead_time_days_90d, 0) AS actual_lead_time_days_90d,
       si.receipts_90d, COALESCE(CONVERT(VARCHAR(10), si.last_receipt_date, 120), '') AS last_receipt_date
  FROM dbo.SCSupplierItem si;
GO

-- ---------------------------------------------------------------------------
-- Part 5  Action decision: the checks for every action.
-- Read by usp_SCDecideAction for one RECEIVED request at a time. A check that cannot be
-- evaluated (missing value, missing limit, missing record) refuses: the view fails closed.
-- Decision text: REFUSED:<reason> | RELEASED | PENDING_APPROVAL:<reason>
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_SCActionDecision','V') IS NOT NULL DROP VIEW dbo.vw_SCActionDecision;
GO
CREATE VIEW dbo.vw_SCActionDecision AS
WITH a AS (
    SELECT r.entry_id, r.team_id, r.agent_id, r.action_name, r.revision, r.parameters_json, r.received_at,
           JSON_VALUE(r.parameters_json, '$.sku')              AS p_sku,
           JSON_VALUE(r.parameters_json, '$.site')             AS p_site,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.qty') AS DECIMAL(18,3)) AS p_qty,
           JSON_VALUE(r.parameters_json, '$.po_number')        AS p_po,
           JSON_VALUE(r.parameters_json, '$.order_id')         AS p_order,
           JSON_VALUE(r.parameters_json, '$.supplier_id')      AS p_supplier,
           JSON_VALUE(r.parameters_json, '$.source_id')        AS p_source,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.unit_price') AS DECIMAL(18,4)) AS p_price,
           JSON_VALUE(r.parameters_json, '$.carrier')          AS p_carrier,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.freight_cost') AS DECIMAL(18,2)) AS p_freight,
           JSON_VALUE(r.parameters_json, '$.response_type')    AS p_response,
           JSON_VALUE(r.parameters_json, '$.message_id')       AS p_message,
           JSON_VALUE(r.parameters_json, '$.lot_id')           AS p_lot,
           JSON_VALUE(r.parameters_json, '$.negotiation_id')   AS p_neg,
           JSON_VALUE(r.parameters_json, '$.offer_id')         AS p_offer,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.delivery_date') AS DATE) AS p_delivery,
           JSON_VALUE(r.parameters_json, '$.terms')            AS p_terms,
           JSON_VALUE(r.parameters_json, '$.depot_id')         AS p_depot,
           JSON_VALUE(r.parameters_json, '$.plan_line_id')     AS p_line,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.new_qty') AS DECIMAL(18,3)) AS p_new_qty,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.new_date') AS DATE) AS p_new_date,
           NULLIF(JSON_VALUE(r.parameters_json, '$.new_source_id'), '') AS p_new_source,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.target_price') AS DECIMAL(18,4)) AS p_target,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.walk_away_price') AS DECIMAL(18,4)) AS p_walk_away,
           TRY_CAST(LEFT(JSON_VALUE(r.parameters_json, '$.qty_range'), NULLIF(CHARINDEX('-', JSON_VALUE(r.parameters_json, '$.qty_range')), 0) - 1) AS DECIMAL(18,3)) AS p_qty_min,
           TRY_CAST(SUBSTRING(JSON_VALUE(r.parameters_json, '$.qty_range'), NULLIF(CHARINDEX('-', JSON_VALUE(r.parameters_json, '$.qty_range')), 0) + 1, 40) AS DECIMAL(18,3)) AS p_qty_max,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.latest_delivery') AS DATE) AS p_latest,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.max_rounds') AS INT) AS p_rounds,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.need_by') AS DATE) AS p_need_by,
           JSON_VALUE(r.parameters_json, '$.lines')            AS p_lines,
           JSON_VALUE(r.parameters_json, '$.parameter')        AS p_parameter,
           JSON_VALUE(r.parameters_json, '$.subject_type')     AS p_subject_type,
           JSON_VALUE(r.parameters_json, '$.subject_id')       AS p_subject_id,
           JSON_VALUE(r.parameters_json, '$.response')         AS p_team_response,
           JSON_VALUE(r.parameters_json, '$.owner_agent')      AS p_owner,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.days_open') AS INT) AS p_days_open,
           l.value_limit, l.action_name AS limit_row,
           (SELECT s.value FROM dbo.SCSetting s WHERE s.name = 'currency') AS limit_currency,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.SCActionPermission ap WHERE ap.team_id = r.team_id AND ap.action_name = r.action_name) THEN 1 ELSE 0 END AS permitted
      FROM dbo.SCActionRequest r LEFT JOIN dbo.SCLimit l ON l.action_name = r.action_name
     WHERE r.status = 'RECEIVED'),
-- Return lines: "sku:qty,sku:qty" checked against the order lines
rl_lines AS (
    SELECT a.entry_id, a.p_order,
           LTRIM(RTRIM(LEFT(v.value, NULLIF(CHARINDEX(':', v.value), 0) - 1))) AS sku,
           TRY_CAST(SUBSTRING(v.value, CHARINDEX(':', v.value) + 1, 40) AS DECIMAL(18,3)) AS qty
      FROM a CROSS APPLY STRING_SPLIT(COALESCE(a.p_lines, ''), ',') v
     WHERE a.action_name = 'create-return' AND LTRIM(RTRIM(v.value)) <> ''),
rl_val AS (
    SELECT l.entry_id, l.qty, ol.ordered_qty, ol.price
      FROM rl_lines l
      OUTER APPLY (SELECT SUM(x.qty) AS ordered_qty, MAX(x.price) AS price
                     FROM dbo.SCSalesOrderLine x WHERE x.order_id = l.p_order AND x.sku = l.sku) ol),
rl AS (
    SELECT entry_id, COUNT(*) AS line_count,
           SUM(CASE WHEN qty > 0 AND qty <= ordered_qty THEN 1 ELSE 0 END) AS valid_lines,
           SUM(qty * price) AS return_value
      FROM rl_val GROUP BY entry_id),
-- The latest supplier offer and the engine recommendation in a negotiation
neg AS (
    SELECT a.entry_id, n.status AS neg_status, n.supplier_id AS neg_supplier, n.sku AS neg_sku,
           n.walk_away_price, n.qty_min, n.qty_max, n.latest_delivery, n.agreed_price,
           o.offer_id AS offer_found, o.party AS offer_party, o.unit_price AS offer_price, o.qty AS offer_qty, o.delivery_date AS offer_delivery,
           CASE WHEN o.offer_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.SCNegotiationOffer x WHERE x.negotiation_id = o.negotiation_id
                     AND x.party = 'Supplier' AND x.round_no > o.round_no) THEN 1 ELSE 0 END AS offer_is_latest,
           rec.response AS rec_response, rec.unit_price AS rec_price, rec.qty AS rec_qty, rec.delivery_date AS rec_delivery, rec.terms AS rec_terms
      FROM a LEFT JOIN dbo.SCNegotiation n ON n.negotiation_id = a.p_neg
      LEFT JOIN dbo.SCNegotiationOffer o ON o.offer_id = a.p_offer AND o.negotiation_id = a.p_neg
      LEFT JOIN dbo.SCNegotiationRecommendation rec ON rec.offer_id = a.p_offer AND rec.negotiation_id = a.p_neg
     WHERE a.action_name IN ('send-counter-offer', 'accept-offer', 'end-negotiation')),
-- An open coordinated response on the same subject, owned by another agent (Control Tower)
conflict AS (
    SELECT a.entry_id, MAX(rc.case_id) AS case_id
      FROM a JOIN dbo.SCResponseCase rc ON rc.team_id = a.team_id AND rc.status = 'Open' AND rc.closes_at > SYSUTCDATETIME()
                                        AND rc.owner_agent <> a.agent_id
                                        AND rc.subject_id IN (a.p_sku + '@' + a.p_site, a.p_order, a.p_po, a.p_supplier)
     WHERE a.action_name IN ('create-replenishment-request', 'create-purchase-order-draft', 'allocate-order', 'propose-planning-change', 'start-negotiation')
     GROUP BY a.entry_id),
c AS (
    SELECT a.*,
      CASE
        WHEN a.permitted = 0 THEN 'REFUSED:action not permitted for this team'
        -- Actions that need an approval limit refuse when the limit row is missing
        WHEN a.action_name IN ('create-replenishment-request','create-purchase-order-draft','allocate-order','create-return','propose-plan-adjustment')
             AND (a.limit_row IS NULL OR a.value_limit IS NULL OR a.value_limit < 0) THEN 'REFUSED:no approval limit configured for this action'
        ELSE CASE a.action_name
        WHEN 'escalate-to-person' THEN 'RELEASED'
        WHEN 'raise-risk-alert' THEN CASE WHEN EXISTS (SELECT 1 FROM dbo.SCSupplier s WHERE s.supplier_id = a.p_supplier) THEN 'RELEASED' ELSE 'REFUSED:supplier not found' END
        WHEN 'send-supplier-message' THEN CASE WHEN EXISTS (SELECT 1 FROM dbo.SCPurchaseOrder p WHERE p.po_number = a.p_po AND p.supplier_id = a.p_supplier) THEN 'RELEASED' ELSE 'REFUSED:PO not found for this supplier' END
        WHEN 'record-supplier-response' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCPurchaseOrder p WHERE p.po_number = a.p_po) THEN 'REFUSED:PO not found'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCSupplierMessage m JOIN dbo.SCPurchaseOrder p ON p.po_number = m.po_number AND p.supplier_id = m.supplier_id
                              WHERE m.message_id = a.p_message AND m.po_number = a.p_po AND m.direction = 'Inbound') THEN 'REFUSED:message not found as an inbound supplier message on this PO'
             WHEN a.p_response IS NULL OR a.p_response NOT IN ('Confirmed','Change requested','Rejected','Other') THEN 'REFUSED:response_type not recognized'
             WHEN a.p_response = 'Confirmed' THEN 'RELEASED'
             ELSE 'PENDING_APPROVAL:supplier change or rejection' END
        WHEN 'create-replenishment-request' THEN CASE
             WHEN a.p_qty IS NULL OR a.p_qty <= 0 THEN 'REFUSED:qty missing, not a number or not positive'
             WHEN a.p_need_by IS NULL OR a.p_need_by < CAST(SYSUTCDATETIME() AS DATE) THEN 'REFUSED:need_by missing or in the past'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCInventory i WHERE i.sku = a.p_sku AND i.site = a.p_site) THEN 'REFUSED:item not stocked at this site'
             WHEN (SELECT i.std_cost FROM dbo.SCInventory i WHERE i.sku = a.p_sku AND i.site = a.p_site) IS NULL THEN 'REFUSED:no standard cost for this item and site, value cannot be checked'
             WHEN EXISTS (SELECT 1 FROM dbo.SCActionRequest o WHERE o.action_name = a.action_name AND o.entry_id <> a.entry_id
                          AND o.status IN ('RELEASED','PENDING_APPROVAL','APPROVED','DISPATCHED')
                          AND o.dedupe_key = a.p_sku + '@' + a.p_site) THEN 'REFUSED:an open request exists for this item and site'
             WHEN EXISTS (SELECT 1 FROM conflict k WHERE k.entry_id = a.entry_id) THEN 'PENDING_APPROVAL:conflicts with an open coordinated response'
             WHEN a.p_qty * (SELECT i.std_cost FROM dbo.SCInventory i WHERE i.sku = a.p_sku AND i.site = a.p_site) > a.value_limit THEN 'PENDING_APPROVAL:order value above the limit'
             ELSE 'RELEASED' END
        WHEN 'send-customer-message' THEN CASE WHEN EXISTS (SELECT 1 FROM dbo.SCSalesOrder o WHERE o.order_id = a.p_order) THEN 'RELEASED' ELSE 'REFUSED:order not found' END
        WHEN 'create-return' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCSalesOrder o WHERE o.order_id = a.p_order AND o.status = 'Delivered') THEN 'REFUSED:order not found or not delivered'
             WHEN NULLIF(JSON_VALUE(a.parameters_json, '$.sop_id'), '') IS NULL THEN 'REFUSED:no returns SOP given'
             WHEN NOT EXISTS (SELECT 1 FROM rl WHERE rl.entry_id = a.entry_id AND rl.line_count > 0 AND rl.valid_lines = rl.line_count AND rl.return_value IS NOT NULL)
                  THEN 'REFUSED:return lines missing, not on the order, or above the ordered quantity'
             WHEN (SELECT rl.return_value FROM rl WHERE rl.entry_id = a.entry_id) > a.value_limit THEN 'PENDING_APPROVAL:return value above the limit'
             ELSE 'RELEASED' END
        WHEN 'propose-quality-hold' THEN CASE WHEN EXISTS (SELECT 1 FROM dbo.SCInspectionResult q WHERE q.lot_id = a.p_lot AND q.result = 'FAIL') THEN 'PENDING_APPROVAL:quality holds are always approved by quality staff' ELSE 'REFUSED:no FAIL result for this lot' END
        WHEN 'propose-master-data-correction' THEN CASE
             WHEN EXISTS (SELECT 1 FROM dbo.SCMasterDataRecord m WHERE m.record_type = JSON_VALUE(a.parameters_json, '$.record_type') AND m.record_id = JSON_VALUE(a.parameters_json, '$.record_id'))
                  THEN 'PENDING_APPROVAL:master data corrections are always approved by the data owner'
             ELSE 'REFUSED:record not found' END
        WHEN 'propose-planning-change' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCPlanningParameter p WHERE p.sku = a.p_sku AND p.site = a.p_site) THEN 'REFUSED:no planning parameters for this item and site'
             WHEN a.p_parameter IS NULL OR a.p_parameter NOT IN ('reorder_point','safety_stock','planned_lead_time_days','min_order_qty','lot_size') THEN 'REFUSED:parameter not recognized'
             WHEN TRY_CAST(JSON_VALUE(a.parameters_json, '$.proposed_value') AS DECIMAL(18,3)) IS NULL OR TRY_CAST(JSON_VALUE(a.parameters_json, '$.proposed_value') AS DECIMAL(18,3)) < 0 THEN 'REFUSED:proposed_value missing or not a non-negative number'
             ELSE 'PENDING_APPROVAL:planning changes are always approved by a planner' END
        WHEN 'create-purchase-order-draft' THEN CASE
             WHEN a.p_qty IS NULL OR a.p_qty <= 0 THEN 'REFUSED:qty missing, not a number or not positive'
             WHEN a.p_price IS NULL OR a.p_price <= 0 THEN 'REFUSED:unit_price missing, not a number or not positive'
             WHEN a.p_need_by IS NULL THEN 'REFUSED:need_by missing'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCQuote q WHERE q.rfq_id = a.p_source AND q.supplier_id = a.p_supplier AND q.sku = a.p_sku AND q.unit_price = a.p_price
                              AND q.valid_until >= CAST(SYSUTCDATETIME() AS DATE) AND q.currency = a.limit_currency)
              AND NOT EXISTS (SELECT 1 FROM dbo.SCContract k WHERE k.contract_id = a.p_source AND k.supplier_id = a.p_supplier AND k.sku = a.p_sku AND k.contract_price = a.p_price
                              AND CAST(SYSUTCDATETIME() AS DATE) BETWEEN k.valid_from AND k.valid_to AND k.currency = a.limit_currency)
              AND NOT EXISTS (SELECT 1 FROM dbo.SCNegotiation n WHERE n.negotiation_id = a.p_source AND n.status = 'Agreed' AND n.agreed_price = a.p_price
                              AND n.supplier_id = a.p_supplier AND n.sku = a.p_sku AND a.p_qty BETWEEN n.qty_min AND n.qty_max)
                  THEN 'REFUSED:price does not match a valid quote, contract or agreed negotiation for this supplier, item and currency'
             WHEN EXISTS (SELECT 1 FROM dbo.SCQuote q JOIN dbo.SCMasterDataRecord m ON m.record_type = 'material' AND m.record_id = q.sku
                           WHERE q.rfq_id = a.p_source AND q.supplier_id = a.p_supplier AND q.sku = a.p_sku AND q.item_revision IS NOT NULL
                             AND JSON_VALUE(m.fields_json, '$.revision') IS NOT NULL AND q.item_revision <> JSON_VALUE(m.fields_json, '$.revision'))
                  THEN 'REFUSED:the quote is for a different item revision than the item master'
             WHEN EXISTS (SELECT 1 FROM conflict k WHERE k.entry_id = a.entry_id) THEN 'PENDING_APPROVAL:conflicts with an open coordinated response'
             WHEN COALESCE((SELECT s.risk_flag FROM dbo.SCSupplier s WHERE s.supplier_id = a.p_supplier), 'Unknown') IN ('High','Critical','Unknown') THEN 'PENDING_APPROVAL:supplier risk flag High, Critical or not known'
             WHEN a.p_qty * a.p_price > a.value_limit THEN 'PENDING_APPROVAL:PO value above the limit'
             ELSE 'RELEASED' END
        WHEN 'allocate-order' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCSalesOrder o WHERE o.order_id = a.p_order AND o.status = 'Ready to allocate') THEN 'REFUSED:order not found or not ready to allocate'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCFreightQuote f WHERE f.order_id = a.p_order AND f.site = a.p_site AND f.carrier + ' ' + f.service = a.p_carrier
                              AND a.p_freight IS NOT NULL AND f.cost = a.p_freight) THEN 'REFUSED:carrier option and cost not quoted for this order and site'
             WHEN EXISTS (SELECT 1 FROM conflict k WHERE k.entry_id = a.entry_id) THEN 'PENDING_APPROVAL:conflicts with an open coordinated response'
             WHEN EXISTS (SELECT 1 FROM dbo.SCSalesOrderLine l LEFT JOIN dbo.SCInventory i ON i.sku = l.sku AND i.site = a.p_site
                          WHERE l.order_id = a.p_order AND COALESCE(i.available, 0) < l.qty) THEN 'PENDING_APPROVAL:short order'
             WHEN (SELECT o.order_value FROM dbo.SCSalesOrder o WHERE o.order_id = a.p_order) > a.value_limit THEN 'PENDING_APPROVAL:order value above the limit'
             ELSE 'RELEASED' END
        WHEN 'start-negotiation' THEN CASE
             WHEN a.p_target IS NULL OR a.p_walk_away IS NULL OR a.p_target <= 0 OR a.p_target > a.p_walk_away THEN 'REFUSED:target and walk-away prices missing, not positive, or target above walk-away'
             WHEN a.p_qty_min IS NULL OR a.p_qty_max IS NULL OR a.p_qty_min <= 0 OR a.p_qty_min > a.p_qty_max THEN 'REFUSED:qty_range missing or invalid (use min-max)'
             WHEN a.p_latest IS NULL OR a.p_latest < CAST(SYSUTCDATETIME() AS DATE) THEN 'REFUSED:latest_delivery missing or in the past'
             WHEN a.p_rounds IS NULL OR a.p_rounds NOT BETWEEN 1 AND 20 THEN 'REFUSED:max_rounds missing or outside 1 to 20'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCSupplier s WHERE s.supplier_id = a.p_supplier) THEN 'REFUSED:supplier not found'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.vw_SC_QuoteContractLookup q WHERE q.sku = a.p_sku) THEN 'REFUSED:no valid quote or contract to set the walk-away price against'
             WHEN a.p_walk_away > (SELECT MIN(q.unit_price) FROM dbo.vw_SC_QuoteContractLookup q WHERE q.sku = a.p_sku) THEN 'REFUSED:walk-away price above the best valid quote or contract'
             WHEN EXISTS (SELECT 1 FROM conflict k WHERE k.entry_id = a.entry_id) THEN 'PENDING_APPROVAL:conflicts with an open coordinated response'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCBudget b WHERE (b.sku = a.p_sku OR b.sku IS NULL) AND CAST(SYSUTCDATETIME() AS DATE) BETWEEN b.period_start AND b.period_end
                              AND b.approved_amount - b.committed_amount >= a.p_walk_away * a.p_qty_max
                              AND (b.max_unit_price IS NULL OR a.p_walk_away <= b.max_unit_price)) THEN 'PENDING_APPROVAL:limits outside the approved budget'
             ELSE 'RELEASED' END
        WHEN 'send-counter-offer' THEN CASE
             WHEN (SELECT x.neg_status FROM neg x WHERE x.entry_id = a.entry_id) IS NULL OR (SELECT x.neg_status FROM neg x WHERE x.entry_id = a.entry_id) <> 'Running' THEN 'REFUSED:negotiation not found or not running'
             WHEN (SELECT x.offer_found FROM neg x WHERE x.entry_id = a.entry_id) IS NULL OR (SELECT x.offer_party FROM neg x WHERE x.entry_id = a.entry_id) <> 'Supplier'
                  OR (SELECT x.offer_is_latest FROM neg x WHERE x.entry_id = a.entry_id) = 0 THEN 'REFUSED:offer is not the latest supplier offer in this negotiation'
             WHEN a.p_price IS NULL OR a.p_qty IS NULL OR a.p_delivery IS NULL THEN 'REFUSED:price, qty or delivery_date missing or not valid'
             WHEN a.p_price > (SELECT x.walk_away_price FROM neg x WHERE x.entry_id = a.entry_id)
               OR a.p_qty NOT BETWEEN (SELECT x.qty_min FROM neg x WHERE x.entry_id = a.entry_id) AND (SELECT x.qty_max FROM neg x WHERE x.entry_id = a.entry_id)
               OR a.p_delivery > (SELECT x.latest_delivery FROM neg x WHERE x.entry_id = a.entry_id) THEN 'REFUSED:offer outside the buyer''s limits'
             WHEN NOT EXISTS (SELECT 1 FROM neg x WHERE x.entry_id = a.entry_id AND x.rec_response = 'counter_offer' AND x.rec_price = a.p_price
                              AND x.rec_qty = a.p_qty AND x.rec_delivery = a.p_delivery AND COALESCE(x.rec_terms, '') = COALESCE(a.p_terms, ''))
                  THEN 'REFUSED:counter-offer does not match the negotiation engine recommendation for this offer'
             ELSE 'RELEASED' END
        WHEN 'accept-offer' THEN CASE
             WHEN (SELECT x.neg_status FROM neg x WHERE x.entry_id = a.entry_id) IS NULL OR (SELECT x.neg_status FROM neg x WHERE x.entry_id = a.entry_id) <> 'Running' THEN 'REFUSED:negotiation not found or not running'
             WHEN (SELECT x.offer_found FROM neg x WHERE x.entry_id = a.entry_id) IS NULL OR (SELECT x.offer_party FROM neg x WHERE x.entry_id = a.entry_id) <> 'Supplier'
                  OR (SELECT x.offer_is_latest FROM neg x WHERE x.entry_id = a.entry_id) = 0 THEN 'REFUSED:offer is not the latest supplier offer in this negotiation'
             WHEN EXISTS (SELECT 1 FROM neg x WHERE x.entry_id = a.entry_id AND (x.offer_price > x.walk_away_price OR x.offer_qty NOT BETWEEN x.qty_min AND x.qty_max OR x.offer_delivery > x.latest_delivery))
                  THEN 'PENDING_APPROVAL:offer outside the buyer''s limits'
             ELSE 'RELEASED' END
        WHEN 'end-negotiation' THEN CASE WHEN (SELECT x.neg_status FROM neg x WHERE x.entry_id = a.entry_id) = 'Running' THEN 'RELEASED' ELSE 'REFUSED:negotiation not found or not running' END
        WHEN 'send-depot-plan-briefing' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCDepot d WHERE d.depot_id = a.p_depot) THEN 'REFUSED:depot not found'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCPlanRun pr WHERE pr.run_id = JSON_VALUE(a.parameters_json, '$.run_id')) THEN 'REFUSED:plan run not found'
             ELSE 'RELEASED' END
        WHEN 'flag-override-pattern' THEN CASE WHEN EXISTS (SELECT 1 FROM dbo.SCDepot d WHERE d.depot_id = a.p_depot) THEN 'RELEASED' ELSE 'REFUSED:depot not found' END
        WHEN 'propose-plan-adjustment' THEN CASE
             WHEN a.p_new_qty IS NULL OR a.p_new_qty < 0 THEN 'REFUSED:new_qty missing, not a number or negative'
             WHEN a.p_new_date IS NULL THEN 'REFUSED:new_date missing or not a date'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line AND l.depot_id = a.p_depot
                              AND l.run_id = (SELECT TOP 1 run_id FROM dbo.SCPlanRun WHERE status IN ('Completed','Partial') ORDER BY run_at DESC))
                  THEN 'REFUSED:plan line not in the latest run for this depot'
             WHEN EXISTS (SELECT 1 FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line AND l.line_status = 'Executed') THEN 'REFUSED:plan line already executed'
             WHEN (SELECT l.qty FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line) <= 0 THEN 'PENDING_APPROVAL:planned quantity is zero, tolerance cannot apply'
             WHEN a.p_new_date <> (SELECT l.plan_date FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line)
               OR COALESCE(a.p_new_source, (SELECT l.source_id FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line), '') <> COALESCE((SELECT l.source_id FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line), '')
                  THEN 'PENDING_APPROVAL:date or source changed'
             WHEN ABS(a.p_new_qty - (SELECT l.qty FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line))
                  > a.value_limit / 100.0 * (SELECT l.qty FROM dbo.SCPlanLine l WHERE l.plan_line_id = a.p_line) THEN 'PENDING_APPROVAL:quantity change beyond the tolerance'
             ELSE 'RELEASED' END
        WHEN 'record-team-response' THEN CASE
             WHEN a.p_subject_type IS NULL OR a.p_subject_type NOT IN ('sku_site','order','po','supplier') OR NULLIF(a.p_subject_id, '') IS NULL THEN 'REFUSED:subject_type or subject_id missing or not recognized'
             WHEN a.p_team_response IS NULL OR a.p_team_response NOT IN ('replenish','renegotiate','reallocate','change_parameters','hold') THEN 'REFUSED:response not recognized'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent ta WHERE ta.team_id = a.team_id AND ta.agent_id = a.p_owner AND ta.agent_id <> a.agent_id) THEN 'REFUSED:owner_agent is not another agent of this team'
             WHEN a.p_days_open IS NULL OR a.p_days_open NOT BETWEEN 1 AND 30 THEN 'REFUSED:days_open missing or outside 1 to 30'
             WHEN EXISTS (SELECT 1 FROM dbo.SCResponseCase rc WHERE rc.team_id = a.team_id AND rc.subject_id = a.p_subject_id AND rc.status = 'Open' AND rc.closes_at > SYSUTCDATETIME())
                  THEN 'PENDING_APPROVAL:a coordinated response is already open for this subject'
             ELSE 'RELEASED' END
        ELSE 'REFUSED:action not recognized by the action pipeline'
      END END AS decision_raw
    FROM a)
SELECT c.entry_id, c.revision,
       CASE WHEN c.decision_raw LIKE 'REFUSED:%' THEN 'REFUSED'
            WHEN c.decision_raw LIKE 'PENDING_APPROVAL%' THEN 'PENDING_APPROVAL'
            WHEN c.decision_raw = 'RELEASED' THEN 'RELEASED'
            ELSE 'REFUSED' END AS decision,
       CASE WHEN c.decision_raw LIKE 'REFUSED:%' THEN 'REFUSED: ' + SUBSTRING(c.decision_raw, 9, 380) + '; nothing written'
            WHEN c.decision_raw LIKE 'PENDING_APPROVAL:%' THEN 'AWAITING APPROVAL: ' + SUBSTRING(c.decision_raw, 18, 370)
            WHEN c.decision_raw = 'RELEASED' THEN 'RELEASED to the site integration; outcome to follow'
            ELSE 'REFUSED: decision could not be evaluated; nothing written' END AS result
  FROM c;
GO

-- Requests the site integration should carry out: the executor contract.
-- The integration reads this view, carries out the change in its own system and reports
-- DISPATCHED, then CONFIRMED or FAILED, through Stream 17 (or by inserting dbo.SCActionReceipt).
IF OBJECT_ID('dbo.vw_SCActionReady','V') IS NOT NULL DROP VIEW dbo.vw_SCActionReady;
GO
CREATE VIEW dbo.vw_SCActionReady AS
SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.action_name, r.parameters_json, r.headline, r.status,
       CONVERT(VARCHAR(19), COALESCE(r.updated_at, r.decided_at), 120) AS ready_utc
  FROM dbo.SCActionRequest r
 WHERE r.status IN ('RELEASED', 'APPROVED')
   AND r.action_name NOT IN ('record-team-response');   -- recorded in the database; nothing for the site to do
GO

-- DECIDED events not yet replied to: read by Stream 16 until it marks them published.
IF OBJECT_ID('dbo.vw_SCActionReplyOutbox','V') IS NOT NULL DROP VIEW dbo.vw_SCActionReplyOutbox;
GO
CREATE VIEW dbo.vw_SCActionReplyOutbox AS
SELECT e.event_seq, e.entry_id, e.agent_id, e.reply_to, e.mags_status AS status, e.result
  FROM dbo.SCActionEvent e
 WHERE e.event_type = 'DECIDED' AND e.published_at IS NULL AND e.reply_to IS NOT NULL;
GO

-- ---------------------------------------------------------------------------
-- Part 3b  Action pipeline procedures
-- Run by triggers, so the Data Streams only insert rows (plain SQL Write) and every state
-- change, its audit row and its outbox event commit together with the row that caused it:
--   Stream 15 inserts dbo.SCActionInbox       -> trg_SCActionInbox_Process  -> usp_SCActionIntake
--   approvals app updates dbo.SCApproval      -> trg_SCApproval_Decided     -> usp_SCApplyApproval
--   Stream 17 inserts dbo.SCActionReceipt     -> trg_SCActionReceipt_Apply  -> usp_SCRecordReceipt
--   Stream 23 inserts dbo.SCHousekeepingTick  -> trg_SCHousekeepingTick     -> usp_SCHousekeeping
-- The procedures open no transactions of their own: they run inside the trigger's transaction.
-- If anything fails, the inserting statement fails as a whole and the stream reports the error.
-- ---------------------------------------------------------------------------

IF OBJECT_ID('dbo.usp_SCLogTransition','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCLogTransition;
GO
CREATE PROCEDURE dbo.usp_SCLogTransition
    @entry_id NVARCHAR(100), @from_status NVARCHAR(20), @to_status NVARCHAR(20), @result NVARCHAR(400),
    @actor NVARCHAR(100), @event_type NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.SCAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, @from_status, @to_status, @result, @actor, r.parameters_json
      FROM dbo.SCActionRequest r WHERE r.entry_id = @entry_id;
    IF @event_type IS NOT NULL
        INSERT INTO dbo.SCActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, mags_status, result)
        SELECT @event_type, r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, @to_status,
               CASE WHEN @event_type = 'DECIDED' THEN CASE WHEN @to_status = 'REFUSED' THEN 'Failed' ELSE 'Completed' END END, @result
          FROM dbo.SCActionRequest r WHERE r.entry_id = @entry_id;
END;
GO

IF OBJECT_ID('dbo.usp_SCDecideAction','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCDecideAction;
GO
CREATE PROCEDURE dbo.usp_SCDecideAction @entry_id NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @status NVARCHAR(20), @revision INT, @changed_by NVARCHAR(100), @action_name NVARCHAR(60), @dedupe NVARCHAR(200),
            @decision NVARCHAR(20), @result NVARCHAR(400), @hours INT, @event NVARCHAR(20), @lock NVARCHAR(255);
    SELECT @status = status, @revision = revision, @changed_by = changed_by, @action_name = action_name, @dedupe = dedupe_key
      FROM dbo.SCActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry_id;
    IF @status IS NULL OR @status <> 'RECEIVED' RETURN;

    -- One decision at a time for the same thing: two agents asking for the same item and site
    -- cannot both be released. The filtered unique index UX_SCActionRequest_Open is the backstop.
    IF @dedupe IS NOT NULL
    BEGIN
        SET @lock = LEFT('SC|' + @action_name + '|' + @dedupe, 255);
        EXEC sp_getapplock @Resource = @lock, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 10000;
    END;

    IF @dedupe IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.SCActionRequest o WHERE o.action_name = @action_name AND o.dedupe_key = @dedupe
                                         AND o.entry_id <> @entry_id AND o.status IN ('RELEASED', 'PENDING_APPROVAL', 'APPROVED', 'DISPATCHED'))
        SELECT @decision = 'REFUSED', @result = 'REFUSED: an open request for the same thing already exists; nothing written';
    ELSE
        SELECT @decision = decision, @result = result FROM dbo.vw_SCActionDecision WHERE entry_id = @entry_id;
    IF @decision IS NULL
        SELECT @decision = 'REFUSED', @result = 'REFUSED: decision could not be evaluated; nothing written';
    -- Values changed by an authorized approver: the approval stands unless a check refuses.
    IF @revision > 1 AND @changed_by IS NOT NULL AND @decision IN ('RELEASED', 'PENDING_APPROVAL')
        SELECT @decision = 'APPROVED', @result = 'APPROVED with changes by ' + @changed_by;

    SELECT @hours = COALESCE(TRY_CAST(value AS INT), 24) FROM dbo.SCSetting WHERE name = 'approval_hours';
    UPDATE r SET status = @decision, result = @result, decided_at = SYSUTCDATETIME(), updated_at = SYSUTCDATETIME(),
                 approver_role = CASE WHEN @decision = 'PENDING_APPROVAL' THEN COALESCE(l.approver_role, 'Supply chain lead') END,
                 approval_expires_at = CASE WHEN @decision = 'PENDING_APPROVAL' THEN DATEADD(HOUR, COALESCE(@hours, 24), SYSUTCDATETIME()) END
      FROM dbo.SCActionRequest r LEFT JOIN dbo.SCLimit l ON l.action_name = r.action_name
     WHERE r.entry_id = @entry_id AND r.status = 'RECEIVED';

    IF @decision = 'PENDING_APPROVAL'
        INSERT INTO dbo.SCApproval (approval_id, entry_id, revision, agent_id, action_name, headline, body, parameters_json, approver_role, expires_at)
        SELECT CONVERT(NVARCHAR(60), NEWID()), r.entry_id, r.revision, r.agent_id, r.action_name, r.headline,
               COALESCE(r.result + CHAR(10) + CHAR(10), '') + COALESCE(r.body, ''), r.parameters_json, r.approver_role, r.approval_expires_at
          FROM dbo.SCActionRequest r WHERE r.entry_id = @entry_id;

    IF @action_name = 'record-team-response' AND @decision IN ('RELEASED', 'APPROVED')
        INSERT INTO dbo.SCResponseCase (case_id, team_id, subject_type, subject_id, response, owner_agent, closes_at, note)
        SELECT r.entry_id, r.team_id, JSON_VALUE(r.parameters_json, '$.subject_type'), JSON_VALUE(r.parameters_json, '$.subject_id'),
               JSON_VALUE(r.parameters_json, '$.response'), JSON_VALUE(r.parameters_json, '$.owner_agent'),
               DATEADD(DAY, TRY_CAST(JSON_VALUE(r.parameters_json, '$.days_open') AS INT), SYSUTCDATETIME()), r.headline
          FROM dbo.SCActionRequest r WHERE r.entry_id = @entry_id;

    -- First decision: the agent gets a reply. Re-check after a change: the agent gets an observation.
    SET @event = CASE WHEN @revision > 1 THEN 'APPROVAL_DECIDED' ELSE 'DECIDED' END;
    EXEC dbo.usp_SCLogTransition @entry_id, 'RECEIVED', @decision, @result, 'pipeline', @event;
END;
GO

IF OBJECT_ID('dbo.usp_SCActionIntake','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCActionIntake;
GO
CREATE PROCEDURE dbo.usp_SCActionIntake @inbox_id BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @topic NVARCHAR(300), @action_id NVARCHAR(100), @agent_id NVARCHAR(100), @plan_id NVARCHAR(100), @task_id NVARCHAR(100),
            @action_name NVARCHAR(60), @reply_to NVARCHAR(300), @headline NVARCHAR(300), @body NVARCHAR(MAX), @message NVARCHAR(MAX),
            @team NVARCHAR(100), @pj NVARCHAR(MAX), @prefix NVARCHAR(200), @state NVARCHAR(20) = 'ACCEPTED', @note NVARCHAR(400), @inbox BIGINT = @inbox_id;
    SELECT @topic = topic, @action_id = action_id, @agent_id = agent_id, @plan_id = plan_id, @task_id = task_id, @action_name = action_name,
           @reply_to = reply_to, @headline = headline, @body = body, @message = parameters_json
      FROM dbo.SCActionInbox WHERE inbox_id = @inbox_id AND state = 'NEW';
    IF @@ROWCOUNT = 0 RETURN;
    -- Topic is XMAGS/<team_id>/CMD/plan/action/<agent>: the team is the second level.
    SET @team = CASE WHEN @topic LIKE 'XMAGS/_%/%' THEN SUBSTRING(@topic, 7, CHARINDEX('/', @topic, 7) - 7) END;
    -- Parameters may arrive at the root of the message or under "parameters"
    SET @pj = CASE WHEN ISJSON(@message) = 1 AND ISJSON(JSON_QUERY(@message, '$.parameters')) = 1 THEN JSON_QUERY(@message, '$.parameters')
                   WHEN ISJSON(@message) = 1 THEN @message END;
    UPDATE dbo.SCActionInbox SET team_id = @team, topic_agent = RIGHT(@topic, CHARINDEX('/', REVERSE(@topic) + '/') - 1), parameters_json = @pj
     WHERE inbox_id = @inbox_id;

    SELECT @prefix = reply_topic_prefix FROM dbo.SCTeamScope WHERE team_id = @team AND active = 1;
    IF @team IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = @team AND active = 1)
        SELECT @state = 'OUT_OF_SCOPE', @note = 'team not served by this pipeline';
    ELSE IF NULLIF(@action_id, '') IS NULL OR NULLIF(@action_name, '') IS NULL OR @pj IS NULL
        SELECT @state = 'INVALID', @note = 'action id, action name or parameters missing';
    ELSE IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = @team AND agent_id = @agent_id)
        SELECT @state = 'OUT_OF_SCOPE', @note = 'agent is not a member of this team';
    ELSE IF @prefix IS NOT NULL AND COALESCE(@reply_to, '') NOT LIKE @prefix + '%'
        SELECT @state = 'OUT_OF_SCOPE', @note = 'reply_to is outside the team''s reply topics';
    ELSE IF EXISTS (SELECT 1 FROM dbo.SCActionRequest WHERE entry_id = @action_id)
        SELECT @state = 'DUPLICATE', @note = 'action id already received; the recorded answer is sent again';

    IF @state = 'DUPLICATE'
        -- Idempotent reply: send the recorded decision again rather than deciding twice.
        INSERT INTO dbo.SCActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, mags_status, result)
        SELECT TOP 1 'DECIDED', e.entry_id, e.team_id, e.agent_id, e.action_name, e.reply_to, e.headline, e.req_status, e.mags_status, e.result
          FROM dbo.SCActionEvent e WHERE e.entry_id = @action_id AND e.event_type = 'DECIDED' ORDER BY e.event_seq DESC;

    IF @state = 'ACCEPTED'
    BEGIN
        INSERT INTO dbo.SCActionRequest (entry_id, team_id, agent_id, plan_id, task_id, action_name, reply_to, parameters_json, headline, body, dedupe_key)
        VALUES (@action_id, @team, @agent_id, @plan_id, @task_id, @action_name, @reply_to, @pj, @headline, @body,
            CASE @action_name
              WHEN 'create-replenishment-request'  THEN JSON_VALUE(@pj, '$.sku') + '@' + JSON_VALUE(@pj, '$.site')
              WHEN 'create-purchase-order-draft'   THEN JSON_VALUE(@pj, '$.source_id') + '|' + JSON_VALUE(@pj, '$.supplier_id') + '|' + JSON_VALUE(@pj, '$.sku')
              WHEN 'propose-quality-hold'          THEN JSON_VALUE(@pj, '$.lot_id')
              WHEN 'propose-planning-change'       THEN JSON_VALUE(@pj, '$.sku') + '@' + JSON_VALUE(@pj, '$.site') + '|' + JSON_VALUE(@pj, '$.parameter')
              WHEN 'propose-master-data-correction' THEN JSON_VALUE(@pj, '$.record_type') + ':' + JSON_VALUE(@pj, '$.record_id') + '|' + JSON_VALUE(@pj, '$.field')
              WHEN 'record-supplier-response'      THEN JSON_VALUE(@pj, '$.message_id')
              WHEN 'allocate-order'                THEN JSON_VALUE(@pj, '$.order_id')
              WHEN 'create-return'                 THEN JSON_VALUE(@pj, '$.order_id')
              WHEN 'start-negotiation'             THEN JSON_VALUE(@pj, '$.supplier_id') + '|' + JSON_VALUE(@pj, '$.sku')
              WHEN 'send-counter-offer'            THEN JSON_VALUE(@pj, '$.negotiation_id') + '|' + JSON_VALUE(@pj, '$.offer_id')
              WHEN 'accept-offer'                  THEN JSON_VALUE(@pj, '$.negotiation_id')
              WHEN 'end-negotiation'               THEN JSON_VALUE(@pj, '$.negotiation_id')
              WHEN 'propose-plan-adjustment'       THEN JSON_VALUE(@pj, '$.plan_line_id')
              WHEN 'record-team-response'          THEN JSON_VALUE(@pj, '$.subject_id')
            END);
    END;

    UPDATE dbo.SCActionInbox SET state = @state, note = @note WHERE inbox_id = @inbox;
    IF @state = 'ACCEPTED' EXEC dbo.usp_SCDecideAction @action_id;
END;
GO

IF OBJECT_ID('dbo.usp_SCApplyApproval','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCApplyApproval;
GO
CREATE PROCEDURE dbo.usp_SCApplyApproval @approval_id NVARCHAR(60)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @entry NVARCHAR(100), @card_rev INT, @decision NVARCHAR(20), @by NVARCHAR(100), @role NVARCHAR(40), @expires DATETIME2,
            @changed NVARCHAR(MAX), @note NVARCHAR(MAX), @req_status NVARCHAR(20), @req_rev INT, @params NVARCHAR(MAX),
            @err NVARCHAR(400), @k NVARCHAR(200), @v NVARCHAR(MAX), @to NVARCHAR(20), @result NVARCHAR(400);
    SELECT @entry = entry_id, @card_rev = revision, @decision = UPPER(LTRIM(RTRIM(decision))), @by = decided_by, @role = approver_role,
           @expires = expires_at, @changed = changed_parameters_json, @note = decision_note
      FROM dbo.SCApproval WITH (UPDLOCK, HOLDLOCK) WHERE approval_id = @approval_id AND state = 'PENDING' AND decision IS NOT NULL;
    IF @entry IS NULL RETURN;
    SELECT @req_status = status, @req_rev = revision, @params = parameters_json
      FROM dbo.SCActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry;

    IF @decision NOT IN ('APPROVED', 'REJECTED', 'CHANGED') SET @err = 'decision must be APPROVED, REJECTED or CHANGED';
    ELSE IF NOT EXISTS (SELECT 1 FROM dbo.SCApprover WHERE user_name = @by AND approver_role = @role) SET @err = 'decided_by is not an approver with role ' + @role;
    ELSE IF @expires < SYSUTCDATETIME() SET @err = 'card expired before the decision';
    ELSE IF @req_status <> 'PENDING_APPROVAL' OR @req_rev <> @card_rev SET @err = 'request is no longer waiting for this card';
    ELSE IF @decision = 'CHANGED' AND (ISJSON(@changed) = 0 OR LEFT(LTRIM(@changed), 1) <> '{') SET @err = 'CHANGED needs changed_parameters_json as a JSON object';

    IF @err IS NULL AND @decision = 'CHANGED'
    BEGIN
        DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT [key], [value] FROM OPENJSON(@changed);
        OPEN c; FETCH NEXT FROM c INTO @k, @v;
        WHILE @@FETCH_STATUS = 0 AND @err IS NULL
        BEGIN
            IF JSON_VALUE(@params, '$."' + @k + '"') IS NULL SET @err = 'changed parameter ' + @k + ' is not a parameter of this action';
            ELSE SET @params = JSON_MODIFY(@params, '$."' + @k + '"', @v);
            FETCH NEXT FROM c INTO @k, @v;
        END;
        CLOSE c; DEALLOCATE c;
    END;

    IF @err IS NOT NULL
    BEGIN
        -- The card stays open; the approvals app shows the error and the person decides again.
        UPDATE dbo.SCApproval SET decision_error = @err, decision = NULL, decided_by = NULL, decided_at = NULL WHERE approval_id = @approval_id;
        IF @err = 'card expired before the decision' OR @err = 'request is no longer waiting for this card'
            UPDATE dbo.SCApproval SET state = CASE WHEN @err LIKE 'card expired%' THEN 'EXPIRED' ELSE 'VOID' END WHERE approval_id = @approval_id;
        RETURN;
    END;

    UPDATE dbo.SCApproval SET state = 'DECIDED', decision = @decision, decision_error = NULL, decided_at = COALESCE(decided_at, SYSUTCDATETIME()) WHERE approval_id = @approval_id;
    IF @decision IN ('APPROVED', 'REJECTED')
    BEGIN
        SET @to = @decision;
        SET @result = @decision + ' by ' + @by + COALESCE(': ' + LEFT(@note, 300), '');
        UPDATE dbo.SCActionRequest SET status = @to, result = @result, updated_at = SYSUTCDATETIME() WHERE entry_id = @entry;
        EXEC dbo.usp_SCLogTransition @entry, 'PENDING_APPROVAL', @to, @result, @by, 'APPROVAL_DECIDED';
    END
    ELSE
    BEGIN
        -- CHANGED: the person's values become a new revision and go through every check again.
        UPDATE dbo.SCActionRequest SET status = 'RECEIVED', parameters_json = @params, revision = revision + 1, changed_by = @by,
               result = 'CHANGED by ' + @by + '; re-checking', updated_at = SYSUTCDATETIME() WHERE entry_id = @entry;
        EXEC dbo.usp_SCLogTransition @entry, 'PENDING_APPROVAL', 'RECEIVED', 'CHANGED; re-checking the new values', @by, NULL;
        EXEC dbo.usp_SCDecideAction @entry;
    END;
END;
GO

IF OBJECT_ID('dbo.usp_SCRecordReceipt','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCRecordReceipt;
GO
CREATE PROCEDURE dbo.usp_SCRecordReceipt @receipt_id BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @entry_id NVARCHAR(100), @external_ref NVARCHAR(100), @detail NVARCHAR(1000), @status NVARCHAR(20), @to NVARCHAR(20), @ok BIT = 0, @result NVARCHAR(400);
    SELECT @entry_id = entry_id, @to = UPPER(LTRIM(RTRIM(receipt_type))), @external_ref = external_ref, @detail = detail
      FROM dbo.SCActionReceipt WHERE receipt_id = @receipt_id AND state = 'NEW';
    IF @entry_id IS NULL RETURN;
    SELECT @status = status FROM dbo.SCActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry_id;
    IF (@to = 'DISPATCHED' AND @status IN ('RELEASED', 'APPROVED'))
       OR (@to IN ('CONFIRMED', 'FAILED') AND @status IN ('RELEASED', 'APPROVED', 'DISPATCHED', 'UNKNOWN'))
        SET @ok = 1;
    IF @ok = 0
    BEGIN
        UPDATE dbo.SCActionReceipt SET state = 'REJECTED',
               note = CASE WHEN @status IS NULL THEN 'unknown entry_id' ELSE 'receipt ' + COALESCE(@to, '?') + ' not allowed when the request is ' + @status END
         WHERE receipt_id = @receipt_id;
        RETURN;
    END;
    SET @result = @to + COALESCE(' (' + @external_ref + ')', '') + COALESCE(': ' + LEFT(@detail, 300), '');
    UPDATE dbo.SCActionRequest SET status = @to, external_ref = COALESCE(@external_ref, external_ref), result = @result,
           dispatched_at = CASE WHEN @to = 'DISPATCHED' THEN SYSUTCDATETIME() ELSE dispatched_at END,
           outcome_at = CASE WHEN @to IN ('CONFIRMED', 'FAILED') THEN SYSUTCDATETIME() ELSE outcome_at END,
           updated_at = SYSUTCDATETIME()
     WHERE entry_id = @entry_id;
    UPDATE dbo.SCActionReceipt SET state = 'APPLIED' WHERE receipt_id = @receipt_id;
    DECLARE @event NVARCHAR(20) = CASE WHEN @to = 'DISPATCHED' THEN 'DISPATCHED' ELSE 'OUTCOME' END;
    EXEC dbo.usp_SCLogTransition @entry_id, @status, @to, @result, 'site integration', @event;
END;
GO

IF OBJECT_ID('dbo.usp_SCHousekeeping','P') IS NOT NULL DROP PROCEDURE dbo.usp_SCHousekeeping;
GO
CREATE PROCEDURE dbo.usp_SCHousekeeping
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hours INT;
    DECLARE @e TABLE (entry_id NVARCHAR(100));
    SELECT @hours = COALESCE(TRY_CAST(value AS INT), 24) FROM dbo.SCSetting WHERE name = 'outcome_timeout_hours';
    -- Approval cards not decided in time expire; the agent sees it as an observation.
    UPDATE dbo.SCActionRequest SET status = 'EXPIRED', result = 'EXPIRED: not decided in time; nothing written', updated_at = SYSUTCDATETIME()
    OUTPUT inserted.entry_id INTO @e
     WHERE status = 'PENDING_APPROVAL' AND approval_expires_at < SYSUTCDATETIME();
    UPDATE a SET state = 'EXPIRED' FROM dbo.SCApproval a JOIN @e x ON x.entry_id = a.entry_id WHERE a.state = 'PENDING';
    INSERT INTO dbo.SCAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, 'PENDING_APPROVAL', 'EXPIRED', r.result, 'pipeline', r.parameters_json
      FROM dbo.SCActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    INSERT INTO dbo.SCActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, result)
    SELECT 'EXPIRED', r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, 'EXPIRED', r.result
      FROM dbo.SCActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    DELETE FROM @e;
    -- Dispatched actions with no confirmation in time become UNKNOWN: a person checks the customer's system.
    UPDATE dbo.SCActionRequest SET status = 'UNKNOWN', result = 'UNKNOWN: no confirmation from the site integration in time', updated_at = SYSUTCDATETIME()
    OUTPUT inserted.entry_id INTO @e
     WHERE status = 'DISPATCHED' AND dispatched_at < DATEADD(HOUR, -COALESCE(@hours, 24), SYSUTCDATETIME());
    INSERT INTO dbo.SCAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, 'DISPATCHED', 'UNKNOWN', r.result, 'pipeline', r.parameters_json
      FROM dbo.SCActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    INSERT INTO dbo.SCActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, result)
    SELECT 'OUTCOME', r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, 'UNKNOWN', r.result
      FROM dbo.SCActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    -- Coordinated responses close when their time is up.
    UPDATE dbo.SCResponseCase SET status = 'Closed' WHERE status = 'Open' AND closes_at <= SYSUTCDATETIME();
END;
GO

-- ---------------------------------------------------------------------------
-- Triggers: the only entry points. Each processes the rows its statement wrote.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.SCHousekeepingTick','U') IS NULL
CREATE TABLE dbo.SCHousekeepingTick (     -- Stream 23 inserts one row a minute; the trigger does the work
    tick_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, ticked_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), tick NVARCHAR(10) NULL);
GO
-- One-row clock read by Stream 23 (SQL Context, poll 60 s); each poll inserts one tick.
IF OBJECT_ID('dbo.vw_SCHousekeepingTick','V') IS NOT NULL DROP VIEW dbo.vw_SCHousekeepingTick;
GO
CREATE VIEW dbo.vw_SCHousekeepingTick AS SELECT CAST('tick' AS NVARCHAR(10)) AS tick, SYSUTCDATETIME() AS ticked_at;
GO

IF OBJECT_ID('dbo.trg_SCActionInbox_Process','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCActionInbox_Process;
GO
CREATE TRIGGER dbo.trg_SCActionInbox_Process ON dbo.SCActionInbox AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT inbox_id FROM inserted ORDER BY inbox_id;
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_SCActionIntake @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_SCApproval_Decided','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCApproval_Decided;
GO
CREATE TRIGGER dbo.trg_SCApproval_Decided ON dbo.SCApproval AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- the procedure's own updates to the card do not re-run it
    DECLARE @id NVARCHAR(60);
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT n.approval_id FROM inserted n JOIN deleted d ON d.approval_id = n.approval_id
         WHERE n.state = 'PENDING' AND n.decision IS NOT NULL AND (d.decision IS NULL OR d.decision <> n.decision OR COALESCE(d.decided_by, '') <> COALESCE(n.decided_by, ''));
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_SCApplyApproval @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_SCActionReceipt_Apply','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCActionReceipt_Apply;
GO
CREATE TRIGGER dbo.trg_SCActionReceipt_Apply ON dbo.SCActionReceipt AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT receipt_id FROM inserted ORDER BY receipt_id;
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_SCRecordReceipt @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_SCHousekeepingTick','TR') IS NOT NULL DROP TRIGGER dbo.trg_SCHousekeepingTick;
GO
CREATE TRIGGER dbo.trg_SCHousekeepingTick ON dbo.SCHousekeepingTick AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.usp_SCHousekeeping;
    DELETE FROM dbo.SCHousekeepingTick WHERE ticked_at < DATEADD(DAY, -1, SYSUTCDATETIME());
END;
GO

-- ---------------------------------------------------------------------------
-- Part 6  Observation views, one per agent profile
-- target_agent is empty for business events and the agent concerned for ACTION_UPDATE and TEAM_RESPONSE;
-- each observation stream keeps business events and its own agent's updates.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_SCEvents_SUPFU','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_SUPFU;
GO
CREATE VIEW dbo.vw_SCEvents_SUPFU AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'U-' + p.po_number, MAX(p.confirmation_due_at), 'PO_UNCONFIRMED', p.po_number, '',
           'PO ' + p.po_number + ' to ' + MAX(p.supplier_id) + ' is not confirmed; confirmation was due ' + CONVERT(VARCHAR(16), MAX(p.confirmation_due_at), 120)
      FROM dbo.SCPurchaseOrder p WHERE p.status = 'Open' AND p.confirmation_due_at <= SYSUTCDATETIME() GROUP BY p.po_number
    UNION ALL
    SELECT 'L-' + p.po_number + '-' + CONVERT(VARCHAR(10), MIN(COALESCE(p.confirmed_date, p.requested_date)), 120),
           CAST(DATEADD(DAY, 1, MIN(COALESCE(p.confirmed_date, p.requested_date))) AS DATETIME2), 'PO_LATE', p.po_number, '',
           'PO ' + p.po_number + ' from ' + MAX(p.supplier_id) + ' is late: due ' + CONVERT(VARCHAR(10), MIN(COALESCE(p.confirmed_date, p.requested_date)), 120)
      FROM dbo.SCPurchaseOrder p WHERE p.status IN ('Open','Confirmed','Changed')
     GROUP BY p.po_number HAVING MIN(COALESCE(p.confirmed_date, p.requested_date)) < CAST(SYSUTCDATETIME() AS DATE)
    UNION ALL
    SELECT 'M-' + m.message_id, m.received_at, 'SUPPLIER_MESSAGE', m.po_number, '',
           'Message ' + m.message_id + ' from ' + m.supplier_id + ' about PO ' + m.po_number + ': ' + LEFT(COALESCE(m.subject, '') + ' ' + m.body, 400)
      FROM dbo.SCSupplierMessage m WHERE m.direction = 'Inbound'
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_REPL','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_REPL;
GO
CREATE VIEW dbo.vw_SCEvents_REPL AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'R-' + i.sku + '@' + i.site + '-' + CONVERT(VARCHAR(19), i.below_rop_since, 126), i.below_rop_since, 'BELOW_REORDER_POINT', i.sku + '@' + i.site, '',
           i.sku + ' at ' + i.site + ': available ' + CONVERT(VARCHAR(20), i.available) + ' plus open receipts ' + CONVERT(VARCHAR(20), i.open_po_qty) + ' is below the reorder point'
      FROM dbo.SCInventory i WHERE i.below_rop_since IS NOT NULL
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_ORDER','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_ORDER;
GO
CREATE VIEW dbo.vw_SCEvents_ORDER AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'C-' + m.message_id, m.received_at, 'CUSTOMER_MESSAGE', COALESCE(m.order_id, m.customer_id), '',
           'Customer ' + m.customer_id + COALESCE(' about order ' + m.order_id, '') + ': ' + LEFT(m.body, 400)
      FROM dbo.SCCustomerMessage m WHERE m.direction = 'Inbound'
    UNION ALL
    SELECT 'P-' + o.order_id + '-' + CONVERT(VARCHAR(10), o.eta_date, 120), o.updated_at, 'PROMISE_AT_RISK', o.order_id, '',
           'Order ' + o.order_id + ' for ' + o.customer_id + ': ETA ' + CONVERT(VARCHAR(10), o.eta_date, 120) + ' is after the promised date ' + CONVERT(VARCHAR(10), o.promised_date, 120)
      FROM dbo.SCSalesOrder o WHERE o.delivery_date IS NULL AND o.eta_date > o.promised_date AND o.status NOT IN ('Cancelled')
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_QUAL','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_QUAL;
GO
CREATE VIEW dbo.vw_SCEvents_QUAL AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'Q-' + r.lot_id, MAX(r.inspected_at), 'INSPECTION_FAIL', r.lot_id, '',
           'Lot ' + r.lot_id + ' (' + MAX(r.sku) + ', supplier ' + COALESCE(MAX(r.supplier_id), '?') + ') failed: ' + STRING_AGG(r.characteristic, ', ')
      FROM dbo.SCInspectionResult r WHERE r.result = 'FAIL' GROUP BY r.lot_id
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_MDM','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_MDM;
GO
CREATE VIEW dbo.vw_SCEvents_MDM AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'D-' + i.issue_id, i.found_at, 'DATA_ISSUE', i.record_type + ':' + i.record_id, '',
           i.record_type + ' ' + i.record_id + ' failed ' + i.check_name + COALESCE(': ' + i.detail, '') + COALESCE(' (likely duplicate of ' + i.duplicate_of + ')', '')
      FROM dbo.SCMasterDataIssue i WHERE i.resolved_at IS NULL
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_PROC','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_PROC;
GO
CREATE VIEW dbo.vw_SCEvents_PROC AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'Q-' + q.req_id, q.created_at, 'REQUISITION', q.req_id, '',
           'Requisition ' + q.req_id + ': ' + CONVERT(VARCHAR(20), q.qty) + ' of ' + q.sku + ' for ' + q.site + ' by ' + CONVERT(VARCHAR(10), q.need_by, 120) + COALESCE(', RFQ ' + q.rfq_id, '')
      FROM dbo.SCRequisition q WHERE q.status = 'Open'
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_FULFIL','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_FULFIL;
GO
CREATE VIEW dbo.vw_SCEvents_FULFIL AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'O-' + o.order_id, o.updated_at, 'ORDER_READY', o.order_id, '',
           'Order ' + o.order_id + ' for ' + o.customer_id + ' is ready to allocate, value ' + CONVERT(VARCHAR(20), o.order_value) + ', promised ' + CONVERT(VARCHAR(10), o.promised_date, 120)
      FROM dbo.SCSalesOrder o WHERE o.status = 'Ready to allocate'
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_RISK','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_RISK;
GO
CREATE VIEW dbo.vw_SCEvents_RISK AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'S-' + r.signal_id, r.ingested_at, 'RISK_SIGNAL', r.supplier_id, '',
           r.severity + ' ' + r.signal_type + ' signal for ' + r.supplier_id + ' (' + r.source + '): ' + LEFT(r.summary, 400)
      FROM dbo.SCRiskSignal r
    UNION ALL
    SELECT 'T-' + s.supplier_id + '-' + CONVERT(VARCHAR(10), CAST(s.updated_at AS DATE), 120), s.updated_at, 'DELIVERY_PERFORMANCE_DROP', s.supplier_id, '',
           s.supplier_id + ' on-time delivery is ' + CONVERT(VARCHAR(10), s.on_time_delivery_pct) + '% (actual lead time ' + CONVERT(VARCHAR(10), COALESCE(s.actual_lead_time_days, 0)) + ' days, quoted ' + CONVERT(VARCHAR(10), COALESCE(s.quoted_lead_time_days, 0)) + ')'
      FROM dbo.SCSupplier s WHERE s.on_time_delivery_pct < 90
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_DEMAND','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_DEMAND;
GO
CREATE VIEW dbo.vw_SCEvents_DEMAND AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'F-' + d.sku + '@' + d.site + '-' + CONVERT(VARCHAR(10), MAX(d.week_start), 120), MAX(d.loaded_at), 'SUSTAINED_DEMAND_SHIFT', d.sku + '@' + d.site, '',
           d.sku + ' at ' + d.site + ': demand differed from forecast by more than 20% in each of the last 4 weeks'
      FROM dbo.SCDemandHistory d WHERE d.week_start >= DATEADD(WEEK, -4, CAST(SYSUTCDATETIME() AS DATE))
     GROUP BY d.sku, d.site HAVING COUNT(*) >= 4 AND MIN(CASE WHEN d.demand = 0 THEN 0 ELSE ABS(d.demand - d.forecast) / d.demand END) > 0.2
    UNION ALL
    SELECT 'LT-' + s.supplier_id + '-' + CONVERT(VARCHAR(10), CAST(s.updated_at AS DATE), 120), s.updated_at, 'LEAD_TIME_DRIFT', s.supplier_id, '',
           s.supplier_id + ' actual lead time ' + CONVERT(VARCHAR(10), s.actual_lead_time_days) + ' days against quoted ' + CONVERT(VARCHAR(10), s.quoted_lead_time_days)
      FROM dbo.SCSupplier s WHERE s.quoted_lead_time_days > 0 AND s.actual_lead_time_days >= 1.2 * s.quoted_lead_time_days
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_CAUSE','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_CAUSE;
GO
CREATE VIEW dbo.vw_SCEvents_CAUSE AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'X-PO-' + p.po_number, CAST(DATEADD(DAY, 1, MIN(COALESCE(p.confirmed_date, p.requested_date))) AS DATETIME2), 'DISRUPTION', 'late_po:' + p.po_number, '',
           'Late PO ' + p.po_number + ' from ' + MAX(p.supplier_id)
      FROM dbo.SCPurchaseOrder p WHERE p.status IN ('Open','Confirmed','Changed') GROUP BY p.po_number
     HAVING MIN(COALESCE(p.confirmed_date, p.requested_date)) < CAST(SYSUTCDATETIME() AS DATE)
    UNION ALL
    SELECT 'X-SO-' + i.sku + '@' + i.site + '-' + CONVERT(VARCHAR(19), i.stockout_since, 126), i.stockout_since, 'DISRUPTION', 'stockout:' + i.sku + '@' + i.site, '',
           'Stockout of ' + i.sku + ' at ' + i.site
      FROM dbo.SCInventory i WHERE i.stockout_since IS NOT NULL
    UNION ALL
    SELECT 'X-LD-' + o.order_id, o.updated_at, 'DISRUPTION', 'late_delivery:' + o.order_id, '',
           'Order ' + o.order_id + ' delivered ' + CONVERT(VARCHAR(10), o.delivery_date, 120) + ', promised ' + CONVERT(VARCHAR(10), o.promised_date, 120)
      FROM dbo.SCSalesOrder o WHERE o.delivery_date > o.promised_date
    UNION ALL
    SELECT 'CR-' + r.run_id, r.run_at, 'CAUSAL_RUN_READY', r.target_type + ':' + r.target_id, '',
           'Causal run ' + r.run_id + ' ready for ' + r.target_type + ' ' + r.target_id
      FROM dbo.SCCausalRun r
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_CINV','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_CINV;
GO
CREATE VIEW dbo.vw_SCEvents_CINV AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'SO-' + i.sku + '@' + i.site + '-' + CONVERT(VARCHAR(19), i.stockout_since, 126), i.stockout_since, 'STOCKOUT', i.sku + '@' + i.site, '',
           'Stockout of ' + i.sku + ' at ' + i.site
      FROM dbo.SCInventory i WHERE i.stockout_since IS NOT NULL
    UNION ALL
    SELECT 'CR-' + r.run_id, r.run_at, 'CAUSAL_RUN_READY', r.target_type + ':' + r.target_id, '',
           'Causal run ' + r.run_id + ' ready for stockout ' + r.target_id
      FROM dbo.SCCausalRun r WHERE r.target_type = 'stockout'
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_NEGOT','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_NEGOT;
GO
CREATE VIEW dbo.vw_SCEvents_NEGOT AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'NO-' + o.offer_id, o.received_at, 'SUPPLIER_OFFER', o.negotiation_id + ':' + o.offer_id, '',
           'Offer ' + o.offer_id + ' in ' + o.negotiation_id + ' round ' + CONVERT(VARCHAR(5), o.round_no) + ': ' + CONVERT(VARCHAR(20), o.unit_price) + ' x ' + CONVERT(VARCHAR(20), o.qty) + ' by ' + CONVERT(VARCHAR(10), o.delivery_date, 120)
      FROM dbo.SCNegotiationOffer o WHERE o.party = 'Supplier'
    UNION ALL
    SELECT 'NR-' + r.offer_id, r.computed_at, 'RECOMMENDATION_READY', r.negotiation_id + ':' + r.offer_id, '',
           'Negotiation Engine recommends ' + r.response + ' for offer ' + r.offer_id + ' in ' + r.negotiation_id
      FROM dbo.SCNegotiationRecommendation r
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_BUYER','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_BUYER;
GO
CREATE VIEW dbo.vw_SCEvents_BUYER AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'Q-' + q.req_id, q.created_at, 'REQUISITION', q.req_id, '',
           'Requisition ' + q.req_id + ': ' + CONVERT(VARCHAR(20), q.qty) + ' of ' + q.sku + ' for ' + q.site + ' by ' + CONVERT(VARCHAR(10), q.need_by, 120) + COALESCE(', RFQ ' + q.rfq_id, '')
      FROM dbo.SCRequisition q WHERE q.status = 'Open'
    UNION ALL
    SELECT 'NC-' + n.negotiation_id, n.updated_at, 'NEGOTIATION_CLOSED', n.negotiation_id, '',
           'Negotiation ' + n.negotiation_id + ' with ' + n.supplier_id + ' for ' + n.sku + ' ' + n.status + COALESCE(' at ' + CONVERT(VARCHAR(20), n.agreed_price), '')
      FROM dbo.SCNegotiation n WHERE n.status IN ('Agreed','Ended')
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    UNION ALL
    SELECT 'RC-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent,
           'Coordinator chose ' + rc.response + ' for ' + rc.subject_type + ' ' + rc.subject_id + ', open until ' + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '')
      FROM dbo.SCResponseCase rc WHERE rc.status = 'Open'
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_COORD','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_COORD;
GO
CREATE VIEW dbo.vw_SCEvents_COORD AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'TA-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'TEAM_ACTION', e.entry_id, '',
           e.agent_id + ' ' + e.action_name + ' ' + e.req_status + ': ' + COALESCE(e.headline, '') + COALESCE(' (' + e.result + ')', '')
      FROM dbo.SCActionEvent e WHERE e.team_id = 'XMPRO-SC-CT-TEAM-001' AND e.agent_id <> 'SC-CT-COORD-AGENT-001'
    UNION ALL
    SELECT 'X-PO-' + p.po_number, CAST(DATEADD(DAY, 1, MIN(COALESCE(p.confirmed_date, p.requested_date))) AS DATETIME2), 'DISRUPTION', 'late_po:' + p.po_number, '',
           'Late PO ' + p.po_number + ' from ' + MAX(p.supplier_id)
      FROM dbo.SCPurchaseOrder p WHERE p.status IN ('Open','Confirmed','Changed') GROUP BY p.po_number
     HAVING MIN(COALESCE(p.confirmed_date, p.requested_date)) < CAST(SYSUTCDATETIME() AS DATE)
    UNION ALL
    SELECT 'X-SO-' + i.sku + '@' + i.site + '-' + CONVERT(VARCHAR(19), i.stockout_since, 126), i.stockout_since, 'DISRUPTION', 'stockout:' + i.sku + '@' + i.site, '',
           'Stockout of ' + i.sku + ' at ' + i.site
      FROM dbo.SCInventory i WHERE i.stockout_since IS NOT NULL
    UNION ALL
    SELECT 'X-LD-' + o.order_id, o.updated_at, 'DISRUPTION', 'late_delivery:' + o.order_id, '',
           'Order ' + o.order_id + ' delivered ' + CONVERT(VARCHAR(10), o.delivery_date, 120) + ', promised ' + CONVERT(VARCHAR(10), o.promised_date, 120)
      FROM dbo.SCSalesOrder o WHERE o.delivery_date > o.promised_date
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

IF OBJECT_ID('dbo.vw_SCEvents_DIP','V') IS NOT NULL DROP VIEW dbo.vw_SCEvents_DIP;
GO
CREATE VIEW dbo.vw_SCEvents_DIP AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.subject_id, e.target_agent, e.detail
  FROM (
    SELECT x.* FROM (
    SELECT 'PR-' + l.run_id + '-' + l.depot_id, MAX(r.run_at), 'NEW_PLAN_RUN', l.depot_id, '',
           'Plan run ' + l.run_id + ' for depot ' + l.depot_id + ': ' + CONVERT(VARCHAR(10), COUNT(*)) + ' lines'
      FROM dbo.SCPlanLine l JOIN dbo.SCPlanRun r ON r.run_id = l.run_id
     WHERE r.status IN ('Completed','Partial') GROUP BY l.run_id, l.depot_id
    UNION ALL
    SELECT 'PE-' + e.exception_id, e.raised_at, 'PLAN_EXCEPTION', e.depot_id, '',
           e.exception_type + ' at depot ' + e.depot_id + ' for ' + e.product + ' (run ' + e.run_id + ')' + COALESCE(': ' + e.detail, '')
      FROM dbo.SCPlanException e
    UNION ALL
    SELECT 'PO-' + o.override_id, o.overridden_at, 'PLAN_OVERRIDE', o.depot_id, '',
           'Depot ' + o.depot_id + ' ' + o.override_type + ' ' + o.product + COALESCE(' line ' + o.plan_line_id, '') + ' from ' + COALESCE(CONVERT(VARCHAR(20), o.original_qty), '-') + ' to ' + COALESCE(CONVERT(VARCHAR(20), o.new_qty), '-') + COALESCE(': ' + o.reason, '')
      FROM dbo.SCPlanOverride o
    UNION ALL
    SELECT 'LS-' + s.depot_id + '-' + s.product + '-' + CONVERT(VARCHAR(19), s.low_supply_since, 126), s.low_supply_since, 'DEPOT_LOW_SUPPLY', s.depot_id, '',
           'Depot ' + s.depot_id + ' ' + s.product + ' (' + s.container_type + '): ' + CONVERT(VARCHAR(10), s.days_of_supply) + ' days of supply, minimum ' + CONVERT(VARCHAR(10), s.minimum_days_of_supply) + COALESCE(', next planned delivery ' + CONVERT(VARCHAR(10), s.next_planned_delivery, 120), ', no planned delivery')
      FROM dbo.SCDepotStatus s WHERE s.low_supply_since IS NOT NULL
    UNION ALL
    SELECT 'E-' + CONVERT(VARCHAR(20), e.event_seq), e.created_at, 'ACTION_UPDATE', e.entry_id, e.agent_id,
           e.action_name + ' is now ' + e.req_status + ': ' + COALESCE(e.result, '') + ' (' + COALESCE(e.headline, '') + ')'
      FROM dbo.SCActionEvent e WHERE e.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
    ) x(event_id, event_timestamp, event_type, subject_id, target_agent, detail)
  ) e;
GO

-- ---------------------------------------------------------------------------
-- Part 7  Pipeline scope for the packages in this download
-- One row per team, agent and allowed action, taken from each package's team.json.
-- reply_topic_prefix is NULL (not checked) until the site confirms the MAGS reply topics.
-- Add the customer's approvers to dbo.SCApprover (user_name, approver_role) before go-live.
-- ---------------------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-ASSIST-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-ASSIST-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-ASSIST-TEAM-001' AND agent_id = 'SC-ASSIST-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-ASSIST-TEAM-001', 'SC-ASSIST-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-SUPFU-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-SUPFU-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-SUPFU-TEAM-001' AND agent_id = 'SC-SUPFU-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-SUPFU-TEAM-001', 'SC-SUPFU-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-SUPFU-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-SUPFU-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-SUPFU-TEAM-001' AND action_name = 'record-supplier-response') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-SUPFU-TEAM-001', 'record-supplier-response');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-SUPFU-TEAM-001' AND action_name = 'send-supplier-message') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-SUPFU-TEAM-001', 'send-supplier-message');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-REPL-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-REPL-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-REPL-TEAM-001' AND agent_id = 'SC-REPL-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-REPL-TEAM-001', 'SC-REPL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-REPL-TEAM-001' AND action_name = 'create-replenishment-request') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-REPL-TEAM-001', 'create-replenishment-request');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-REPL-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-REPL-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-ORDER-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-ORDER-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-ORDER-TEAM-001' AND agent_id = 'SC-ORDER-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-ORDER-TEAM-001', 'SC-ORDER-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-ORDER-TEAM-001' AND action_name = 'create-return') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-ORDER-TEAM-001', 'create-return');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-ORDER-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-ORDER-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-ORDER-TEAM-001' AND action_name = 'send-customer-message') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-ORDER-TEAM-001', 'send-customer-message');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-QUAL-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-QUAL-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-QUAL-TEAM-001' AND agent_id = 'SC-QUAL-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-QUAL-TEAM-001', 'SC-QUAL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-QUAL-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-QUAL-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-QUAL-TEAM-001' AND action_name = 'propose-quality-hold') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-QUAL-TEAM-001', 'propose-quality-hold');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-MDM-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-MDM-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-MDM-TEAM-001' AND agent_id = 'SC-MDM-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-MDM-TEAM-001', 'SC-MDM-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-MDM-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-MDM-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-MDM-TEAM-001' AND action_name = 'propose-master-data-correction') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-MDM-TEAM-001', 'propose-master-data-correction');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-PROC-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-PROC-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-PROC-TEAM-001' AND agent_id = 'SC-PROC-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-PROC-TEAM-001', 'SC-PROC-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-PROC-TEAM-001' AND action_name = 'create-purchase-order-draft') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-PROC-TEAM-001', 'create-purchase-order-draft');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-PROC-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-PROC-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-FULFIL-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-FULFIL-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-FULFIL-TEAM-001' AND agent_id = 'SC-FULFIL-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-FULFIL-TEAM-001', 'SC-FULFIL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-FULFIL-TEAM-001' AND action_name = 'allocate-order') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-FULFIL-TEAM-001', 'allocate-order');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-FULFIL-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-FULFIL-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-RISK-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-RISK-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-RISK-TEAM-001' AND agent_id = 'SC-RISK-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-RISK-TEAM-001', 'SC-RISK-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-RISK-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-RISK-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-RISK-TEAM-001' AND action_name = 'raise-risk-alert') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-RISK-TEAM-001', 'raise-risk-alert');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-DEMAND-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-DEMAND-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-DEMAND-TEAM-001' AND agent_id = 'SC-DEMAND-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-DEMAND-TEAM-001', 'SC-DEMAND-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DEMAND-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DEMAND-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DEMAND-TEAM-001' AND action_name = 'propose-planning-change') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DEMAND-TEAM-001', 'propose-planning-change');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-CAUSE-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-CAUSE-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CAUSE-TEAM-001' AND agent_id = 'SC-CAUSE-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CAUSE-TEAM-001', 'SC-CAUSE-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CAUSE-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CAUSE-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-CINV-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-CINV-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CINV-TEAM-001' AND agent_id = 'SC-CINV-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CINV-TEAM-001', 'SC-CINV-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CINV-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CINV-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CINV-TEAM-001' AND action_name = 'propose-planning-change') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CINV-TEAM-001', 'propose-planning-change');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-NEG-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-NEG-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND agent_id = 'SC-NEG-BUYER-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-NEG-TEAM-001', 'SC-NEG-BUYER-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND agent_id = 'SC-NEG-NEGOT-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-NEG-TEAM-001', 'SC-NEG-NEGOT-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND agent_id = 'SC-NEG-SUPFU-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-NEG-TEAM-001', 'SC-NEG-SUPFU-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'accept-offer') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'accept-offer');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'create-purchase-order-draft') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'create-purchase-order-draft');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'end-negotiation') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'end-negotiation');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'record-supplier-response') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'record-supplier-response');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'send-counter-offer') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'send-counter-offer');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'send-supplier-message') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'send-supplier-message');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-NEG-TEAM-001' AND action_name = 'start-negotiation') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-NEG-TEAM-001', 'start-negotiation');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-CT-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-CT-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-COORD-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-COORD-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-RISK-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-RISK-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-CAUSE-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-CAUSE-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-DEMAND-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-DEMAND-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-CINV-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-CINV-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-REPL-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-REPL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-BUYER-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-BUYER-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-NEGOT-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-NEGOT-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-SUPFU-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-SUPFU-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND agent_id = 'SC-CT-FULFIL-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-CT-TEAM-001', 'SC-CT-FULFIL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'accept-offer') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'accept-offer');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'allocate-order') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'allocate-order');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'create-purchase-order-draft') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'create-purchase-order-draft');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'create-replenishment-request') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'create-replenishment-request');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'end-negotiation') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'end-negotiation');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'propose-planning-change') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'propose-planning-change');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'raise-risk-alert') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'raise-risk-alert');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'record-supplier-response') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'record-supplier-response');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'record-team-response') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'record-team-response');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'send-counter-offer') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'send-counter-offer');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'send-supplier-message') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'send-supplier-message');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-CT-TEAM-001' AND action_name = 'start-negotiation') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-CT-TEAM-001', 'start-negotiation');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamScope WHERE team_id = 'XMPRO-SC-DIP-TEAM-001') INSERT INTO dbo.SCTeamScope (team_id) VALUES ('XMPRO-SC-DIP-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCTeamAgent WHERE team_id = 'XMPRO-SC-DIP-TEAM-001' AND agent_id = 'SC-DIP-AGENT-001') INSERT INTO dbo.SCTeamAgent (team_id, agent_id) VALUES ('XMPRO-SC-DIP-TEAM-001', 'SC-DIP-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DIP-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DIP-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DIP-TEAM-001' AND action_name = 'flag-override-pattern') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DIP-TEAM-001', 'flag-override-pattern');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DIP-TEAM-001' AND action_name = 'propose-plan-adjustment') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DIP-TEAM-001', 'propose-plan-adjustment');
IF NOT EXISTS (SELECT 1 FROM dbo.SCActionPermission WHERE team_id = 'XMPRO-SC-DIP-TEAM-001' AND action_name = 'send-depot-plan-briefing') INSERT INTO dbo.SCActionPermission (team_id, action_name) VALUES ('XMPRO-SC-DIP-TEAM-001', 'send-depot-plan-briefing');
GO

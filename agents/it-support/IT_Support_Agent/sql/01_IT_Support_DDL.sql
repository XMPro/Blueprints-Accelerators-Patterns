SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- IT Support Agent: tables and views behind Streams 01 to 11
-- Database: Masterdata (same as the Data Stream SQL blocks)
-- Requires SQL Server 2017 or later (STRING_AGG).
--
-- Tables written by the streams:
--   ITTicketMessage (06), ITWorkOrder (07, 11), ITTicket (08), ITTechnicianCard (09), ITAuditLog (06-10)
-- Views read by the streams:
--   vw_ITTicketEvents (01), vw_ITTicketLookup (02), vw_ITEquipment (03),
--   vw_ITTicketHistory (04), vw_ITTicketGate (05), vw_ITApprovalCheck and
--   vw_ITApprovedWorkOrderCards (11)
-- Needs SQL Server 2017 or later (STRING_AGG), database compatibility level 130 or higher.
--
-- Times are stored in UTC. Views give text times ('yyyy-mm-dd hh:mi:ss') so the JSON
-- Serializer does not have to handle DATETIME2; the DATETIME2 column stays as the
-- watermark or sort key.
-- Safe to re-run: tables are created only if missing, views are dropped and re-created.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Tables
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.ITUser','U') IS NULL
CREATE TABLE dbo.ITUser (
    username        NVARCHAR(100)  NOT NULL PRIMARY KEY,
    display_name    NVARCHAR(200)  NULL
);

IF OBJECT_ID('dbo.ITEquipment','U') IS NULL
CREATE TABLE dbo.ITEquipment (
    equipment_id    NVARCHAR(50)   NOT NULL PRIMARY KEY,
    username        NVARCHAR(100)  NOT NULL REFERENCES dbo.ITUser(username),
    type            NVARCHAR(50)   NOT NULL,
    model           NVARCHAR(100)  NULL,
    assigned_at     DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME()
);

IF OBJECT_ID('dbo.ITTicket','U') IS NULL
CREATE TABLE dbo.ITTicket (
    ticket_id           NVARCHAR(50)   NOT NULL PRIMARY KEY,
    username            NVARCHAR(100)  NOT NULL REFERENCES dbo.ITUser(username),
    message             NVARCHAR(MAX)  NOT NULL,
    ticket_status       NVARCHAR(30)   NOT NULL DEFAULT 'New',  -- New | Waiting for reporter | Waiting on work order | Closed
    sop_id              NVARCHAR(50)   NULL,     -- SOP read through the SOP MCP service
    waiting_since       DATETIME2      NULL,                    -- set by trg_ITTicket_WaitingSince
    resolution_summary  NVARCHAR(MAX)  NULL,
    created_at          DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME(),
    updated_at          DATETIME2      NULL,
    closed_at           DATETIME2      NULL
);

IF OBJECT_ID('dbo.ITTicketMessage','U') IS NULL
CREATE TABLE dbo.ITTicketMessage (
    message_id     NVARCHAR(50)   NOT NULL PRIMARY KEY,
    ticket_id      NVARCHAR(50)   NOT NULL REFERENCES dbo.ITTicket(ticket_id),
    direction      NVARCHAR(20)   NOT NULL,   -- ToReporter (agent, Stream 06) | FromReporter (portal or mail)
    message        NVARCHAR(MAX)  NOT NULL,
    headline       NVARCHAR(300)  NULL,
    is_question    BIT            NOT NULL DEFAULT 0,
    created_at     DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by     NVARCHAR(100)  NULL,
    delivered_at   DATETIME2      NULL        -- set by the portal or mail sender
);

IF OBJECT_ID('dbo.ITWorkOrder','U') IS NULL
CREATE TABLE dbo.ITWorkOrder (
    work_order_id    NVARCHAR(50)   NOT NULL PRIMARY KEY,
    ticket_id        NVARCHAR(50)   NOT NULL REFERENCES dbo.ITTicket(ticket_id),
    equipment_id     NVARCHAR(50)   NOT NULL REFERENCES dbo.ITEquipment(equipment_id),
    priority         NVARCHAR(10)   NOT NULL,  -- Low | Medium | High
    sop_id           NVARCHAR(50)   NULL,
    title            NVARCHAR(300)  NOT NULL,
    description      NVARCHAR(MAX)  NULL,
    wo_status        NVARCHAR(20)   NOT NULL DEFAULT 'Open',  -- Open | In progress | Completed | Cancelled
    completed_notes  NVARCHAR(MAX)  NULL,
    created_at       DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME(),
    created_by       NVARCHAR(100)  NULL,
    updated_at       DATETIME2      NULL,      -- set by the service desk tool on every status change
    source_card_id   NVARCHAR(50)   NULL       -- WO_APPROVAL card that created this order (Stream 11)
);

-- Upgrade path for databases built from version 1.0 of this script.
IF COL_LENGTH('dbo.ITWorkOrder', 'source_card_id') IS NULL
    ALTER TABLE dbo.ITWorkOrder ADD source_card_id NVARCHAR(50) NULL;
GO
-- One work order per approved card, even if Stream 11 delivers the same row twice.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_ITWorkOrder_SourceCard')
    CREATE UNIQUE INDEX UX_ITWorkOrder_SourceCard ON dbo.ITWorkOrder(source_card_id) WHERE source_card_id IS NOT NULL;
GO

IF OBJECT_ID('dbo.ITTechnicianCard','U') IS NULL
CREATE TABLE dbo.ITTechnicianCard (
    card_id        NVARCHAR(50)   NOT NULL PRIMARY KEY,
    ticket_id      NVARCHAR(50)   NULL,       -- NULL for an escalation about a pattern across tickets
    card_type      NVARCHAR(20)   NOT NULL,   -- ESCALATION | WO_APPROVAL
    severity       NVARCHAR(10)   NOT NULL,
    headline       NVARCHAR(300)  NOT NULL,
    body           NVARCHAR(MAX)  NOT NULL,
    equipment_id   NVARCHAR(50)   NULL,       -- WO_APPROVAL only
    priority       NVARCHAR(10)   NULL,
    sop_id         NVARCHAR(50)   NULL,
    state          NVARCHAR(20)   NOT NULL DEFAULT 'OPEN',   -- OPEN | ADDRESSED
    raised_by      NVARCHAR(100)  NOT NULL,
    created_at     DATETIME2      NOT NULL DEFAULT SYSUTCDATETIME(),
    decision       NVARCHAR(20)   NULL,       -- APPROVED | REJECTED | ACKNOWLEDGED (set by the IT Support app)
    decision_note  NVARCHAR(MAX)  NULL,
    decided_by     NVARCHAR(100)  NULL,
    decided_at     DATETIME2      NULL
);

IF OBJECT_ID('dbo.ITAuditLog','U') IS NULL
CREATE TABLE dbo.ITAuditLog (
    audit_id         NVARCHAR(50)   NOT NULL PRIMARY KEY,
    audit_timestamp  DATETIME2      NOT NULL,
    agent_id         NVARCHAR(100)  NULL,
    plan_id          NVARCHAR(100)  NULL,
    task_id          NVARCHAR(100)  NULL,
    entry_id         NVARCHAR(100)  NULL,
    action_name      NVARCHAR(100)  NULL,
    ticket_id        NVARCHAR(50)   NULL,
    result           NVARCHAR(400)  NULL,
    action_results   NVARCHAR(MAX)  NULL,
    stream_id        NVARCHAR(100)  NULL,
    trigger_source   NVARCHAR(50)   NULL
);
GO

-- waiting_since drives the 24 h and 72 h follow-ups in vw_ITTicketEvents
IF OBJECT_ID('dbo.trg_ITTicket_WaitingSince','TR') IS NOT NULL DROP TRIGGER dbo.trg_ITTicket_WaitingSince;
GO
CREATE TRIGGER dbo.trg_ITTicket_WaitingSince ON dbo.ITTicket AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    UPDATE t
       SET waiting_since = CASE WHEN i.ticket_status = 'Waiting for reporter' THEN SYSUTCDATETIME() ELSE NULL END
      FROM dbo.ITTicket t
      JOIN inserted i ON i.ticket_id = t.ticket_id
      JOIN deleted  d ON d.ticket_id = i.ticket_id
     WHERE i.ticket_status <> d.ticket_status;
END;
GO
-- A reporter reply clears the wait (the agent sets the status again after reading it)
IF OBJECT_ID('dbo.trg_ITTicketMessage_Reply','TR') IS NOT NULL DROP TRIGGER dbo.trg_ITTicketMessage_Reply;
GO
CREATE TRIGGER dbo.trg_ITTicketMessage_Reply ON dbo.ITTicketMessage AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    UPDATE t SET waiting_since = NULL
      FROM dbo.ITTicket t JOIN inserted i ON i.ticket_id = t.ticket_id
     WHERE i.direction = 'FromReporter';
END;
GO

-- -----------------------------------------------------------------------------
-- Helper: is there a question to the reporter with no reply after it?
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITUnansweredQuestion','V') IS NOT NULL DROP VIEW dbo.vw_ITUnansweredQuestion;
GO
CREATE VIEW dbo.vw_ITUnansweredQuestion AS
SELECT t.ticket_id,
       CASE WHEN EXISTS (
                SELECT 1 FROM dbo.ITTicketMessage q
                 WHERE q.ticket_id = t.ticket_id AND q.direction = 'ToReporter' AND q.is_question = 1
                   AND NOT EXISTS (SELECT 1 FROM dbo.ITTicketMessage r
                                    WHERE r.ticket_id = q.ticket_id AND r.direction = 'FromReporter'
                                      AND r.created_at > q.created_at))
            THEN 1 ELSE 0 END AS unanswered_question
  FROM dbo.ITTicket t;
GO

-- -----------------------------------------------------------------------------
-- Stream 01: every event the agent must observe, one row each
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITTicketEvents','V') IS NOT NULL DROP VIEW dbo.vw_ITTicketEvents;
GO
CREATE VIEW dbo.vw_ITTicketEvents AS
SELECT e.event_id, CAST(e.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), e.event_timestamp, 120) AS event_utc,
       e.event_type, e.ticket_id, e.username, e.detail
  FROM (
    SELECT 'T-' + t.ticket_id AS event_id, t.created_at AS event_timestamp, 'NEW_TICKET' AS event_type,
           t.ticket_id, t.username, t.message AS detail
      FROM dbo.ITTicket t
    UNION ALL
    SELECT 'M-' + m.message_id, m.created_at, 'REPORTER_REPLY', m.ticket_id, t.username, m.message
      FROM dbo.ITTicketMessage m JOIN dbo.ITTicket t ON t.ticket_id = m.ticket_id
     WHERE m.direction = 'FromReporter'
    UNION ALL
    SELECT 'W-' + w.work_order_id + '-' + w.wo_status, COALESCE(w.updated_at, w.created_at), 'WORK_ORDER_STATUS',
           w.ticket_id, t.username,
           'Work order ' + w.work_order_id + ' on ' + w.equipment_id + ' is ' + w.wo_status
           + COALESCE('. Notes: ' + w.completed_notes, '')
      FROM dbo.ITWorkOrder w JOIN dbo.ITTicket t ON t.ticket_id = w.ticket_id
    UNION ALL
    SELECT 'C-' + c.card_id, c.decided_at, 'TECHNICIAN_DECISION', COALESCE(c.ticket_id, ''), COALESCE(t.username, ''),
           c.card_type + ' card ' + c.decision + ' by ' + COALESCE(c.decided_by, '?') + COALESCE(': ' + c.decision_note, '')
      FROM dbo.ITTechnicianCard c LEFT JOIN dbo.ITTicket t ON t.ticket_id = c.ticket_id
     WHERE c.decided_at IS NOT NULL
    UNION ALL
    SELECT 'NA-' + c.card_id, c.decided_at, 'APPROVAL_NOT_APPLIED', c.ticket_id, t.username,
           'Technician approved work order card ' + c.card_id + ' but it was not applied: '
           + CASE WHEN t.ticket_status = 'Closed' THEN 'ticket is closed'
                  WHEN e.equipment_id IS NULL THEN 'equipment is not assigned to the reporter'
                  ELSE 'priority is not Low, Medium or High' END
           + '. Tell the reporter and decide the next step.'
      FROM dbo.ITTechnicianCard c
      JOIN dbo.ITTicket t ON t.ticket_id = c.ticket_id
      LEFT JOIN dbo.ITEquipment e ON e.equipment_id = c.equipment_id AND e.username = t.username
     WHERE c.card_type = 'WO_APPROVAL' AND c.decision = 'APPROVED' AND c.decided_at IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.ITWorkOrder w WHERE w.source_card_id = c.card_id)
       AND (t.ticket_status = 'Closed' OR e.equipment_id IS NULL
            OR c.priority IS NULL OR c.priority NOT IN ('Low','Medium','High'))
    UNION ALL
    SELECT 'F24-' + t.ticket_id + '-' + CONVERT(VARCHAR(19), t.waiting_since, 126), DATEADD(HOUR, 24, t.waiting_since),
           'FOLLOW_UP_DUE', t.ticket_id, t.username,
           'Waiting for the reporter for 24 hours. Send a follow-up (rule: follow up after 24 h).'
      FROM dbo.ITTicket t
     WHERE t.ticket_status = 'Waiting for reporter' AND DATEADD(HOUR, 24, t.waiting_since) <= SYSUTCDATETIME()
    UNION ALL
    SELECT 'F72-' + t.ticket_id + '-' + CONVERT(VARCHAR(19), t.waiting_since, 126), DATEADD(HOUR, 72, t.waiting_since),
           'FOLLOW_UP_DUE', t.ticket_id, t.username,
           'Waiting for the reporter for 72 hours. Escalate to a technician (rule: escalate after 72 h).'
      FROM dbo.ITTicket t
     WHERE t.ticket_status = 'Waiting for reporter' AND DATEADD(HOUR, 72, t.waiting_since) <= SYSUTCDATETIME()
  ) e;
GO

-- -----------------------------------------------------------------------------
-- Stream 02: one ticket with its messages and work orders
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITTicketLookup','V') IS NOT NULL DROP VIEW dbo.vw_ITTicketLookup;
GO
CREATE VIEW dbo.vw_ITTicketLookup AS
SELECT t.ticket_id,
       t.username                                   AS reporter,
       t.message,
       t.ticket_status                              AS status,
       COALESCE(t.sop_id, '')                       AS sop_id,
       CONVERT(VARCHAR(19), t.created_at, 120)      AS created_utc,
       COALESCE((SELECT m.direction, m.message, m.is_question,
                        CONVERT(VARCHAR(19), m.created_at, 120) AS created_utc
                   FROM dbo.ITTicketMessage m WHERE m.ticket_id = t.ticket_id
                  ORDER BY m.created_at FOR JSON PATH), '[]') AS messages_json,
       COALESCE((SELECT w.work_order_id, w.equipment_id, w.priority, w.sop_id, w.wo_status, w.completed_notes
                   FROM dbo.ITWorkOrder w WHERE w.ticket_id = t.ticket_id
                  ORDER BY w.created_at FOR JSON PATH), '[]') AS work_orders_json,
       (SELECT COUNT(*) FROM dbo.ITWorkOrder w
         WHERE w.ticket_id = t.ticket_id AND w.wo_status NOT IN ('Completed','Cancelled')) AS open_work_orders,
       u.unanswered_question
  FROM dbo.ITTicket t
  JOIN dbo.vw_ITUnansweredQuestion u ON u.ticket_id = t.ticket_id;
GO

-- -----------------------------------------------------------------------------
-- Stream 03: equipment per user, one NONE row for a user with none
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITEquipment','V') IS NOT NULL DROP VIEW dbo.vw_ITEquipment;
GO
CREATE VIEW dbo.vw_ITEquipment AS
SELECT u.username,
       COALESCE(e.equipment_id, 'NONE')                          AS equipment_id,
       COALESCE(e.type, 'No equipment assigned to this user')    AS type,
       COALESCE(e.model, '')                                      AS model,
       COALESCE(CONVERT(VARCHAR(19), e.assigned_at, 120), '')     AS assigned_utc
  FROM dbo.ITUser u
  LEFT JOIN dbo.ITEquipment e ON e.username = u.username;
GO

-- -----------------------------------------------------------------------------
-- Stream 04: up to 10 earlier tickets (90 days) per user and per equipment,
-- keyed by lookup_key; one NONE row when there is no history
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITTicketHistory','V') IS NOT NULL DROP VIEW dbo.vw_ITTicketHistory;
GO
CREATE VIEW dbo.vw_ITTicketHistory AS
WITH by_user AS (
    SELECT t.username AS lookup_key, t.ticket_id, t.created_at, t.ticket_status, t.sop_id,
           (SELECT TOP 1 w.equipment_id FROM dbo.ITWorkOrder w WHERE w.ticket_id = t.ticket_id) AS equipment_id,
           t.resolution_summary
      FROM dbo.ITTicket t
     WHERE t.created_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
), by_equipment AS (
    SELECT DISTINCT w.equipment_id AS lookup_key, t.ticket_id, t.created_at, t.ticket_status, t.sop_id,
           w.equipment_id, t.resolution_summary
      FROM dbo.ITWorkOrder w JOIN dbo.ITTicket t ON t.ticket_id = w.ticket_id
     WHERE t.created_at >= DATEADD(DAY, -90, SYSUTCDATETIME())
), ranked AS (
    SELECT *, ROW_NUMBER() OVER (PARTITION BY lookup_key ORDER BY created_at DESC) AS rn
      FROM (SELECT * FROM by_user UNION ALL SELECT * FROM by_equipment) x
), keys AS (
    SELECT username AS lookup_key FROM dbo.ITUser
    UNION SELECT equipment_id FROM dbo.ITEquipment
)
SELECT r.lookup_key, r.ticket_id, CONVERT(VARCHAR(19), r.created_at, 120) AS created_utc,
       r.ticket_status AS status, COALESCE(r.sop_id, '') AS sop_id,
       COALESCE(r.equipment_id, '') AS equipment_id, COALESCE(r.resolution_summary, '') AS resolution
  FROM ranked r WHERE r.rn <= 10
UNION ALL
SELECT k.lookup_key, 'NONE', '', 'No tickets in the last 90 days', '', '', ''
  FROM keys k WHERE NOT EXISTS (SELECT 1 FROM ranked r WHERE r.lookup_key = k.lookup_key);
GO

-- -----------------------------------------------------------------------------
-- Stream 05: the router's gate, open tickets only
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITTicketGate','V') IS NOT NULL DROP VIEW dbo.vw_ITTicketGate;
GO
CREATE VIEW dbo.vw_ITTicketGate AS
SELECT t.ticket_id,
       t.username       AS reporter,
       t.ticket_status,
       (SELECT COUNT(*) FROM dbo.ITWorkOrder w
         WHERE w.ticket_id = t.ticket_id AND w.wo_status NOT IN ('Completed','Cancelled')) AS open_work_orders,
       u.unanswered_question,
       COALESCE((SELECT STRING_AGG(e.equipment_id, ',') FROM dbo.ITEquipment e WHERE e.username = t.username), '')
                        AS reporter_equipment_ids
  FROM dbo.ITTicket t
  JOIN dbo.vw_ITUnansweredQuestion u ON u.ticket_id = t.ticket_id
 WHERE t.ticket_status <> 'Closed';
GO

-- -----------------------------------------------------------------------------
-- Stream 11: work order cards a technician approved
-- An approval is applied only if, when Stream 11 reads it, the ticket is still open,
-- the equipment still belongs to the reporter, the priority is valid, and no work
-- order exists for the card. Approved cards that fail these checks are reported to
-- the agent as APPROVAL_NOT_APPLIED events (vw_ITApprovalNotApplied, read by Stream 01).
-- -----------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_ITApprovalCheck','V') IS NOT NULL DROP VIEW dbo.vw_ITApprovalCheck;
GO
CREATE VIEW dbo.vw_ITApprovalCheck AS
SELECT c.decided_at, c.card_id, c.ticket_id, c.equipment_id, c.priority, c.sop_id,
       c.headline, c.body, c.decided_by,
       CASE
         WHEN EXISTS (SELECT 1 FROM dbo.ITWorkOrder w WHERE w.source_card_id = c.card_id) THEN 'ALREADY_APPLIED'
         WHEN t.ticket_id IS NULL THEN 'ticket not found'
         WHEN t.ticket_status = 'Closed' THEN 'ticket is closed'
         WHEN e.equipment_id IS NULL THEN 'equipment is not assigned to the reporter'
         WHEN c.priority IS NULL OR c.priority NOT IN ('Low','Medium','High') THEN 'priority is not Low, Medium or High'
         ELSE 'OK'
       END AS check_result
  FROM dbo.ITTechnicianCard c
  LEFT JOIN dbo.ITTicket t ON t.ticket_id = c.ticket_id
  LEFT JOIN dbo.ITEquipment e ON e.equipment_id = c.equipment_id AND e.username = t.username
 WHERE c.card_type = 'WO_APPROVAL' AND c.decision = 'APPROVED' AND c.decided_at IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_ITApprovedWorkOrderCards','V') IS NOT NULL DROP VIEW dbo.vw_ITApprovedWorkOrderCards;
GO
CREATE VIEW dbo.vw_ITApprovedWorkOrderCards AS
SELECT CAST(decided_at AS DATETIME) AS decided_at, card_id, ticket_id, equipment_id, priority, sop_id, headline, body, decided_by
  FROM dbo.vw_ITApprovalCheck
 WHERE check_result = 'OK';
GO

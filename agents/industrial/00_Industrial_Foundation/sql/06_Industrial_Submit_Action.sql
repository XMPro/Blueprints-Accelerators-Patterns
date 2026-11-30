-- =============================================================================
-- Submit Action: the industrial actions as agent tools (stream 65_Tool_SubmitAction).
-- Run after 01_Industrial_Foundation_DDL.sql. Re-runnable.
--
-- The library's agents are Assistants, and Assistants call tools, not plan actions. Each action
-- is therefore also a tool: the agent sends the action's parameters to
--   XMPRO/DATA/datastream/ind_submit_action/in/<action-name>
-- and stream 65 inserts one row into dbo.IndToolSubmit. The trigger below turns it into exactly the
-- row stream 51 writes for a plan action (dbo.IndActionInbox), so the same pipeline runs: team scope,
-- permissions, parameter and limit checks, dedupe, approvals, audit, effects. The pipeline decides
-- inside that insert, so the stream reads the decision straight back (dbo.vw_Ind_ToolSubmitReply)
-- and replies on the call's own reply_to (one tool call can send several requests on the same reply_to,
-- so the stream matches reply_to and the request itself, newest first):
--   RELEASED          handed to the site integration
--   PENDING_APPROVAL  waiting for approver_role (the approval card is in dbo.IndApproval)
--   REFUSED           nothing written; result says why
-- The inbox row's reply_to is left empty, so stream 52 does not send a second answer; the agent
-- follows the request with Action Status Lookup (entry_id), where its package has that tool.
-- Chat only: an Assistant submits an action only when a person asks for it in a
-- conversation. MAGS adds conversation_id to tool calls made in a conversation; a request without one
-- (the agent's own background cycle) is refused here and never reaches the pipeline.
-- =============================================================================
SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF OBJECT_ID('dbo.IndToolSubmit','U') IS NULL
CREATE TABLE dbo.IndToolSubmit (                -- written by stream 65, one row per tool call
    submit_id    BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    received_at  DATETIME2      NOT NULL CONSTRAINT DF_IndToolSubmit_received DEFAULT SYSUTCDATETIME(),
    agent_id     NVARCHAR(100)  NULL,
    reply_to     NVARCHAR(300)  NULL,           -- the tool call's own reply topic (unique per call)
    action_name  NVARCHAR(60)   NULL,           -- from the request topic
    request_json NVARCHAR(MAX)  NULL,           -- the action's parameters as the agent sent them
    team_id      NVARCHAR(100)  NULL,
    entry_id     NVARCHAR(100)  NULL,
    inbox_id     BIGINT         NULL);
GO
IF COL_LENGTH('dbo.IndToolSubmit', 'conversation_id') IS NULL
    ALTER TABLE dbo.IndToolSubmit ADD conversation_id NVARCHAR(100) NULL;   -- set by MAGS for calls made in a conversation
IF COL_LENGTH('dbo.IndToolSubmit', 'note') IS NULL
    ALTER TABLE dbo.IndToolSubmit ADD note NVARCHAR(400) NULL;              -- why a request was refused before the pipeline
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_IndToolSubmit_reply_to')
    CREATE INDEX IX_IndToolSubmit_reply_to ON dbo.IndToolSubmit (reply_to);
GO
CREATE OR ALTER TRIGGER dbo.trg_IndToolSubmit ON dbo.IndToolSubmit AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT, @agent NVARCHAR(100), @action NVARCHAR(60), @json NVARCHAR(MAX), @team NVARCHAR(100),
            @entry NVARCHAR(100), @inbox BIGINT, @conv NVARCHAR(100);
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT submit_id, agent_id, action_name, request_json, conversation_id FROM inserted ORDER BY submit_id;
    OPEN c;
    FETCH NEXT FROM c INTO @id, @agent, @action, @json, @conv;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        IF NULLIF(LTRIM(RTRIM(@conv)), '') IS NULL
        BEGIN
            UPDATE dbo.IndToolSubmit SET note = 'REFUSED: actions are submitted only when a person asks in a conversation; nothing written'
             WHERE submit_id = @id;
            FETCH NEXT FROM c INTO @id, @agent, @action, @json, @conv;
            CONTINUE;
        END;
        -- The agent's team: an agent is a member of one active industrial team.
        SET @team = NULL;
        SELECT TOP 1 @team = ta.team_id FROM dbo.IndTeamAgent ta
          JOIN dbo.IndTeamScope s ON s.team_id = ta.team_id AND s.active = 1
         WHERE ta.agent_id = @agent ORDER BY ta.team_id;
        SET @entry = 'TOOL-' + CONVERT(NVARCHAR(36), NEWID());
        INSERT INTO dbo.IndActionInbox (topic, action_id, agent_id, action_name, reply_to, headline, body, parameters_json, received_at, state)
        VALUES ('XMAGS/' + COALESCE(@team, 'NO-TEAM') + '/CMD/plan/action/' + COALESCE(@agent, ''), @entry, @agent, @action, NULL,
                CASE WHEN ISJSON(@json) = 1 THEN LEFT(JSON_VALUE(@json, '$.headline'), 300) END,
                CASE WHEN ISJSON(@json) = 1 THEN JSON_VALUE(@json, '$.body') END,
                @json, SYSUTCDATETIME(), 'NEW');
        SET @inbox = SCOPE_IDENTITY();
        UPDATE dbo.IndToolSubmit SET team_id = @team, entry_id = @entry, inbox_id = @inbox WHERE submit_id = @id;
        FETCH NEXT FROM c INTO @id, @agent, @action, @json, @conv;
    END;
    CLOSE c; DEALLOCATE c;
END;
GO
CREATE OR ALTER VIEW dbo.vw_Ind_ToolSubmitReply AS
SELECT t.submit_id, t.reply_to, t.request_json, t.entry_id, t.action_name, t.agent_id,
       COALESCE(r.status, 'REFUSED') AS status,
       COALESCE(t.note, r.result, 'REFUSED: ' + COALESCE(i.note, 'not accepted by the action pipeline') + '; nothing written') AS result,
       r.approver_role
  FROM dbo.IndToolSubmit t
  LEFT JOIN dbo.IndActionInbox i ON i.inbox_id = t.inbox_id
  LEFT JOIN dbo.IndActionRequest r ON r.entry_id = t.entry_id;
GO
PRINT 'Industrial Submit Action ready';
GO

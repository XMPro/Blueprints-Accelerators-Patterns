-- Pipeline scope for this package (from team.json). reply_topic_prefix stays NULL until the
-- site confirms the MAGS reply topics. Add the customer's approvers to dbo.IndApprover.
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = 'XMPRO-IND-HAULFL-TEAM-001') INSERT INTO dbo.IndTeamScope (team_id) VALUES ('XMPRO-IND-HAULFL-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = 'XMPRO-IND-HAULFL-TEAM-001' AND agent_id = 'IND-HAULFL-AGENT-001') INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-HAULFL-TEAM-001', 'IND-HAULFL-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-HAULFL-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-HAULFL-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-HAULFL-TEAM-001' AND action_name = 'propose-dispatch-change') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-HAULFL-TEAM-001', 'propose-dispatch-change');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-HAULFL-TEAM-001' AND action_name = 'record-recommendation') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-HAULFL-TEAM-001', 'record-recommendation');
GO

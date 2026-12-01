-- Pipeline scope for this package (from team.json). reply_topic_prefix stays NULL until the
-- site confirms the MAGS reply topics. Add the customer's approvers to dbo.IndApprover.
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = 'XMPRO-IND-RECEIV-TEAM-001') INSERT INTO dbo.IndTeamScope (team_id) VALUES ('XMPRO-IND-RECEIV-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = 'XMPRO-IND-RECEIV-TEAM-001' AND agent_id = 'IND-RECEIV-AGENT-001') INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-RECEIV-TEAM-001', 'IND-RECEIV-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-RECEIV-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-RECEIV-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-RECEIV-TEAM-001' AND action_name = 'propose-delivery-slot') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-RECEIV-TEAM-001', 'propose-delivery-slot');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-RECEIV-TEAM-001' AND action_name = 'record-receipt-exception') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-RECEIV-TEAM-001', 'record-receipt-exception');
GO

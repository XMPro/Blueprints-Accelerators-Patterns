-- Pipeline scope for this package (from team.json). reply_topic_prefix stays NULL until the
-- site confirms the MAGS reply topics. Add the customer's approvers to dbo.IndApprover.
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = 'XMPRO-IND-SAFAUT-TEAM-001') INSERT INTO dbo.IndTeamScope (team_id) VALUES ('XMPRO-IND-SAFAUT-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = 'XMPRO-IND-SAFAUT-TEAM-001' AND agent_id = 'IND-SAFAUT-AGENT-001') INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-SAFAUT-TEAM-001', 'IND-SAFAUT-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-SAFAUT-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-SAFAUT-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-SAFAUT-TEAM-001' AND action_name = 'place-safety-hold') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-SAFAUT-TEAM-001', 'place-safety-hold');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-SAFAUT-TEAM-001' AND action_name = 'publish-report') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-SAFAUT-TEAM-001', 'publish-report');
GO

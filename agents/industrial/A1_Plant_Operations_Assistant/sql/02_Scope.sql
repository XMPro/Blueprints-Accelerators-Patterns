-- Pipeline scope for this package (from team.json). reply_topic_prefix stays NULL until the
-- site confirms the MAGS reply topics. Add the customer's approvers to dbo.IndApprover.
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = 'XMPRO-IND-PLTOPS-TEAM-001') INSERT INTO dbo.IndTeamScope (team_id) VALUES ('XMPRO-IND-PLTOPS-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = 'XMPRO-IND-PLTOPS-TEAM-001' AND agent_id = 'IND-PLTOPS-AGENT-001') INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-PLTOPS-TEAM-001', 'IND-PLTOPS-AGENT-001');
GO

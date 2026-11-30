-- Pipeline scope for this package (from team.json). reply_topic_prefix stays NULL until the
-- site confirms the MAGS reply topics. Add the customer's approvers to dbo.IndApprover.
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = 'XMPRO-IND-PLTTWR-TEAM-001') INSERT INTO dbo.IndTeamScope (team_id) VALUES ('XMPRO-IND-PLTTWR-TEAM-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = 'XMPRO-IND-PLTTWR-TEAM-001' AND agent_id = 'IND-PLTTWR-PLCOOR-AGENT-001') INSERT INTO dbo.IndTeamAgent (team_id, agent_id) VALUES ('XMPRO-IND-PLTTWR-TEAM-001', 'IND-PLTTWR-PLCOOR-AGENT-001');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-PLTTWR-TEAM-001' AND action_name = 'escalate-to-person') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-PLTTWR-TEAM-001', 'escalate-to-person');
IF NOT EXISTS (SELECT 1 FROM dbo.IndActionPermission WHERE team_id = 'XMPRO-IND-PLTTWR-TEAM-001' AND action_name = 'record-team-response') INSERT INTO dbo.IndActionPermission (team_id, action_name) VALUES ('XMPRO-IND-PLTTWR-TEAM-001', 'record-team-response');
GO
-- Member teams of the Plant Control Tower (no-op for a team not yet deployed).
UPDATE dbo.IndTeamScope SET parent_team_id = 'XMPRO-IND-PLTTWR-TEAM-001' WHERE team_id = 'XMPRO-IND-MAINTW-TEAM-001';
UPDATE dbo.IndTeamScope SET parent_team_id = 'XMPRO-IND-PLTTWR-TEAM-001' WHERE team_id = 'XMPRO-IND-PTOWER-TEAM-001';
UPDATE dbo.IndTeamScope SET parent_team_id = 'XMPRO-IND-PLTTWR-TEAM-001' WHERE team_id = 'XMPRO-IND-AUTOCR-TEAM-001';
UPDATE dbo.IndTeamScope SET parent_team_id = 'XMPRO-IND-PLTTWR-TEAM-001' WHERE team_id = 'XMPRO-IND-QLTEAM-TEAM-001';
UPDATE dbo.IndTeamScope SET parent_team_id = 'XMPRO-IND-PLTTWR-TEAM-001' WHERE team_id = 'XMPRO-IND-ENTEAM-TEAM-001';
GO

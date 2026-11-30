-- SI Agent Simulator: its SQL login and run log in Masterdata. Run once, as an administrator, with sqlcmd:
--   sqlcmd -S <server> -d Masterdata -i xmsim-setup.sql -v SIMPW="<a password you choose>"
-- Put the same password in the file run.json names as password_file (not in run.json itself).
USE Masterdata;
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'xmsim_sim')
    EXEC('CREATE LOGIN xmsim_sim WITH PASSWORD = ''$(SIMPW)'', CHECK_POLICY = OFF, DEFAULT_DATABASE = Masterdata');
ELSE
    EXEC('ALTER LOGIN xmsim_sim WITH PASSWORD = ''$(SIMPW)''');
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'xmsim_sim')
    CREATE USER xmsim_sim FOR LOGIN xmsim_sim;
-- The simulator is the test controller: it deploys package scope and fixtures and plays every external system.
ALTER ROLE db_datareader ADD MEMBER xmsim_sim;
ALTER ROLE db_datawriter ADD MEMBER xmsim_sim;
IF SCHEMA_ID('xmsim') IS NULL EXEC('CREATE SCHEMA xmsim');
IF OBJECT_ID('xmsim.Run') IS NULL
    CREATE TABLE xmsim.Run (
        run_id      NVARCHAR(80)  NOT NULL PRIMARY KEY,
        scenario_id NVARCHAR(40)  NOT NULL,
        started_at  DATETIME2     NOT NULL,
        ended_at    DATETIME2     NULL,
        frames      INT           NULL,
        errors      INT           NULL,
        setup       NVARCHAR(MAX) NULL);
IF OBJECT_ID('xmsim.Frame') IS NULL
    CREATE TABLE xmsim.Frame (
        run_id   NVARCHAR(80)   NOT NULL,
        frame    INT            NOT NULL,
        sim_time DATETIME2      NOT NULL,
        digest   NVARCHAR(80)   NOT NULL,
        writes   INT            NOT NULL,
        errors   INT            NOT NULL,
        detail   NVARCHAR(1000) NULL,
        CONSTRAINT PK_xmsim_Frame PRIMARY KEY (run_id, frame));
GRANT SELECT, INSERT, UPDATE ON SCHEMA::xmsim TO xmsim_sim;
SELECT name FROM sys.database_principals WHERE name = 'xmsim_sim';
SELECT s.name + '.' + t.name AS tbl FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id WHERE s.name = 'xmsim';

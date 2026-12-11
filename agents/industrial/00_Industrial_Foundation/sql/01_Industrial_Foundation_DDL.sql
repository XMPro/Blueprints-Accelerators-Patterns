SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- XMPro industrial agent library: shared foundation DDL
-- Version 1.7.0. SQL Server 2017 or later, database compatibility level 130 or higher
-- (STRING_AGG, OPENJSON, filtered indexes). Safe to re-run: tables are created only if
-- missing; views, procedures, triggers and the authority seed rows are replaced.
-- =============================================================================
SET NOCOUNT ON;
GO
-- ---------------------------------------------------------------------------
-- Part 1  Context tables (fed by the customer's collector Data Streams)
-- One table per kind of plant data. Times are UTC. Safe to re-run: tables are created
-- only if missing.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.IndSite','U') IS NULL
CREATE TABLE dbo.IndSite (
    site_id NVARCHAR(100) NOT NULL,
    name NVARCHAR(400) NULL,
    timezone NVARCHAR(100) NULL,
    country NVARCHAR(100) NULL,
    CONSTRAINT PK_IndSite PRIMARY KEY (site_id));
IF OBJECT_ID('dbo.IndAsset','U') IS NULL
CREATE TABLE dbo.IndAsset (
    asset_id NVARCHAR(100) NOT NULL,
    site_id NVARCHAR(100) NULL,
    area NVARCHAR(100) NULL,
    parent_id NVARCHAR(100) NULL,
    asset_class NVARCHAR(100) NULL,
    name NVARCHAR(400) NULL,
    criticality NVARCHAR(30) NULL,
    current_mode NVARCHAR(30) NULL,
    safety_hold BIT NULL,
    line_id NVARCHAR(100) NULL,
    industry NVARCHAR(30) NULL,
    updated_at DATETIME2 NULL,
    CONSTRAINT PK_IndAsset PRIMARY KEY (asset_id));
IF OBJECT_ID('dbo.IndTag','U') IS NULL
CREATE TABLE dbo.IndTag (
    tag_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    unit NVARCHAR(30) NULL,
    tag_type NVARCHAR(30) NULL,
    is_setpoint BIT NULL,
    writable BIT NULL,
    historian_ref NVARCHAR(100) NULL,
    CONSTRAINT PK_IndTag PRIMARY KEY (tag_id));
IF OBJECT_ID('dbo.IndTagValue','U') IS NULL
CREATE TABLE dbo.IndTagValue (
    tag_id NVARCHAR(100) NOT NULL,
    value DECIMAL(18,4) NULL,
    quality NVARCHAR(30) NULL,
    value_at DATETIME2 NULL,
    zone NVARCHAR(30) NULL,
    CONSTRAINT PK_IndTagValue PRIMARY KEY (tag_id));
IF OBJECT_ID('dbo.IndTagHourly','U') IS NULL
CREATE TABLE dbo.IndTagHourly (
    tag_id NVARCHAR(100) NOT NULL,
    hour_start DATETIME2 NOT NULL,
    min_value DECIMAL(18,4) NULL,
    max_value DECIMAL(18,4) NULL,
    avg_value DECIMAL(18,4) NULL,
    samples INT NULL,
    CONSTRAINT PK_IndTagHourly PRIMARY KEY (tag_id, hour_start));
IF OBJECT_ID('dbo.IndOperatingLimit','U') IS NULL
CREATE TABLE dbo.IndOperatingLimit (
    limit_id NVARCHAR(100) NOT NULL,
    tag_id NVARCHAR(100) NULL,
    limit_type NVARCHAR(30) NULL,
    low_value DECIMAL(18,4) NULL,
    high_value DECIMAL(18,4) NULL,
    max_step DECIMAL(18,4) NULL,
    source NVARCHAR(400) NULL,
    approved_by NVARCHAR(100) NULL,
    approved_at DATETIME2 NULL,
    active BIT NULL,
    CONSTRAINT PK_IndOperatingLimit PRIMARY KEY (limit_id));
IF OBJECT_ID('dbo.IndAlarm','U') IS NULL
CREATE TABLE dbo.IndAlarm (
    alarm_id NVARCHAR(100) NOT NULL,
    tag_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    area NVARCHAR(100) NULL,
    priority NVARCHAR(30) NULL,
    alarm_type NVARCHAR(30) NULL,
    message NVARCHAR(400) NULL,
    raised_at DATETIME2 NULL,
    cleared_at DATETIME2 NULL,
    acknowledged_by NVARCHAR(100) NULL,
    is_first_out BIT NULL,
    chatter_count_24h INT NULL,
    standing_hours DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndAlarm PRIMARY KEY (alarm_id));
IF OBJECT_ID('dbo.IndEvent','U') IS NULL
CREATE TABLE dbo.IndEvent (
    event_id NVARCHAR(100) NOT NULL,
    event_timestamp DATETIME2 NULL,
    event_type NVARCHAR(30) NULL,
    asset_id NVARCHAR(100) NULL,
    subject_id NVARCHAR(100) NULL,
    target_agent NVARCHAR(100) NULL,
    severity NVARCHAR(30) NULL,
    detail NVARCHAR(MAX) NULL,
    source NVARCHAR(100) NULL,
    data_quality NVARCHAR(30) NULL,
    CONSTRAINT PK_IndEvent PRIMARY KEY (event_id));
IF OBJECT_ID('dbo.IndWorkOrder','U') IS NULL
CREATE TABLE dbo.IndWorkOrder (
    work_order_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    wo_type NVARCHAR(30) NULL,
    priority NVARCHAR(30) NULL,
    status NVARCHAR(30) NULL,
    title NVARCHAR(400) NULL,
    description NVARCHAR(MAX) NULL,
    planned_start DATETIME2 NULL,
    planned_finish DATETIME2 NULL,
    actual_finish DATETIME2 NULL,
    failure_code NVARCHAR(100) NULL,
    cause_code NVARCHAR(100) NULL,
    labour_hours DECIMAL(18,4) NULL,
    crew_id NVARCHAR(100) NULL,
    created_by NVARCHAR(100) NULL,
    created_at DATETIME2 NULL,
    source_ref NVARCHAR(100) NULL,
    CONSTRAINT PK_IndWorkOrder PRIMARY KEY (work_order_id));
IF OBJECT_ID('dbo.IndNotification','U') IS NULL
CREATE TABLE dbo.IndNotification (
    notification_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    reported_by NVARCHAR(100) NULL,
    priority NVARCHAR(30) NULL,
    status NVARCHAR(30) NULL,
    description NVARCHAR(MAX) NULL,
    reported_at DATETIME2 NULL,
    duplicate_of NVARCHAR(100) NULL,
    CONSTRAINT PK_IndNotification PRIMARY KEY (notification_id));
IF OBJECT_ID('dbo.IndFailure','U') IS NULL
CREATE TABLE dbo.IndFailure (
    failure_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    failure_mode NVARCHAR(100) NULL,
    cause NVARCHAR(400) NULL,
    downtime_hours DECIMAL(18,4) NULL,
    repair_cost DECIMAL(18,4) NULL,
    fixed_by_wo NVARCHAR(100) NULL,
    failed_at DATETIME2 NULL,
    fix_summary NVARCHAR(400) NULL,
    CONSTRAINT PK_IndFailure PRIMARY KEY (failure_id));
IF OBJECT_ID('dbo.IndFailureMode','U') IS NULL
CREATE TABLE dbo.IndFailureMode (
    failure_mode_id NVARCHAR(100) NOT NULL,
    asset_class NVARCHAR(100) NULL,
    failure_mode NVARCHAR(400) NULL,
    effect NVARCHAR(400) NULL,
    cause NVARCHAR(400) NULL,
    detection NVARCHAR(400) NULL,
    severity INT NULL,
    occurrence INT NULL,
    detectability INT NULL,
    recommended_task NVARCHAR(400) NULL,
    CONSTRAINT PK_IndFailureMode PRIMARY KEY (failure_mode_id));
IF OBJECT_ID('dbo.IndPrediction','U') IS NULL
CREATE TABLE dbo.IndPrediction (
    prediction_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    model_id NVARCHAR(100) NULL,
    prediction_type NVARCHAR(30) NULL,
    score DECIMAL(18,4) NULL,
    rul_days DECIMAL(18,4) NULL,
    confidence DECIMAL(18,4) NULL,
    predicted_at DATETIME2 NULL,
    explanation NVARCHAR(400) NULL,
    CONSTRAINT PK_IndPrediction PRIMARY KEY (prediction_id));
IF OBJECT_ID('dbo.IndCondition','U') IS NULL
CREATE TABLE dbo.IndCondition (
    reading_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    measurement NVARCHAR(30) NULL,
    value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    alert_level DECIMAL(18,4) NULL,
    danger_level DECIMAL(18,4) NULL,
    measured_at DATETIME2 NULL,
    method NVARCHAR(30) NULL,
    CONSTRAINT PK_IndCondition PRIMARY KEY (reading_id));
IF OBJECT_ID('dbo.IndSparePart','U') IS NULL
CREATE TABLE dbo.IndSparePart (
    part_id NVARCHAR(100) NOT NULL,
    description NVARCHAR(400) NULL,
    on_hand DECIMAL(18,4) NULL,
    reserved DECIMAL(18,4) NULL,
    location NVARCHAR(100) NULL,
    lead_time_days INT NULL,
    is_critical BIT NULL,
    min_stock DECIMAL(18,4) NULL,
    unit_cost DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndSparePart PRIMARY KEY (part_id));
IF OBJECT_ID('dbo.IndAssetPart','U') IS NULL
CREATE TABLE dbo.IndAssetPart (
    asset_id NVARCHAR(100) NOT NULL,
    part_id NVARCHAR(100) NOT NULL,
    qty_per DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndAssetPart PRIMARY KEY (asset_id, part_id));
IF OBJECT_ID('dbo.IndCrew','U') IS NULL
CREATE TABLE dbo.IndCrew (
    crew_id NVARCHAR(100) NOT NULL,
    crew_name NVARCHAR(100) NULL,
    skill NVARCHAR(100) NULL,
    shift NVARCHAR(30) NULL,
    available_hours DECIMAL(18,4) NULL,
    available_date DATETIME2 NULL,
    CONSTRAINT PK_IndCrew PRIMARY KEY (crew_id));
IF OBJECT_ID('dbo.IndScheduleWindow','U') IS NULL
CREATE TABLE dbo.IndScheduleWindow (
    window_id NVARCHAR(100) NOT NULL,
    area NVARCHAR(100) NULL,
    line_id NVARCHAR(100) NULL,
    window_type NVARCHAR(30) NULL,
    starts_at DATETIME2 NULL,
    ends_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    agreed_by NVARCHAR(100) NULL,
    note NVARCHAR(400) NULL,
    CONSTRAINT PK_IndScheduleWindow PRIMARY KEY (window_id));
IF OBJECT_ID('dbo.IndRound','U') IS NULL
CREATE TABLE dbo.IndRound (
    reading_id NVARCHAR(100) NOT NULL,
    route_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    checkpoint_name NVARCHAR(400) NULL,
    value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    low_limit DECIMAL(18,4) NULL,
    high_limit DECIMAL(18,4) NULL,
    due_at DATETIME2 NULL,
    taken_at DATETIME2 NULL,
    taken_by NVARCHAR(100) NULL,
    CONSTRAINT PK_IndRound PRIMARY KEY (reading_id));
IF OBJECT_ID('dbo.IndInspectionFinding','U') IS NULL
CREATE TABLE dbo.IndInspectionFinding (
    finding_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    image_ref NVARCHAR(400) NULL,
    defect_class NVARCHAR(100) NULL,
    confidence DECIMAL(18,4) NULL,
    severity NVARCHAR(30) NULL,
    found_at DATETIME2 NULL,
    model_id NVARCHAR(100) NULL,
    reviewed_by NVARCHAR(100) NULL,
    CONSTRAINT PK_IndInspectionFinding PRIMARY KEY (finding_id));
IF OBJECT_ID('dbo.IndLine','U') IS NULL
CREATE TABLE dbo.IndLine (
    line_id NVARCHAR(100) NOT NULL,
    site_id NVARCHAR(100) NULL,
    name NVARCHAR(400) NULL,
    ideal_rate DECIMAL(18,4) NULL,
    rate_unit NVARCHAR(30) NULL,
    constraint_asset NVARCHAR(100) NULL,
    CONSTRAINT PK_IndLine PRIMARY KEY (line_id));
IF OBJECT_ID('dbo.IndProductionHour','U') IS NULL
CREATE TABLE dbo.IndProductionHour (
    line_id NVARCHAR(100) NOT NULL,
    hour_start DATETIME2 NOT NULL,
    order_id NVARCHAR(100) NULL,
    planned_qty DECIMAL(18,4) NULL,
    actual_qty DECIMAL(18,4) NULL,
    good_qty DECIMAL(18,4) NULL,
    run_minutes DECIMAL(18,4) NULL,
    planned_minutes DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndProductionHour PRIMARY KEY (line_id, hour_start));
IF OBJECT_ID('dbo.IndDowntime','U') IS NULL
CREATE TABLE dbo.IndDowntime (
    stop_id NVARCHAR(100) NOT NULL,
    line_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    started_at DATETIME2 NULL,
    ended_at DATETIME2 NULL,
    duration_min DECIMAL(18,4) NULL,
    machine_state NVARCHAR(30) NULL,
    reason_code NVARCHAR(100) NULL,
    operator_note NVARCHAR(400) NULL,
    coded_by NVARCHAR(100) NULL,
    CONSTRAINT PK_IndDowntime PRIMARY KEY (stop_id));
IF OBJECT_ID('dbo.IndReasonCode','U') IS NULL
CREATE TABLE dbo.IndReasonCode (
    reason_code NVARCHAR(100) NOT NULL,
    category NVARCHAR(30) NULL,
    description NVARCHAR(400) NULL,
    planned BIT NULL,
    CONSTRAINT PK_IndReasonCode PRIMARY KEY (reason_code));
IF OBJECT_ID('dbo.IndProductionOrder','U') IS NULL
CREATE TABLE dbo.IndProductionOrder (
    order_id NVARCHAR(100) NOT NULL,
    line_id NVARCHAR(100) NULL,
    material_id NVARCHAR(100) NULL,
    qty DECIMAL(18,4) NULL,
    done_qty DECIMAL(18,4) NULL,
    status NVARCHAR(30) NULL,
    due_at DATETIME2 NULL,
    priority NVARCHAR(30) NULL,
    routing_id NVARCHAR(100) NULL,
    released_at DATETIME2 NULL,
    CONSTRAINT PK_IndProductionOrder PRIMARY KEY (order_id));
IF OBJECT_ID('dbo.IndMaterialMaster','U') IS NULL
CREATE TABLE dbo.IndMaterialMaster (
    material_id NVARCHAR(100) NOT NULL,
    description NVARCHAR(400) NULL,
    routing_id NVARCHAR(100) NULL,
    recipe_id NVARCHAR(100) NULL,
    inspection_plan_id NVARCHAR(100) NULL,
    bom_complete BIT NULL,
    last_changed DATETIME2 NULL,
    issues NVARCHAR(400) NULL,
    CONSTRAINT PK_IndMaterialMaster PRIMARY KEY (material_id));
IF OBJECT_ID('dbo.IndChangeover','U') IS NULL
CREATE TABLE dbo.IndChangeover (
    changeover_id NVARCHAR(100) NOT NULL,
    line_id NVARCHAR(100) NULL,
    from_material NVARCHAR(100) NULL,
    to_material NVARCHAR(100) NULL,
    standard_min DECIMAL(18,4) NULL,
    actual_min DECIMAL(18,4) NULL,
    started_at DATETIME2 NULL,
    CONSTRAINT PK_IndChangeover PRIMARY KEY (changeover_id));
IF OBJECT_ID('dbo.IndCharacteristic','U') IS NULL
CREATE TABLE dbo.IndCharacteristic (
    characteristic_id NVARCHAR(100) NOT NULL,
    line_id NVARCHAR(100) NULL,
    material_id NVARCHAR(100) NULL,
    name NVARCHAR(400) NULL,
    unit NVARCHAR(30) NULL,
    lsl DECIMAL(18,4) NULL,
    usl DECIMAL(18,4) NULL,
    target DECIMAL(18,4) NULL,
    lcl DECIMAL(18,4) NULL,
    ucl DECIMAL(18,4) NULL,
    is_critical BIT NULL,
    CONSTRAINT PK_IndCharacteristic PRIMARY KEY (characteristic_id));
IF OBJECT_ID('dbo.IndSPCSample','U') IS NULL
CREATE TABLE dbo.IndSPCSample (
    sample_id NVARCHAR(100) NOT NULL,
    characteristic_id NVARCHAR(100) NULL,
    value DECIMAL(18,4) NULL,
    subgroup INT NULL,
    sampled_at DATETIME2 NULL,
    lot_id NVARCHAR(100) NULL,
    CONSTRAINT PK_IndSPCSample PRIMARY KEY (sample_id));
IF OBJECT_ID('dbo.IndQualityResult','U') IS NULL
CREATE TABLE dbo.IndQualityResult (
    result_id NVARCHAR(100) NOT NULL,
    lot_id NVARCHAR(100) NULL,
    order_id NVARCHAR(100) NULL,
    characteristic NVARCHAR(100) NULL,
    value DECIMAL(18,4) NULL,
    result NVARCHAR(30) NULL,
    defect_class NVARCHAR(100) NULL,
    inspected_at DATETIME2 NULL,
    inspector NVARCHAR(100) NULL,
    CONSTRAINT PK_IndQualityResult PRIMARY KEY (result_id));
IF OBJECT_ID('dbo.IndNonconformance','U') IS NULL
CREATE TABLE dbo.IndNonconformance (
    nc_id NVARCHAR(100) NOT NULL,
    lot_id NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    status NVARCHAR(30) NULL,
    capa_id NVARCHAR(100) NULL,
    root_cause NVARCHAR(400) NULL,
    effectiveness_due DATETIME2 NULL,
    opened_at DATETIME2 NULL,
    CONSTRAINT PK_IndNonconformance PRIMARY KEY (nc_id));
IF OBJECT_ID('dbo.IndBatch','U') IS NULL
CREATE TABLE dbo.IndBatch (
    batch_id NVARCHAR(100) NOT NULL,
    recipe_id NVARCHAR(100) NULL,
    phase NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    started_at DATETIME2 NULL,
    golden_batch_id NVARCHAR(100) NULL,
    deviation_score DECIMAL(18,4) NULL,
    record_status NVARCHAR(30) NULL,
    deviations NVARCHAR(MAX) NULL,
    CONSTRAINT PK_IndBatch PRIMARY KEY (batch_id));
IF OBJECT_ID('dbo.IndLabResult','U') IS NULL
CREATE TABLE dbo.IndLabResult (
    lab_id NVARCHAR(100) NOT NULL,
    sample_point NVARCHAR(100) NULL,
    tag_id NVARCHAR(100) NULL,
    analyte NVARCHAR(100) NULL,
    lab_value DECIMAL(18,4) NULL,
    online_value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    sampled_at DATETIME2 NULL,
    CONSTRAINT PK_IndLabResult PRIMARY KEY (lab_id));
IF OBJECT_ID('dbo.IndGenealogy','U') IS NULL
CREATE TABLE dbo.IndGenealogy (
    child_id NVARCHAR(100) NOT NULL,
    parent_id NVARCHAR(100) NOT NULL,
    relation NVARCHAR(30) NULL,
    record_complete BIT NULL,
    missing_records NVARCHAR(400) NULL,
    CONSTRAINT PK_IndGenealogy PRIMARY KEY (child_id, parent_id));
IF OBJECT_ID('dbo.IndWarranty','U') IS NULL
CREATE TABLE dbo.IndWarranty (
    claim_id NVARCHAR(100) NOT NULL,
    serial_id NVARCHAR(100) NULL,
    product NVARCHAR(100) NULL,
    failure NVARCHAR(400) NULL,
    claimed_at DATETIME2 NULL,
    build_lot NVARCHAR(100) NULL,
    CONSTRAINT PK_IndWarranty PRIMARY KEY (claim_id));
IF OBJECT_ID('dbo.IndEnergyMeter','U') IS NULL
CREATE TABLE dbo.IndEnergyMeter (
    meter_id NVARCHAR(100) NOT NULL,
    area NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    energy_type NVARCHAR(30) NULL,
    unit NVARCHAR(30) NULL,
    CONSTRAINT PK_IndEnergyMeter PRIMARY KEY (meter_id));
IF OBJECT_ID('dbo.IndEnergyHour','U') IS NULL
CREATE TABLE dbo.IndEnergyHour (
    meter_id NVARCHAR(100) NOT NULL,
    hour_start DATETIME2 NOT NULL,
    consumption DECIMAL(18,4) NULL,
    production_qty DECIMAL(18,4) NULL,
    baseline_per_unit DECIMAL(18,4) NULL,
    demand_kw DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndEnergyHour PRIMARY KEY (meter_id, hour_start));
IF OBJECT_ID('dbo.IndEmission','U') IS NULL
CREATE TABLE dbo.IndEmission (
    emission_id NVARCHAR(100) NOT NULL,
    source_id NVARCHAR(100) NULL,
    pollutant NVARCHAR(30) NULL,
    value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    permit_limit DECIMAL(18,4) NULL,
    period NVARCHAR(30) NULL,
    measured_at DATETIME2 NULL,
    flare_event BIT NULL,
    CONSTRAINT PK_IndEmission PRIMARY KEY (emission_id));
IF OBJECT_ID('dbo.IndPermit','U') IS NULL
CREATE TABLE dbo.IndPermit (
    permit_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    area NVARCHAR(100) NULL,
    permit_type NVARCHAR(30) NULL,
    status NVARCHAR(30) NULL,
    valid_from DATETIME2 NULL,
    valid_to DATETIME2 NULL,
    isolations NVARCHAR(400) NULL,
    issued_by NVARCHAR(100) NULL,
    CONSTRAINT PK_IndPermit PRIMARY KEY (permit_id));
IF OBJECT_ID('dbo.IndMOC','U') IS NULL
CREATE TABLE dbo.IndMOC (
    moc_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    title NVARCHAR(400) NULL,
    status NVARCHAR(30) NULL,
    affected_items NVARCHAR(400) NULL,
    opened_at DATETIME2 NULL,
    owner NVARCHAR(100) NULL,
    CONSTRAINT PK_IndMOC PRIMARY KEY (moc_id));
IF OBJECT_ID('dbo.IndSafetyObservation','U') IS NULL
CREATE TABLE dbo.IndSafetyObservation (
    observation_id NVARCHAR(100) NOT NULL,
    area NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    hazard NVARCHAR(400) NULL,
    reported_by NVARCHAR(100) NULL,
    reported_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndSafetyObservation PRIMARY KEY (observation_id));
IF OBJECT_ID('dbo.IndRequirement','U') IS NULL
CREATE TABLE dbo.IndRequirement (
    requirement_id NVARCHAR(100) NOT NULL,
    area NVARCHAR(100) NULL,
    source NVARCHAR(400) NULL,
    requirement NVARCHAR(400) NULL,
    evidence_table NVARCHAR(100) NULL,
    frequency NVARCHAR(30) NULL,
    last_evidence_at DATETIME2 NULL,
    CONSTRAINT PK_IndRequirement PRIMARY KEY (requirement_id));
IF OBJECT_ID('dbo.IndSafetyState','U') IS NULL
CREATE TABLE dbo.IndSafetyState (
    tag_id NVARCHAR(100) NOT NULL,
    zone NVARCHAR(30) NULL,
    trend NVARCHAR(30) NULL,
    minutes_to_limit DECIMAL(18,4) NULL,
    safety_function_active BIT NULL,
    updated_at DATETIME2 NULL,
    CONSTRAINT PK_IndSafetyState PRIMARY KEY (tag_id));
IF OBJECT_ID('dbo.IndLoop','U') IS NULL
CREATE TABLE dbo.IndLoop (
    loop_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    mode NVARCHAR(30) NULL,
    pv_tag NVARCHAR(100) NULL,
    sp_tag NVARCHAR(100) NULL,
    op_tag NVARCHAR(100) NULL,
    oscillation_index DECIMAL(18,4) NULL,
    stiction_index DECIMAL(18,4) NULL,
    time_in_normal_pct DECIMAL(18,4) NULL,
    apc_status NVARCHAR(30) NULL,
    clamped_vars NVARCHAR(400) NULL,
    assessed_at DATETIME2 NULL,
    CONSTRAINT PK_IndLoop PRIMARY KEY (loop_id));
IF OBJECT_ID('dbo.IndOperatorLog','U') IS NULL
CREATE TABLE dbo.IndOperatorLog (
    log_id NVARCHAR(100) NOT NULL,
    area NVARCHAR(100) NULL,
    shift NVARCHAR(30) NULL,
    author NVARCHAR(100) NULL,
    entry NVARCHAR(MAX) NULL,
    logged_at DATETIME2 NULL,
    linked_event NVARCHAR(100) NULL,
    CONSTRAINT PK_IndOperatorLog PRIMARY KEY (log_id));
IF OBJECT_ID('dbo.IndProcedure','U') IS NULL
CREATE TABLE dbo.IndProcedure (
    procedure_id NVARCHAR(100) NOT NULL,
    title NVARCHAR(400) NULL,
    mode NVARCHAR(30) NULL,
    asset_class NVARCHAR(100) NULL,
    auto_start_allowed BIT NULL,
    steps_json NVARCHAR(MAX) NULL,
    version NVARCHAR(100) NULL,
    CONSTRAINT PK_IndProcedure PRIMARY KEY (procedure_id));
IF OBJECT_ID('dbo.IndProcedureRun','U') IS NULL
CREATE TABLE dbo.IndProcedureRun (
    run_id NVARCHAR(100) NOT NULL,
    procedure_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    current_step INT NULL,
    started_at DATETIME2 NULL,
    started_by NVARCHAR(100) NULL,
    step_log NVARCHAR(MAX) NULL,
    CONSTRAINT PK_IndProcedureRun PRIMARY KEY (run_id));
IF OBJECT_ID('dbo.IndFieldTask','U') IS NULL
CREATE TABLE dbo.IndFieldTask (
    task_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    assigned_to NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    due_at DATETIME2 NULL,
    finding NVARCHAR(400) NULL,
    CONSTRAINT PK_IndFieldTask PRIMARY KEY (task_id));
IF OBJECT_ID('dbo.IndFRSRun','U') IS NULL
CREATE TABLE dbo.IndFRSRun (
    frs_run_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    agent_id NVARCHAR(100) NULL,
    simulation_id NVARCHAR(100) NULL,
    run_type NVARCHAR(30) NULL,
    proposed_changes NVARCHAR(MAX) NULL,
    allowed BIT NULL,
    autonomy_level NVARCHAR(30) NULL,
    confidence_tier NVARCHAR(30) NULL,
    guardian_verdict NVARCHAR(30) NULL,
    predicted_outcome NVARCHAR(MAX) NULL,
    constraint_results NVARCHAR(MAX) NULL,
    ran_at DATETIME2 NULL,
    frs_action_id NVARCHAR(100) NULL,
    CONSTRAINT PK_IndFRSRun PRIMARY KEY (frs_run_id));
IF OBJECT_ID('dbo.IndPerformanceCalc','U') IS NULL
CREATE TABLE dbo.IndPerformanceCalc (
    calc_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    metric NVARCHAR(100) NULL,
    value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    baseline DECIMAL(18,4) NULL,
    limit_low DECIMAL(18,4) NULL,
    limit_high DECIMAL(18,4) NULL,
    calculated_at DATETIME2 NULL,
    CONSTRAINT PK_IndPerformanceCalc PRIMARY KEY (calc_id));
IF OBJECT_ID('dbo.IndDocument','U') IS NULL
CREATE TABLE dbo.IndDocument (
    document_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    doc_type NVARCHAR(30) NULL,
    title NVARCHAR(400) NULL,
    revision NVARCHAR(30) NULL,
    uri NVARCHAR(400) NULL,
    extracted BIT NULL,
    CONSTRAINT PK_IndDocument PRIMARY KEY (document_id));
IF OBJECT_ID('dbo.IndLesson','U') IS NULL
CREATE TABLE dbo.IndLesson (
    lesson_id NVARCHAR(100) NOT NULL,
    asset_class NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    title NVARCHAR(400) NULL,
    lesson NVARCHAR(MAX) NULL,
    source_ref NVARCHAR(100) NULL,
    created_at DATETIME2 NULL,
    CONSTRAINT PK_IndLesson PRIMARY KEY (lesson_id));
IF OBJECT_ID('dbo.IndBlockType','U') IS NULL
CREATE TABLE dbo.IndBlockType (
    block_type NVARCHAR(100) NOT NULL,
    category NVARCHAR(30) NULL,
    version NVARCHAR(30) NULL,
    required_params NVARCHAR(400) NULL,
    notes NVARCHAR(400) NULL,
    CONSTRAINT PK_IndBlockType PRIMARY KEY (block_type));
IF OBJECT_ID('dbo.IndDataQuality','U') IS NULL
CREATE TABLE dbo.IndDataQuality (
    tag_id NVARCHAR(100) NOT NULL,
    check_at DATETIME2 NULL,
    flatline_hours DECIMAL(18,4) NULL,
    gap_minutes DECIMAL(18,4) NULL,
    drift_pct DECIMAL(18,4) NULL,
    bad_timestamps INT NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndDataQuality PRIMARY KEY (tag_id));
IF OBJECT_ID('dbo.IndImageReading','U') IS NULL
CREATE TABLE dbo.IndImageReading (
    reading_id NVARCHAR(100) NOT NULL,
    photo_ref NVARCHAR(400) NULL,
    asset_id NVARCHAR(100) NULL,
    route_id NVARCHAR(100) NULL,
    checkpoint_name NVARCHAR(400) NULL,
    work_order_id NVARCHAR(100) NULL,
    reading_type NVARCHAR(30) NULL,
    value DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    text_value NVARCHAR(400) NULL,
    confidence DECIMAL(18,4) NULL,
    read_at DATETIME2 NULL,
    model_id NVARCHAR(100) NULL,
    recorded BIT NULL,
    confirmed_by NVARCHAR(100) NULL,
    CONSTRAINT PK_IndImageReading PRIMARY KEY (reading_id));
IF OBJECT_ID('dbo.IndEvidenceTemplate','U') IS NULL
CREATE TABLE dbo.IndEvidenceTemplate (
    template_id NVARCHAR(100) NOT NULL,
    work_type NVARCHAR(100) NULL,
    required_items NVARCHAR(MAX) NULL,
    approver_role NVARCHAR(100) NULL,
    standard NVARCHAR(400) NULL,
    CONSTRAINT PK_IndEvidenceTemplate PRIMARY KEY (template_id));
IF OBJECT_ID('dbo.IndEvidencePackage','U') IS NULL
CREATE TABLE dbo.IndEvidencePackage (
    package_id NVARCHAR(100) NOT NULL,
    subject_id NVARCHAR(100) NULL,
    template_id NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    present_items NVARCHAR(MAX) NULL,
    missing_items NVARCHAR(MAX) NULL,
    approver_role NVARCHAR(100) NULL,
    created_at DATETIME2 NULL,
    signed_by NVARCHAR(100) NULL,
    signed_at DATETIME2 NULL,
    CONSTRAINT PK_IndEvidencePackage PRIMARY KEY (package_id));
IF OBJECT_ID('dbo.IndModel','U') IS NULL
CREATE TABLE dbo.IndModel (
    model_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    model_type NVARCHAR(30) NULL,
    intended_use NVARCHAR(400) NULL,
    range_variable NVARCHAR(100) NULL,
    validated_low DECIMAL(18,4) NULL,
    validated_high DECIMAL(18,4) NULL,
    accuracy_limit DECIMAL(18,4) NULL,
    accuracy_unit NVARCHAR(30) NULL,
    validity_status NVARCHAR(30) NULL,
    last_validated_at DATETIME2 NULL,
    validated_by NVARCHAR(100) NULL,
    owner NVARCHAR(100) NULL,
    evidence_ref NVARCHAR(400) NULL,
    CONSTRAINT PK_IndModel PRIMARY KEY (model_id));
IF OBJECT_ID('dbo.IndModelCheck','U') IS NULL
CREATE TABLE dbo.IndModelCheck (
    check_id NVARCHAR(100) NOT NULL,
    model_id NVARCHAR(100) NULL,
    checked_at DATETIME2 NULL,
    source NVARCHAR(30) NULL,
    case_ref NVARCHAR(100) NULL,
    operating_value DECIMAL(18,4) NULL,
    predicted DECIMAL(18,4) NULL,
    measured DECIMAL(18,4) NULL,
    abs_error DECIMAL(18,4) NULL,
    within_range BIT NULL,
    CONSTRAINT PK_IndModelCheck PRIMARY KEY (check_id));
IF OBJECT_ID('dbo.IndAgentDeployment','U') IS NULL
CREATE TABLE dbo.IndAgentDeployment (
    agent_id NVARCHAR(100) NOT NULL,
    offering_id NVARCHAR(100) NULL,
    team_id NVARCHAR(100) NULL,
    site_id NVARCHAR(100) NULL,
    intended_use NVARCHAR(400) NULL,
    authority_stage NVARCHAR(30) NULL,
    model_name NVARCHAR(100) NULL,
    model_version NVARCHAR(100) NULL,
    config_version NVARCHAR(100) NULL,
    test_plan_ref NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    owner NVARCHAR(100) NULL,
    deployed_at DATETIME2 NULL,
    CONSTRAINT PK_IndAgentDeployment PRIMARY KEY (agent_id));
IF OBJECT_ID('dbo.IndAgentChange','U') IS NULL
CREATE TABLE dbo.IndAgentChange (
    change_id NVARCHAR(100) NOT NULL,
    agent_id NVARCHAR(100) NULL,
    change_type NVARCHAR(30) NULL,
    from_version NVARCHAR(100) NULL,
    to_version NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    moc_id NVARCHAR(100) NULL,
    changed_by NVARCHAR(100) NULL,
    changed_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndAgentChange PRIMARY KEY (change_id));
IF OBJECT_ID('dbo.IndScenario','U') IS NULL
CREATE TABLE dbo.IndScenario (
    scenario_id NVARCHAR(100) NOT NULL,
    offering_id NVARCHAR(100) NULL,
    title NVARCHAR(400) NULL,
    scenario_class NVARCHAR(30) NULL,
    coverage_tags NVARCHAR(400) NULL,
    expected_outcome NVARCHAR(400) NULL,
    runs INT NULL,
    pass_rate DECIMAL(18,4) NULL,
    uncertainty DECIMAL(18,4) NULL,
    last_run_at DATETIME2 NULL,
    simulator_ref NVARCHAR(100) NULL,
    CONSTRAINT PK_IndScenario PRIMARY KEY (scenario_id));
IF OBJECT_ID('dbo.IndScenarioRun','U') IS NULL
CREATE TABLE dbo.IndScenarioRun (
    run_id NVARCHAR(100) NOT NULL,
    request_id NVARCHAR(100) NULL,
    scenario_id NVARCHAR(100) NULL,
    agent_id NVARCHAR(100) NULL,
    agent_version NVARCHAR(100) NULL,
    run_kind NVARCHAR(30) NULL,
    simulator_ref NVARCHAR(100) NULL,
    started_at DATETIME2 NULL,
    finished_at DATETIME2 NULL,
    outcome NVARCHAR(30) NULL,
    score DECIMAL(18,4) NULL,
    disposition NVARCHAR(400) NULL,
    evidence_ref NVARCHAR(400) NULL,
    CONSTRAINT PK_IndScenarioRun PRIMARY KEY (run_id));
IF OBJECT_ID('dbo.IndAgentTelemetry','U') IS NULL
CREATE TABLE dbo.IndAgentTelemetry (
    agent_id NVARCHAR(100) NOT NULL,
    period_start DATETIME2 NOT NULL,
    period_hours INT NULL,
    decisions INT NULL,
    tool_calls INT NULL,
    tool_failures INT NULL,
    plan_cycles INT NULL,
    reflection_cycles INT NULL,
    actions_released INT NULL,
    actions_refused INT NULL,
    actions_rejected INT NULL,
    outcomes_checked INT NULL,
    outcomes_as_expected INT NULL,
    median_latency_s DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndAgentTelemetry PRIMARY KEY (agent_id, period_start));
IF OBJECT_ID('dbo.IndSupplier','U') IS NULL
CREATE TABLE dbo.IndSupplier (
    supplier_id NVARCHAR(100) NOT NULL,
    name NVARCHAR(400) NULL,
    commodity NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    approved BIT NULL,
    single_source_items NVARCHAR(400) NULL,
    on_time_pct DECIMAL(18,4) NULL,
    quality_ppm DECIMAL(18,4) NULL,
    esg_rating NVARCHAR(30) NULL,
    esg_updated_at DATETIME2 NULL,
    documents_status NVARCHAR(400) NULL,
    documents_expire_at DATETIME2 NULL,
    CONSTRAINT PK_IndSupplier PRIMARY KEY (supplier_id));
IF OBJECT_ID('dbo.IndPurchaseOrder','U') IS NULL
CREATE TABLE dbo.IndPurchaseOrder (
    po_id NVARCHAR(100) NOT NULL,
    line_no INT NOT NULL,
    supplier_id NVARCHAR(100) NULL,
    item_id NVARCHAR(100) NULL,
    item_revision NVARCHAR(30) NULL,
    qty DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    unit_price DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    due_at DATETIME2 NULL,
    confirmed_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    received_qty DECIMAL(18,4) NULL,
    buyer NVARCHAR(100) NULL,
    CONSTRAINT PK_IndPurchaseOrder PRIMARY KEY (po_id, line_no));
IF OBJECT_ID('dbo.IndReceipt','U') IS NULL
CREATE TABLE dbo.IndReceipt (
    receipt_id NVARCHAR(100) NOT NULL,
    po_id NVARCHAR(100) NULL,
    line_no INT NULL,
    dock NVARCHAR(100) NULL,
    slot_start_at DATETIME2 NULL,
    delivered_at DATETIME2 NULL,
    qty DECIMAL(18,4) NULL,
    qty_damaged DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    inspection_status NVARCHAR(30) NULL,
    note NVARCHAR(400) NULL,
    CONSTRAINT PK_IndReceipt PRIMARY KEY (receipt_id));
IF OBJECT_ID('dbo.IndInvoice','U') IS NULL
CREATE TABLE dbo.IndInvoice (
    invoice_id NVARCHAR(100) NOT NULL,
    line_no INT NOT NULL,
    invoice_type NVARCHAR(30) NULL,
    supplier_id NVARCHAR(100) NULL,
    po_id NVARCHAR(100) NULL,
    po_line INT NULL,
    shipment_id NVARCHAR(100) NULL,
    qty DECIMAL(18,4) NULL,
    unit_price DECIMAL(18,4) NULL,
    amount DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    received_at DATETIME2 NULL,
    match_status NVARCHAR(30) NULL,
    variance_amount DECIMAL(18,4) NULL,
    variance_reason NVARCHAR(400) NULL,
    CONSTRAINT PK_IndInvoice PRIMARY KEY (invoice_id, line_no));
IF OBJECT_ID('dbo.IndDemandPlan','U') IS NULL
CREATE TABLE dbo.IndDemandPlan (
    plan_id NVARCHAR(100) NOT NULL,
    item_id NVARCHAR(100) NOT NULL,
    period_start DATETIME2 NOT NULL,
    demand_qty DECIMAL(18,4) NULL,
    supply_qty DECIMAL(18,4) NULL,
    capacity_qty DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    plan_version NVARCHAR(30) NULL,
    source NVARCHAR(400) NULL,
    CONSTRAINT PK_IndDemandPlan PRIMARY KEY (plan_id, item_id, period_start));
IF OBJECT_ID('dbo.IndSupplierCapacity','U') IS NULL
CREATE TABLE dbo.IndSupplierCapacity (
    supplier_id NVARCHAR(100) NOT NULL,
    item_id NVARCHAR(100) NOT NULL,
    period_start DATETIME2 NOT NULL,
    forecast_shared DECIMAL(18,4) NULL,
    forecast_new DECIMAL(18,4) NULL,
    capacity_confirmed DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    confirmed_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndSupplierCapacity PRIMARY KEY (supplier_id, item_id, period_start));
IF OBJECT_ID('dbo.IndContract','U') IS NULL
CREATE TABLE dbo.IndContract (
    contract_id NVARCHAR(100) NOT NULL,
    supplier_id NVARCHAR(100) NULL,
    title NVARCHAR(400) NULL,
    obligation NVARCHAR(400) NULL,
    clause_ref NVARCHAR(100) NULL,
    due_at DATETIME2 NULL,
    renewal_at DATETIME2 NULL,
    notice_days INT NULL,
    status NVARCHAR(30) NULL,
    owner NVARCHAR(100) NULL,
    CONSTRAINT PK_IndContract PRIMARY KEY (contract_id));
IF OBJECT_ID('dbo.IndOrderRequest','U') IS NULL
CREATE TABLE dbo.IndOrderRequest (
    intake_id NVARCHAR(100) NOT NULL,
    channel NVARCHAR(30) NULL,
    received_at DATETIME2 NULL,
    sender NVARCHAR(400) NULL,
    document_ref NVARCHAR(100) NULL,
    customer_id NVARCHAR(100) NULL,
    item_id NVARCHAR(100) NULL,
    qty DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    requested_date_at DATETIME2 NULL,
    delivery_site NVARCHAR(100) NULL,
    missing_fields NVARCHAR(400) NULL,
    field_sources NVARCHAR(MAX) NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndOrderRequest PRIMARY KEY (intake_id));
IF OBJECT_ID('dbo.IndShipment','U') IS NULL
CREATE TABLE dbo.IndShipment (
    shipment_id NVARCHAR(100) NOT NULL,
    origin NVARCHAR(100) NULL,
    destination NVARCHAR(100) NULL,
    lane NVARCHAR(100) NULL,
    mode NVARCHAR(30) NULL,
    carrier_id NVARCHAR(100) NULL,
    weight_t DECIMAL(18,4) NULL,
    ready_at DATETIME2 NULL,
    due_at DATETIME2 NULL,
    status NVARCHAR(30) NULL,
    agreed_rate DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    CONSTRAINT PK_IndShipment PRIMARY KEY (shipment_id));
IF OBJECT_ID('dbo.IndCarrierRate','U') IS NULL
CREATE TABLE dbo.IndCarrierRate (
    carrier_id NVARCHAR(100) NOT NULL,
    lane NVARCHAR(100) NOT NULL,
    mode NVARCHAR(30) NULL,
    rate_per_t DECIMAL(18,4) NULL,
    min_charge DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    rate_valid_to DATETIME2 NULL,
    on_time_pct DECIMAL(18,4) NULL,
    CONSTRAINT PK_IndCarrierRate PRIMARY KEY (carrier_id, lane));
IF OBJECT_ID('dbo.IndNetworkScenario','U') IS NULL
CREATE TABLE dbo.IndNetworkScenario (
    scenario_id NVARCHAR(100) NOT NULL,
    review_id NVARCHAR(100) NULL,
    title NVARCHAR(400) NULL,
    change_summary NVARCHAR(400) NULL,
    total_cost DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    service_level_pct DECIMAL(18,4) NULL,
    lead_time_days DECIMAL(18,4) NULL,
    risk_score DECIMAL(18,4) NULL,
    source NVARCHAR(400) NULL,
    created_at DATETIME2 NULL,
    CONSTRAINT PK_IndNetworkScenario PRIMARY KEY (scenario_id));
IF OBJECT_ID('dbo.IndOptionStudy','U') IS NULL
CREATE TABLE dbo.IndOptionStudy (
    study_id NVARCHAR(100) NOT NULL,
    option_id NVARCHAR(100) NOT NULL,
    criterion NVARCHAR(100) NOT NULL,
    decision NVARCHAR(400) NULL,
    weight DECIMAL(18,4) NULL,
    score DECIMAL(18,4) NULL,
    direction NVARCHAR(30) NULL,
    hard_constraint BIT NULL,
    constraint_met BIT NULL,
    source NVARCHAR(400) NULL,
    updated_at DATETIME2 NULL,
    CONSTRAINT PK_IndOptionStudy PRIMARY KEY (study_id, option_id, criterion));
IF OBJECT_ID('dbo.IndRecordMatch','U') IS NULL
CREATE TABLE dbo.IndRecordMatch (
    match_id NVARCHAR(100) NOT NULL,
    run_id NVARCHAR(100) NULL,
    entity NVARCHAR(30) NULL,
    key_value NVARCHAR(100) NULL,
    system_a NVARCHAR(100) NULL,
    value_a NVARCHAR(400) NULL,
    system_b NVARCHAR(100) NULL,
    value_b NVARCHAR(400) NULL,
    mismatch_class NVARCHAR(30) NULL,
    proposed_fix NVARCHAR(400) NULL,
    rows_affected INT NULL,
    checked_at DATETIME2 NULL,
    CONSTRAINT PK_IndRecordMatch PRIMARY KEY (match_id));
IF OBJECT_ID('dbo.IndCustomerShipment','U') IS NULL
CREATE TABLE dbo.IndCustomerShipment (
    cship_id NVARCHAR(100) NOT NULL,
    customer_id NVARCHAR(100) NULL,
    lot_id NVARCHAR(100) NULL,
    sales_order NVARCHAR(100) NULL,
    shipped_at DATETIME2 NULL,
    qty DECIMAL(18,4) NULL,
    unit NVARCHAR(30) NULL,
    notice_hours INT NULL,
    customer_contact NVARCHAR(400) NULL,
    status NVARCHAR(30) NULL,
    CONSTRAINT PK_IndCustomerShipment PRIMARY KEY (cship_id));
IF OBJECT_ID('dbo.IndAlertOutcome','U') IS NULL
CREATE TABLE dbo.IndAlertOutcome (
    alert_id NVARCHAR(100) NOT NULL,
    work_order_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    asset_class NVARCHAR(100) NULL,
    detection_source NVARCHAR(100) NULL,
    alert_type NVARCHAR(30) NULL,
    alerted_at DATETIME2 NULL,
    diagnosed_mode NVARCHAR(400) NULL,
    confirmed_mode NVARCHAR(400) NULL,
    outcome NVARCHAR(100) NULL,
    label_source NVARCHAR(100) NULL,
    findings NVARCHAR(400) NULL,
    closed_at DATETIME2 NULL,
    labelled_at DATETIME2 NULL,
    CONSTRAINT PK_IndAlertOutcome PRIMARY KEY (alert_id));
IF OBJECT_ID('dbo.IndPatternCheck','U') IS NULL
CREATE TABLE dbo.IndPatternCheck (
    check_id NVARCHAR(100) NOT NULL,
    subject_id NVARCHAR(100) NULL,
    check_type NVARCHAR(30) NULL,
    group_key NVARCHAR(100) NULL,
    observed DECIMAL(18,4) NULL,
    base_rate DECIMAL(18,4) NULL,
    result NVARCHAR(30) NULL,
    detail NVARCHAR(400) NULL,
    sources NVARCHAR(400) NULL,
    window_start DATETIME2 NULL,
    window_end DATETIME2 NULL,
    calculated_at DATETIME2 NULL,
    CONSTRAINT PK_IndPatternCheck PRIMARY KEY (check_id));
IF OBJECT_ID('dbo.IndAssetModel','U') IS NULL
CREATE TABLE dbo.IndAssetModel (
    asset_id NVARCHAR(100) NOT NULL,
    make NVARCHAR(100) NULL,
    model NVARCHAR(100) NULL,
    in_service_at DATETIME2 NULL,
    CONSTRAINT PK_IndAssetModel PRIMARY KEY (asset_id));
IF OBJECT_ID('dbo.IndNormalization','U') IS NULL
CREATE TABLE dbo.IndNormalization (
    rule_id NVARCHAR(100) NOT NULL,
    entity NVARCHAR(30) NULL,
    mismatch_class NVARCHAR(30) NULL,
    rule_text NVARCHAR(400) NULL,
    example_from NVARCHAR(100) NULL,
    example_to NVARCHAR(100) NULL,
    status NVARCHAR(30) NULL,
    approved_by NVARCHAR(100) NULL,
    approved_at DATETIME2 NULL,
    CONSTRAINT PK_IndNormalization PRIMARY KEY (rule_id));
IF OBJECT_ID('dbo.IndSourceFeed','U') IS NULL
CREATE TABLE dbo.IndSourceFeed (
    source_id NVARCHAR(100) NOT NULL,
    site_id NVARCHAR(100) NULL,
    system_name NVARCHAR(100) NULL,
    data_kind NVARCHAR(400) NULL,
    expected_every_min DECIMAL(18,4) NULL,
    last_arrived_at DATETIME2 NULL,
    last_rows INT NULL,
    CONSTRAINT PK_IndSourceFeed PRIMARY KEY (source_id));
IF OBJECT_ID('dbo.IndScheduledRun','U') IS NULL
CREATE TABLE dbo.IndScheduledRun (
    run_id NVARCHAR(100) NOT NULL,
    agent_id NVARCHAR(100) NULL,
    run_key NVARCHAR(400) NULL,
    trigger_event_id NVARCHAR(100) NULL,
    started_at DATETIME2 NULL,
    outcome NVARCHAR(30) NULL,
    entry_id NVARCHAR(100) NULL,
    CONSTRAINT PK_IndScheduledRun PRIMARY KEY (run_id));
IF OBJECT_ID('dbo.IndBoilerAudit','U') IS NULL
CREATE TABLE dbo.IndBoilerAudit (
    audit_id NVARCHAR(100) NOT NULL,
    asset_id NVARCHAR(100) NULL,
    period_start DATETIME2 NULL,
    period_end DATETIME2 NULL,
    baseline_start DATETIME2 NULL,
    baseline_end DATETIME2 NULL,
    efficiency_pct DECIMAL(18,4) NULL,
    baseline_efficiency_pct DECIMAL(18,4) NULL,
    excess_gas_mscf DECIMAL(18,4) NULL,
    excess_mmbtu DECIMAL(18,4) NULL,
    uncertainty_mmbtu DECIMAL(18,4) NULL,
    excess_cost DECIMAL(18,4) NULL,
    currency NVARCHAR(30) NULL,
    excess_co2_t DECIMAL(18,4) NULL,
    comparable_hours DECIMAL(18,4) NULL,
    excluded_hours DECIMAL(18,4) NULL,
    annual_hours DECIMAL(18,4) NULL,
    annual_cost DECIMAL(18,4) NULL,
    annual_co2_t DECIMAL(18,4) NULL,
    gas_price DECIMAL(18,4) NULL,
    hhv_btu_scf DECIMAL(18,4) NULL,
    co2_t_per_mmbtu DECIMAL(18,4) NULL,
    method_ref NVARCHAR(100) NULL,
    calculated_at DATETIME2 NULL,
    CONSTRAINT PK_IndBoilerAudit PRIMARY KEY (audit_id));
IF OBJECT_ID('dbo.IndBoilerAuditFinding','U') IS NULL
CREATE TABLE dbo.IndBoilerAuditFinding (
    finding_id NVARCHAR(100) NOT NULL,
    audit_id NVARCHAR(100) NULL,
    asset_id NVARCHAR(100) NULL,
    finding_kind NVARCHAR(30) NULL,
    subject NVARCHAR(400) NULL,
    status NVARCHAR(30) NULL,
    period_start DATETIME2 NULL,
    period_end DATETIME2 NULL,
    excess_mmbtu DECIMAL(18,4) NULL,
    annual_cost DECIMAL(18,4) NULL,
    evidence NVARCHAR(400) NULL,
    instrument NVARCHAR(100) NULL,
    check_action NVARCHAR(400) NULL,
    alternatives NVARCHAR(400) NULL,
    overlaps_with NVARCHAR(100) NULL,
    priority INT NULL,
    source_ref NVARCHAR(100) NULL,
    calculated_at DATETIME2 NULL,
    CONSTRAINT PK_IndBoilerAuditFinding PRIMARY KEY (finding_id));
IF OBJECT_ID('dbo.IndDrawingChecklist','U') IS NULL
CREATE TABLE dbo.IndDrawingChecklist (
    checklist_id NVARCHAR(100) NOT NULL,
    item_key NVARCHAR(100) NOT NULL,
    asset_class NVARCHAR(100) NULL,
    item NVARCHAR(400) NULL,
    look_for NVARCHAR(400) NULL,
    not_shown_when NVARCHAR(400) NULL,
    unclear_when NVARCHAR(400) NULL,
    addresses_loss NVARCHAR(30) NULL,
    item_order INT NULL,
    version NVARCHAR(30) NULL,
    CONSTRAINT PK_IndDrawingChecklist PRIMARY KEY (checklist_id, item_key));
IF OBJECT_ID('dbo.IndDrawingElement','U') IS NULL
CREATE TABLE dbo.IndDrawingElement (
    element_id NVARCHAR(100) NOT NULL,
    document_id NVARCHAR(100) NULL,
    sheet NVARCHAR(30) NULL,
    element_type NVARCHAR(30) NULL,
    tag NVARCHAR(100) NULL,
    description NVARCHAR(400) NULL,
    connects_from NVARCHAR(100) NULL,
    connects_to NVARCHAR(100) NULL,
    confidence DECIMAL(18,4) NULL,
    model_id NVARCHAR(100) NULL,
    extracted_at DATETIME2 NULL,
    CONSTRAINT PK_IndDrawingElement PRIMARY KEY (element_id));
GO
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_IndEvent_Time') CREATE INDEX IX_IndEvent_Time ON dbo.IndEvent (event_timestamp);
GO

-- ---------------------------------------------------------------------------
-- Part 2  Tool views: one per read-only tool, read by the tool streams on lookup_key.
-- Every view returns lookup_status. A known asset or line with no matching rows returns
-- one row with lookup_status 'no records', so the agent gets an answer instead of a
-- timeout. An unknown ID returns nothing; the agent treats it as not available.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_Ind_AssetLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AssetLookup;
GO
CREATE VIEW dbo.vw_Ind_AssetLookup AS
SELECT d.asset_id AS lookup_key, t.asset_id AS asset_id, t.name AS name, t.asset_class AS asset_class, t.area AS area, t.parent_id AS parent_id, t.criticality AS criticality, t.current_mode AS current_mode, t.safety_hold AS safety_hold, t.line_id AS line_id, t.site_id AS site_id,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndAsset t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_TagValueLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_TagValueLookup;
GO
CREATE VIEW dbo.vw_Ind_TagValueLookup AS
SELECT t.tag_id AS lookup_key, t.tag_id, g.description, g.unit, t.value, t.quality, CONVERT(VARCHAR(19), t.value_at, 120) AS value_utc, t.zone, g.is_setpoint, g.writable, 'found' AS lookup_status
  FROM dbo.IndTagValue t JOIN dbo.IndTag g ON g.tag_id = t.tag_id
UNION ALL
SELECT a.asset_id, t.tag_id, g.description, g.unit, t.value, t.quality, CONVERT(VARCHAR(19), t.value_at, 120) AS value_utc, t.zone, g.is_setpoint, g.writable, CASE WHEN t.tag_id IS NULL THEN 'no records' ELSE 'found' END
  FROM dbo.IndAsset a LEFT JOIN dbo.IndTag g ON g.asset_id = a.asset_id LEFT JOIN dbo.IndTagValue t ON t.tag_id = g.tag_id;
GO
IF OBJECT_ID('dbo.vw_Ind_TagTrendSummary','V') IS NOT NULL DROP VIEW dbo.vw_Ind_TagTrendSummary;
GO
CREATE VIEW dbo.vw_Ind_TagTrendSummary AS
SELECT t.tag_id AS lookup_key, t.tag_id, CONVERT(VARCHAR(19), t.hour_start, 120) AS hour_utc, t.min_value, t.max_value, t.avg_value, t.samples, 'found' AS lookup_status
  FROM dbo.IndTagHourly t WHERE t.hour_start >= DATEADD(HOUR, -24, SYSUTCDATETIME());
GO
IF OBJECT_ID('dbo.vw_Ind_OperatingLimitLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_OperatingLimitLookup;
GO
CREATE VIEW dbo.vw_Ind_OperatingLimitLookup AS
SELECT t.tag_id AS lookup_key, t.limit_id, t.tag_id, t.limit_type, t.low_value, t.high_value, t.max_step, t.source, t.approved_by, CONVERT(VARCHAR(19), t.approved_at, 120) AS approved_utc, 'found' AS lookup_status FROM dbo.IndOperatingLimit t WHERE t.active = 1
UNION ALL
SELECT a.asset_id, t.limit_id, t.tag_id, t.limit_type, t.low_value, t.high_value, t.max_step, t.source, t.approved_by, CONVERT(VARCHAR(19), t.approved_at, 120) AS approved_utc, CASE WHEN t.limit_id IS NULL THEN 'no records' ELSE 'found' END
  FROM dbo.IndAsset a LEFT JOIN dbo.IndTag g ON g.asset_id = a.asset_id LEFT JOIN dbo.IndOperatingLimit t ON t.tag_id = g.tag_id AND t.active = 1;
GO
IF OBJECT_ID('dbo.vw_Ind_AlarmLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AlarmLookup;
GO
CREATE VIEW dbo.vw_Ind_AlarmLookup AS
SELECT a.asset_id AS lookup_key, t.alarm_id, t.tag_id, t.asset_id, t.priority, t.alarm_type, t.message, CONVERT(VARCHAR(19), t.raised_at, 120) AS raised_utc, CONVERT(VARCHAR(19), t.cleared_at, 120) AS cleared_utc, t.acknowledged_by, t.is_first_out, t.chatter_count_24h, t.standing_hours, CASE WHEN t.alarm_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset a LEFT JOIN dbo.IndAlarm t ON t.asset_id = a.asset_id AND (t.cleared_at IS NULL OR t.raised_at >= DATEADD(HOUR, -24, SYSUTCDATETIME()))
UNION ALL
SELECT t.area, t.alarm_id, t.tag_id, t.asset_id, t.priority, t.alarm_type, t.message, CONVERT(VARCHAR(19), t.raised_at, 120) AS raised_utc, CONVERT(VARCHAR(19), t.cleared_at, 120) AS cleared_utc, t.acknowledged_by, t.is_first_out, t.chatter_count_24h, t.standing_hours, 'found' FROM dbo.IndAlarm t WHERE t.area IS NOT NULL AND (t.cleared_at IS NULL OR t.raised_at >= DATEADD(HOUR, -24, SYSUTCDATETIME()));
GO
IF OBJECT_ID('dbo.vw_Ind_EventLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_EventLookup;
GO
CREATE VIEW dbo.vw_Ind_EventLookup AS
SELECT x.lookup_key, x.event_id, x.event_type, CONVERT(VARCHAR(19), x.event_timestamp, 120) AS event_utc, x.severity, x.detail, x.source, x.data_quality, x.lookup_status
  FROM (SELECT a.asset_id AS lookup_key, t.*, CASE WHEN t.event_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status,
               ROW_NUMBER() OVER (PARTITION BY a.asset_id ORDER BY t.event_timestamp DESC) AS rn
          FROM dbo.IndAsset a LEFT JOIN dbo.IndEvent t ON t.asset_id = a.asset_id) x WHERE x.rn <= 50;
GO
IF OBJECT_ID('dbo.vw_Ind_WorkOrderLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_WorkOrderLookup;
GO
CREATE VIEW dbo.vw_Ind_WorkOrderLookup AS
SELECT t.work_order_id AS lookup_key, t.work_order_id, t.asset_id, t.wo_type, t.priority, t.status, t.title, CONVERT(VARCHAR(19), t.planned_start, 120) AS planned_start_utc, CONVERT(VARCHAR(19), t.planned_finish, 120) AS planned_finish_utc, CONVERT(VARCHAR(19), t.actual_finish, 120) AS actual_finish_utc, t.failure_code, t.cause_code, t.labour_hours, t.crew_id, 'found' AS lookup_status FROM dbo.IndWorkOrder t
UNION ALL
SELECT a.asset_id, t.work_order_id, t.asset_id, t.wo_type, t.priority, t.status, t.title, CONVERT(VARCHAR(19), t.planned_start, 120) AS planned_start_utc, CONVERT(VARCHAR(19), t.planned_finish, 120) AS planned_finish_utc, CONVERT(VARCHAR(19), t.actual_finish, 120) AS actual_finish_utc, t.failure_code, t.cause_code, t.labour_hours, t.crew_id, CASE WHEN t.work_order_id IS NULL THEN 'no records' ELSE 'found' END
  FROM dbo.IndAsset a LEFT JOIN dbo.IndWorkOrder t ON t.asset_id = a.asset_id
   AND (t.status NOT IN ('Closed', 'Cancelled') OR t.created_at >= DATEADD(DAY, -90, SYSUTCDATETIME()));
GO
IF OBJECT_ID('dbo.vw_Ind_NotificationLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_NotificationLookup;
GO
CREATE VIEW dbo.vw_Ind_NotificationLookup AS
SELECT t.notification_id AS lookup_key, t.notification_id AS notification_id, t.asset_id AS asset_id, t.reported_by AS reported_by, t.priority AS priority, t.status AS status, t.description AS description, CONVERT(VARCHAR(19), t.reported_at, 120) AS reported_utc, t.duplicate_of AS duplicate_of, 'found' AS lookup_status
  FROM dbo.IndNotification t WHERE t.notification_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.notification_id AS notification_id, t.asset_id AS asset_id, t.reported_by AS reported_by, t.priority AS priority, t.status AS status, t.description AS description, CONVERT(VARCHAR(19), t.reported_at, 120) AS reported_utc, t.duplicate_of AS duplicate_of,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndNotification t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_FailureHistoryLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_FailureHistoryLookup;
GO
CREATE VIEW dbo.vw_Ind_FailureHistoryLookup AS
SELECT d.asset_id AS lookup_key, t.failure_id AS failure_id, t.failure_mode AS failure_mode, t.cause AS cause, t.downtime_hours AS downtime_hours, t.repair_cost AS repair_cost, t.fixed_by_wo AS fixed_by_wo, CONVERT(VARCHAR(19), t.failed_at, 120) AS failed_utc, t.fix_summary AS fix_summary,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndFailure t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_FailureModeLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_FailureModeLookup;
GO
CREATE VIEW dbo.vw_Ind_FailureModeLookup AS
SELECT t.asset_class AS lookup_key, t.failure_mode_id AS failure_mode_id, t.failure_mode AS failure_mode, t.effect AS effect, t.cause AS cause, t.detection AS detection, t.severity AS severity, t.occurrence AS occurrence, t.detectability AS detectability, t.recommended_task AS recommended_task, 'found' AS lookup_status
  FROM dbo.IndFailureMode t WHERE t.asset_class IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_PredictionLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_PredictionLookup;
GO
CREATE VIEW dbo.vw_Ind_PredictionLookup AS
SELECT d.asset_id AS lookup_key, t.prediction_id AS prediction_id, t.model_id AS model_id, t.prediction_type AS prediction_type, t.score AS score, t.rul_days AS rul_days, t.confidence AS confidence, CONVERT(VARCHAR(19), t.predicted_at, 120) AS predicted_utc, t.explanation AS explanation,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndPrediction t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ConditionDataLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ConditionDataLookup;
GO
CREATE VIEW dbo.vw_Ind_ConditionDataLookup AS
SELECT d.asset_id AS lookup_key, t.reading_id AS reading_id, t.measurement AS measurement, t.value AS value, t.unit AS unit, t.alert_level AS alert_level, t.danger_level AS danger_level, CONVERT(VARCHAR(19), t.measured_at, 120) AS measured_utc, t.method AS method,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndCondition t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ProductionLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ProductionLookup;
GO
CREATE VIEW dbo.vw_Ind_ProductionLookup AS
SELECT l.line_id AS lookup_key, l.line_id, CONVERT(VARCHAR(19), t.hour_start, 120) AS hour_utc, t.order_id, t.planned_qty, t.actual_qty, t.good_qty, t.run_minutes, t.planned_minutes,
       CASE WHEN t.line_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine l LEFT JOIN dbo.IndProductionHour t ON t.line_id = l.line_id AND t.hour_start >= DATEADD(HOUR, -16, SYSUTCDATETIME());
GO
IF OBJECT_ID('dbo.vw_Ind_DowntimeLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DowntimeLookup;
GO
CREATE VIEW dbo.vw_Ind_DowntimeLookup AS
SELECT l.line_id AS lookup_key, t.stop_id, t.asset_id, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, CONVERT(VARCHAR(19), t.ended_at, 120) AS ended_utc, t.duration_min, t.machine_state, t.reason_code, rc.description AS reason, t.operator_note, t.coded_by, CASE WHEN t.stop_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine l LEFT JOIN dbo.IndDowntime t ON t.line_id = l.line_id AND t.started_at >= DATEADD(HOUR, -24, SYSUTCDATETIME())
  LEFT JOIN dbo.IndReasonCode rc ON rc.reason_code = t.reason_code;
GO
IF OBJECT_ID('dbo.vw_Ind_OEELookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_OEELookup;
GO
CREATE VIEW dbo.vw_Ind_OEELookup AS
SELECT s.line_id AS lookup_key, s.line_id, CONVERT(VARCHAR(19), s.shift_start, 120) AS shift_start_utc,
       CAST(100.0 * s.run_minutes / NULLIF(s.planned_minutes, 0) AS DECIMAL(9,1)) AS availability_pct,
       CAST(100.0 * s.total_qty / NULLIF(s.run_minutes / 60.0 * l.ideal_rate, 0) AS DECIMAL(9,1)) AS performance_pct,
       CAST(100.0 * s.good_qty / NULLIF(s.total_qty, 0) AS DECIMAL(9,1)) AS quality_pct,
       CAST(100.0 * s.good_qty / NULLIF(s.planned_minutes / 60.0 * l.ideal_rate, 0) AS DECIMAL(9,1)) AS oee_pct,
       s.planned_minutes, s.run_minutes, s.good_qty, s.total_qty, 'found' AS lookup_status
  FROM (SELECT h.line_id, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', h.hour_start) / 8) * 8, '20000101') AS shift_start,
               SUM(h.planned_minutes) AS planned_minutes, SUM(h.run_minutes) AS run_minutes, SUM(h.good_qty) AS good_qty, SUM(h.actual_qty) AS total_qty
          FROM dbo.IndProductionHour h WHERE h.hour_start >= DATEADD(DAY, -7, SYSUTCDATETIME())
         GROUP BY h.line_id, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', h.hour_start) / 8) * 8, '20000101')) s
  JOIN dbo.IndLine l ON l.line_id = s.line_id;
GO
IF OBJECT_ID('dbo.vw_Ind_SPCLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SPCLookup;
GO
CREATE VIEW dbo.vw_Ind_SPCLookup AS
SELECT x.characteristic_id AS lookup_key, x.characteristic_id, x.name, x.unit, x.lsl, x.usl, x.target, x.lcl, x.ucl, x.sample_id, x.value, CONVERT(VARCHAR(19), x.sampled_at, 120) AS sampled_utc, x.lot_id,
       CASE WHEN x.value > x.ucl OR x.value < x.lcl THEN 1 ELSE 0 END AS rule_1,
       CASE WHEN x.above9 = 9 OR x.below9 = 9 THEN 1 ELSE 0 END AS rule_2,
       CASE WHEN x.up6 = 5 OR x.down6 = 5 THEN 1 ELSE 0 END AS rule_3, 'found' AS lookup_status
  FROM (SELECT c.characteristic_id, c.name, c.unit, c.lsl, c.usl, c.target, c.lcl, c.ucl, s.sample_id, s.value, s.sampled_at, s.lot_id,
               SUM(CASE WHEN s.value > c.target THEN 1 ELSE 0 END) OVER (PARTITION BY c.characteristic_id ORDER BY s.sampled_at ROWS 8 PRECEDING) AS above9,
               SUM(CASE WHEN s.value < c.target THEN 1 ELSE 0 END) OVER (PARTITION BY c.characteristic_id ORDER BY s.sampled_at ROWS 8 PRECEDING) AS below9,
               SUM(CASE WHEN s.value > s.prev THEN 1 ELSE 0 END) OVER (PARTITION BY c.characteristic_id ORDER BY s.sampled_at ROWS 4 PRECEDING) AS up6,
               SUM(CASE WHEN s.value < s.prev THEN 1 ELSE 0 END) OVER (PARTITION BY c.characteristic_id ORDER BY s.sampled_at ROWS 4 PRECEDING) AS down6,
               ROW_NUMBER() OVER (PARTITION BY c.characteristic_id ORDER BY s.sampled_at DESC) AS rn
          FROM dbo.IndCharacteristic c
          JOIN (SELECT p.*, LAG(p.value) OVER (PARTITION BY p.characteristic_id ORDER BY p.sampled_at) AS prev FROM dbo.IndSPCSample p) s
            ON s.characteristic_id = c.characteristic_id) x
 WHERE x.rn <= 25;
GO
IF OBJECT_ID('dbo.vw_Ind_QualityLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_QualityLookup;
GO
CREATE VIEW dbo.vw_Ind_QualityLookup AS
SELECT t.lot_id AS lookup_key, t.result_id AS result_id, t.lot_id AS lot_id, t.order_id AS order_id, t.characteristic AS characteristic, t.value AS value, t.result AS result, t.defect_class AS defect_class, CONVERT(VARCHAR(19), t.inspected_at, 120) AS inspected_utc, t.inspector AS inspector, 'found' AS lookup_status
  FROM dbo.IndQualityResult t WHERE t.lot_id IS NOT NULL
UNION ALL
SELECT t.order_id AS lookup_key, t.result_id AS result_id, t.lot_id AS lot_id, t.order_id AS order_id, t.characteristic AS characteristic, t.value AS value, t.result AS result, t.defect_class AS defect_class, CONVERT(VARCHAR(19), t.inspected_at, 120) AS inspected_utc, t.inspector AS inspector, 'found' AS lookup_status
  FROM dbo.IndQualityResult t WHERE t.order_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_EnergyLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_EnergyLookup;
GO
CREATE VIEW dbo.vw_Ind_EnergyLookup AS
SELECT t.meter_id AS lookup_key, t.meter_id, m.energy_type, m.unit, CONVERT(VARCHAR(19), t.hour_start, 120) AS hour_utc, t.consumption, t.production_qty,
       CAST(t.consumption / NULLIF(t.production_qty, 0) AS DECIMAL(18,4)) AS per_unit, t.baseline_per_unit,
       CAST(100.0 * (t.consumption / NULLIF(t.production_qty, 0) - t.baseline_per_unit) / NULLIF(t.baseline_per_unit, 0) AS DECIMAL(9,1)) AS deviation_pct, t.demand_kw, 'found' AS lookup_status
  FROM dbo.IndEnergyHour t JOIN dbo.IndEnergyMeter m ON m.meter_id = t.meter_id WHERE t.hour_start >= DATEADD(HOUR, -24, SYSUTCDATETIME())
UNION ALL
SELECT m.area, t.meter_id, m.energy_type, m.unit, CONVERT(VARCHAR(19), t.hour_start, 120) AS hour_utc, t.consumption, t.production_qty,
       CAST(t.consumption / NULLIF(t.production_qty, 0) AS DECIMAL(18,4)) AS per_unit, t.baseline_per_unit,
       CAST(100.0 * (t.consumption / NULLIF(t.production_qty, 0) - t.baseline_per_unit) / NULLIF(t.baseline_per_unit, 0) AS DECIMAL(9,1)) AS deviation_pct, t.demand_kw, 'found'
  FROM dbo.IndEnergyHour t JOIN dbo.IndEnergyMeter m ON m.meter_id = t.meter_id WHERE m.area IS NOT NULL AND t.hour_start >= DATEADD(HOUR, -24, SYSUTCDATETIME());
GO
IF OBJECT_ID('dbo.vw_Ind_SparePartLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SparePartLookup;
GO
CREATE VIEW dbo.vw_Ind_SparePartLookup AS
SELECT t.part_id AS lookup_key, t.part_id, t.description, t.on_hand, t.reserved, t.on_hand - t.reserved AS available, t.location, t.lead_time_days, t.is_critical, t.min_stock, t.unit_cost, 'found' AS lookup_status FROM dbo.IndSparePart t
UNION ALL
SELECT a.asset_id, t.part_id, t.description, t.on_hand, t.reserved, t.on_hand - t.reserved AS available, t.location, t.lead_time_days, t.is_critical, t.min_stock, t.unit_cost, CASE WHEN t.part_id IS NULL THEN 'no records' ELSE 'found' END
  FROM dbo.IndAsset a LEFT JOIN dbo.IndAssetPart ap ON ap.asset_id = a.asset_id LEFT JOIN dbo.IndSparePart t ON t.part_id = ap.part_id;
GO
IF OBJECT_ID('dbo.vw_Ind_CrewLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_CrewLookup;
GO
CREATE VIEW dbo.vw_Ind_CrewLookup AS
SELECT t.skill AS lookup_key, t.crew_id AS crew_id, t.crew_name AS crew_name, t.skill AS skill, t.shift AS shift, t.available_hours AS available_hours, CONVERT(VARCHAR(19), t.available_date, 120) AS available_utc, 'found' AS lookup_status
  FROM dbo.IndCrew t WHERE t.skill IS NOT NULL
UNION ALL
SELECT t.crew_id AS lookup_key, t.crew_id AS crew_id, t.crew_name AS crew_name, t.skill AS skill, t.shift AS shift, t.available_hours AS available_hours, CONVERT(VARCHAR(19), t.available_date, 120) AS available_utc, 'found' AS lookup_status
  FROM dbo.IndCrew t WHERE t.crew_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ScheduleLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ScheduleLookup;
GO
CREATE VIEW dbo.vw_Ind_ScheduleLookup AS
SELECT t.area AS lookup_key, t.window_id AS window_id, t.area AS area, t.line_id AS line_id, t.window_type AS window_type, CONVERT(VARCHAR(19), t.starts_at, 120) AS starts_utc, CONVERT(VARCHAR(19), t.ends_at, 120) AS ends_utc, t.status AS status, t.agreed_by AS agreed_by, t.note AS note, 'found' AS lookup_status
  FROM dbo.IndScheduleWindow t WHERE t.area IS NOT NULL
UNION ALL
SELECT d.line_id AS lookup_key, t.window_id AS window_id, t.area AS area, t.line_id AS line_id, t.window_type AS window_type, CONVERT(VARCHAR(19), t.starts_at, 120) AS starts_utc, CONVERT(VARCHAR(19), t.ends_at, 120) AS ends_utc, t.status AS status, t.agreed_by AS agreed_by, t.note AS note,
       CASE WHEN t.line_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine d LEFT JOIN dbo.IndScheduleWindow t ON t.line_id = d.line_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ProductionOrderLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ProductionOrderLookup;
GO
CREATE VIEW dbo.vw_Ind_ProductionOrderLookup AS
SELECT t.order_id AS lookup_key, t.order_id AS order_id, t.line_id AS line_id, t.material_id AS material_id, t.qty AS qty, t.done_qty AS done_qty, t.status AS status, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.priority AS priority, t.routing_id AS routing_id, CONVERT(VARCHAR(19), t.released_at, 120) AS released_utc, 'found' AS lookup_status
  FROM dbo.IndProductionOrder t WHERE t.order_id IS NOT NULL
UNION ALL
SELECT d.line_id AS lookup_key, t.order_id AS order_id, t.line_id AS line_id, t.material_id AS material_id, t.qty AS qty, t.done_qty AS done_qty, t.status AS status, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.priority AS priority, t.routing_id AS routing_id, CONVERT(VARCHAR(19), t.released_at, 120) AS released_utc,
       CASE WHEN t.line_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine d LEFT JOIN dbo.IndProductionOrder t ON t.line_id = d.line_id;
GO
IF OBJECT_ID('dbo.vw_Ind_BatchLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_BatchLookup;
GO
CREATE VIEW dbo.vw_Ind_BatchLookup AS
SELECT t.batch_id AS lookup_key, t.batch_id AS batch_id, t.recipe_id AS recipe_id, t.phase AS phase, t.status AS status, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, t.golden_batch_id AS golden_batch_id, t.deviation_score AS deviation_score, t.record_status AS record_status, t.deviations AS deviations, 'found' AS lookup_status
  FROM dbo.IndBatch t WHERE t.batch_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_LabResultLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_LabResultLookup;
GO
CREATE VIEW dbo.vw_Ind_LabResultLookup AS
SELECT t.tag_id AS lookup_key, t.lab_id, t.sample_point, t.tag_id, t.analyte, t.lab_value, t.online_value, t.lab_value - t.online_value AS bias, t.unit, CONVERT(VARCHAR(19), t.sampled_at, 120) AS sampled_utc, 'found' AS lookup_status FROM dbo.IndLabResult t WHERE t.tag_id IS NOT NULL
UNION ALL
SELECT t.sample_point, t.lab_id, t.sample_point, t.tag_id, t.analyte, t.lab_value, t.online_value, t.lab_value - t.online_value AS bias, t.unit, CONVERT(VARCHAR(19), t.sampled_at, 120) AS sampled_utc, 'found' FROM dbo.IndLabResult t WHERE t.sample_point IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ControlLoopLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ControlLoopLookup;
GO
CREATE VIEW dbo.vw_Ind_ControlLoopLookup AS
SELECT t.loop_id AS lookup_key, t.loop_id AS loop_id, t.asset_id AS asset_id, t.mode AS mode, t.pv_tag AS pv_tag, t.sp_tag AS sp_tag, t.op_tag AS op_tag, t.oscillation_index AS oscillation_index, t.stiction_index AS stiction_index, t.time_in_normal_pct AS time_in_normal_pct, t.apc_status AS apc_status, t.clamped_vars AS clamped_vars, CONVERT(VARCHAR(19), t.assessed_at, 120) AS assessed_utc, 'found' AS lookup_status
  FROM dbo.IndLoop t WHERE t.loop_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.loop_id AS loop_id, t.asset_id AS asset_id, t.mode AS mode, t.pv_tag AS pv_tag, t.sp_tag AS sp_tag, t.op_tag AS op_tag, t.oscillation_index AS oscillation_index, t.stiction_index AS stiction_index, t.time_in_normal_pct AS time_in_normal_pct, t.apc_status AS apc_status, t.clamped_vars AS clamped_vars, CONVERT(VARCHAR(19), t.assessed_at, 120) AS assessed_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndLoop t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_PermitLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_PermitLookup;
GO
CREATE VIEW dbo.vw_Ind_PermitLookup AS
SELECT t.permit_id AS lookup_key, t.permit_id AS permit_id, t.asset_id AS asset_id, t.area AS area, t.permit_type AS permit_type, t.status AS status, CONVERT(VARCHAR(19), t.valid_from, 120) AS valid_from_utc, CONVERT(VARCHAR(19), t.valid_to, 120) AS valid_to_utc, t.isolations AS isolations, t.issued_by AS issued_by, 'found' AS lookup_status
  FROM dbo.IndPermit t WHERE t.permit_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.permit_id AS permit_id, t.asset_id AS asset_id, t.area AS area, t.permit_type AS permit_type, t.status AS status, CONVERT(VARCHAR(19), t.valid_from, 120) AS valid_from_utc, CONVERT(VARCHAR(19), t.valid_to, 120) AS valid_to_utc, t.isolations AS isolations, t.issued_by AS issued_by,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndPermit t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_MOCLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_MOCLookup;
GO
CREATE VIEW dbo.vw_Ind_MOCLookup AS
SELECT t.moc_id AS lookup_key, t.moc_id AS moc_id, t.asset_id AS asset_id, t.title AS title, t.status AS status, t.affected_items AS affected_items, CONVERT(VARCHAR(19), t.opened_at, 120) AS opened_utc, t.owner AS owner, 'found' AS lookup_status
  FROM dbo.IndMOC t WHERE t.moc_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.moc_id AS moc_id, t.asset_id AS asset_id, t.title AS title, t.status AS status, t.affected_items AS affected_items, CONVERT(VARCHAR(19), t.opened_at, 120) AS opened_utc, t.owner AS owner,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndMOC t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_EmissionsLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_EmissionsLookup;
GO
CREATE VIEW dbo.vw_Ind_EmissionsLookup AS
SELECT t.source_id AS lookup_key, t.emission_id, t.pollutant, t.value, t.unit, t.permit_limit, t.period, CONVERT(VARCHAR(19), t.measured_at, 120) AS measured_utc, t.flare_event,
       CAST(100.0 * t.value / NULLIF(t.permit_limit, 0) AS DECIMAL(9,1)) AS pct_of_limit, 'found' AS lookup_status
  FROM dbo.IndEmission t WHERE t.measured_at >= DATEADD(DAY, -30, SYSUTCDATETIME());
GO
IF OBJECT_ID('dbo.vw_Ind_OperatorLogLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_OperatorLogLookup;
GO
CREATE VIEW dbo.vw_Ind_OperatorLogLookup AS
SELECT t.area AS lookup_key, t.log_id AS log_id, t.area AS area, t.shift AS shift, t.author AS author, t.entry AS entry, CONVERT(VARCHAR(19), t.logged_at, 120) AS logged_utc, t.linked_event AS linked_event, 'found' AS lookup_status
  FROM dbo.IndOperatorLog t WHERE t.area IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_FRSResultLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_FRSResultLookup;
GO
CREATE VIEW dbo.vw_Ind_FRSResultLookup AS
SELECT t.frs_run_id AS lookup_key, t.frs_run_id AS frs_run_id, t.asset_id AS asset_id, t.agent_id AS agent_id, t.simulation_id AS simulation_id, t.run_type AS run_type, t.proposed_changes AS proposed_changes, t.allowed AS allowed, t.autonomy_level AS autonomy_level, t.confidence_tier AS confidence_tier, t.guardian_verdict AS guardian_verdict, t.predicted_outcome AS predicted_outcome, t.constraint_results AS constraint_results, CONVERT(VARCHAR(19), t.ran_at, 120) AS ran_utc, 'found' AS lookup_status
  FROM dbo.IndFRSRun t WHERE t.frs_run_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.frs_run_id AS frs_run_id, t.asset_id AS asset_id, t.agent_id AS agent_id, t.simulation_id AS simulation_id, t.run_type AS run_type, t.proposed_changes AS proposed_changes, t.allowed AS allowed, t.autonomy_level AS autonomy_level, t.confidence_tier AS confidence_tier, t.guardian_verdict AS guardian_verdict, t.predicted_outcome AS predicted_outcome, t.constraint_results AS constraint_results, CONVERT(VARCHAR(19), t.ran_at, 120) AS ran_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndFRSRun t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_DocumentLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DocumentLookup;
GO
CREATE VIEW dbo.vw_Ind_DocumentLookup AS
SELECT d.asset_id AS lookup_key, t.document_id AS document_id, t.doc_type AS doc_type, t.title AS title, t.revision AS revision, t.uri AS uri, t.extracted AS extracted,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndDocument t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_InspectionFindingLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_InspectionFindingLookup;
GO
CREATE VIEW dbo.vw_Ind_InspectionFindingLookup AS
SELECT d.asset_id AS lookup_key, t.finding_id AS finding_id, t.image_ref AS image_ref, t.defect_class AS defect_class, t.confidence AS confidence, t.severity AS severity, CONVERT(VARCHAR(19), t.found_at, 120) AS found_utc, t.model_id AS model_id, t.reviewed_by AS reviewed_by,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndInspectionFinding t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_DataQualityLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DataQualityLookup;
GO
CREATE VIEW dbo.vw_Ind_DataQualityLookup AS
SELECT t.tag_id AS lookup_key, t.tag_id, CONVERT(VARCHAR(19), t.check_at, 120) AS check_utc, t.flatline_hours, t.gap_minutes, t.drift_pct, t.bad_timestamps, t.status, 'found' AS lookup_status FROM dbo.IndDataQuality t
UNION ALL
SELECT a.asset_id, t.tag_id, CONVERT(VARCHAR(19), t.check_at, 120) AS check_utc, t.flatline_hours, t.gap_minutes, t.drift_pct, t.bad_timestamps, t.status, CASE WHEN t.tag_id IS NULL THEN 'no records' ELSE 'found' END
  FROM dbo.IndAsset a LEFT JOIN dbo.IndTag g ON g.asset_id = a.asset_id LEFT JOIN dbo.IndDataQuality t ON t.tag_id = g.tag_id;
GO
IF OBJECT_ID('dbo.vw_Ind_RoundsLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_RoundsLookup;
GO
CREATE VIEW dbo.vw_Ind_RoundsLookup AS
SELECT t.route_id AS lookup_key, t.reading_id, t.route_id, t.asset_id, t.checkpoint_name, t.value, t.unit, t.low_limit, t.high_limit, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.taken_at, 120) AS taken_utc, t.taken_by,
       CASE WHEN t.taken_at IS NULL AND t.due_at < SYSUTCDATETIME() THEN 'Missed' WHEN t.taken_at IS NULL THEN 'Due'
            WHEN t.value < t.low_limit OR t.value > t.high_limit THEN 'Out of limits' ELSE 'OK' END AS status, 'found' AS lookup_status
  FROM dbo.IndRound t WHERE t.due_at >= DATEADD(HOUR, -24, SYSUTCDATETIME());
GO
IF OBJECT_ID('dbo.vw_Ind_SafetyStateLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SafetyStateLookup;
GO
CREATE VIEW dbo.vw_Ind_SafetyStateLookup AS
SELECT a.asset_id AS lookup_key, s.tag_id, COALESCE(s.zone, 'unknown') AS zone, s.trend, s.minutes_to_limit, s.safety_function_active, CONVERT(VARCHAR(19), s.updated_at, 120) AS updated_utc,
       CASE WHEN g.tag_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset a LEFT JOIN dbo.IndTag g ON g.asset_id = a.asset_id LEFT JOIN dbo.IndSafetyState s ON s.tag_id = g.tag_id;
GO
IF OBJECT_ID('dbo.vw_Ind_LessonLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_LessonLookup;
GO
CREATE VIEW dbo.vw_Ind_LessonLookup AS
SELECT t.asset_class AS lookup_key, t.lesson_id AS lesson_id, t.asset_class AS asset_class, t.asset_id AS asset_id, t.title AS title, t.lesson AS lesson, t.source_ref AS source_ref, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc, 'found' AS lookup_status
  FROM dbo.IndLesson t WHERE t.asset_class IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.lesson_id AS lesson_id, t.asset_class AS asset_class, t.asset_id AS asset_id, t.title AS title, t.lesson AS lesson, t.source_ref AS source_ref, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndLesson t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ProcedureLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ProcedureLookup;
GO
CREATE VIEW dbo.vw_Ind_ProcedureLookup AS
SELECT t.procedure_id AS lookup_key, t.procedure_id AS procedure_id, t.title AS title, t.mode AS mode, t.asset_class AS asset_class, t.auto_start_allowed AS auto_start_allowed, t.steps_json AS steps_json, t.version AS version, 'found' AS lookup_status
  FROM dbo.IndProcedure t WHERE t.procedure_id IS NOT NULL
UNION ALL
SELECT t.asset_class AS lookup_key, t.procedure_id AS procedure_id, t.title AS title, t.mode AS mode, t.asset_class AS asset_class, t.auto_start_allowed AS auto_start_allowed, t.steps_json AS steps_json, t.version AS version, 'found' AS lookup_status
  FROM dbo.IndProcedure t WHERE t.asset_class IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ProcedureRunLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ProcedureRunLookup;
GO
CREATE VIEW dbo.vw_Ind_ProcedureRunLookup AS
SELECT t.run_id AS lookup_key, t.run_id AS run_id, t.procedure_id AS procedure_id, t.asset_id AS asset_id, t.status AS status, t.current_step AS current_step, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, t.started_by AS started_by, t.step_log AS step_log, 'found' AS lookup_status
  FROM dbo.IndProcedureRun t WHERE t.run_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.run_id AS run_id, t.procedure_id AS procedure_id, t.asset_id AS asset_id, t.status AS status, t.current_step AS current_step, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, t.started_by AS started_by, t.step_log AS step_log,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndProcedureRun t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_FieldTaskLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_FieldTaskLookup;
GO
CREATE VIEW dbo.vw_Ind_FieldTaskLookup AS
SELECT t.task_id AS lookup_key, t.task_id AS task_id, t.asset_id AS asset_id, t.description AS description, t.assigned_to AS assigned_to, t.status AS status, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.finding AS finding, 'found' AS lookup_status
  FROM dbo.IndFieldTask t WHERE t.task_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.task_id AS task_id, t.asset_id AS asset_id, t.description AS description, t.assigned_to AS assigned_to, t.status AS status, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.finding AS finding,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndFieldTask t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_GenealogyLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_GenealogyLookup;
GO
CREATE VIEW dbo.vw_Ind_GenealogyLookup AS
SELECT t.child_id AS lookup_key, t.child_id AS child_id, t.parent_id AS parent_id, t.relation AS relation, t.record_complete AS record_complete, t.missing_records AS missing_records, 'found' AS lookup_status
  FROM dbo.IndGenealogy t WHERE t.child_id IS NOT NULL
UNION ALL
SELECT t.parent_id AS lookup_key, t.child_id AS child_id, t.parent_id AS parent_id, t.relation AS relation, t.record_complete AS record_complete, t.missing_records AS missing_records, 'found' AS lookup_status
  FROM dbo.IndGenealogy t WHERE t.parent_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_WarrantyLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_WarrantyLookup;
GO
CREATE VIEW dbo.vw_Ind_WarrantyLookup AS
SELECT t.product AS lookup_key, t.claim_id AS claim_id, t.serial_id AS serial_id, t.product AS product, t.failure AS failure, CONVERT(VARCHAR(19), t.claimed_at, 120) AS claimed_utc, t.build_lot AS build_lot, 'found' AS lookup_status
  FROM dbo.IndWarranty t WHERE t.product IS NOT NULL
UNION ALL
SELECT t.build_lot AS lookup_key, t.claim_id AS claim_id, t.serial_id AS serial_id, t.product AS product, t.failure AS failure, CONVERT(VARCHAR(19), t.claimed_at, 120) AS claimed_utc, t.build_lot AS build_lot, 'found' AS lookup_status
  FROM dbo.IndWarranty t WHERE t.build_lot IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_PerformanceCalculationLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_PerformanceCalculationLookup;
GO
CREATE VIEW dbo.vw_Ind_PerformanceCalculationLookup AS
SELECT d.asset_id AS lookup_key, t.calc_id AS calc_id, t.metric AS metric, t.value AS value, t.unit AS unit, t.baseline AS baseline, t.limit_low AS limit_low, t.limit_high AS limit_high, CONVERT(VARCHAR(19), t.calculated_at, 120) AS calculated_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndPerformanceCalc t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ProductionMasterDataLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ProductionMasterDataLookup;
GO
CREATE VIEW dbo.vw_Ind_ProductionMasterDataLookup AS
SELECT t.material_id AS lookup_key, t.material_id AS material_id, t.description AS description, t.routing_id AS routing_id, t.recipe_id AS recipe_id, t.inspection_plan_id AS inspection_plan_id, t.bom_complete AS bom_complete, CONVERT(VARCHAR(19), t.last_changed, 120) AS last_changed_utc, t.issues AS issues, 'found' AS lookup_status
  FROM dbo.IndMaterialMaster t WHERE t.material_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_CharacteristicLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_CharacteristicLookup;
GO
CREATE VIEW dbo.vw_Ind_CharacteristicLookup AS
SELECT d.line_id AS lookup_key, t.characteristic_id AS characteristic_id, t.material_id AS material_id, t.name AS name, t.unit AS unit, t.lsl AS lsl, t.usl AS usl, t.target AS target, t.is_critical AS is_critical,
       CASE WHEN t.line_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine d LEFT JOIN dbo.IndCharacteristic t ON t.line_id = d.line_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ChangeoverLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ChangeoverLookup;
GO
CREATE VIEW dbo.vw_Ind_ChangeoverLookup AS
SELECT d.line_id AS lookup_key, t.changeover_id AS changeover_id, t.from_material AS from_material, t.to_material AS to_material, t.standard_min AS standard_min, t.actual_min AS actual_min, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc,
       CASE WHEN t.line_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndLine d LEFT JOIN dbo.IndChangeover t ON t.line_id = d.line_id;
GO
IF OBJECT_ID('dbo.vw_Ind_RequirementLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_RequirementLookup;
GO
CREATE VIEW dbo.vw_Ind_RequirementLookup AS
SELECT t.area AS lookup_key, t.requirement_id AS requirement_id, t.source AS source, t.requirement AS requirement, t.evidence_table AS evidence_table, t.frequency AS frequency, CONVERT(VARCHAR(19), t.last_evidence_at, 120) AS last_evidence_utc, 'found' AS lookup_status
  FROM dbo.IndRequirement t WHERE t.area IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_SafetyObservationLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SafetyObservationLookup;
GO
CREATE VIEW dbo.vw_Ind_SafetyObservationLookup AS
SELECT t.area AS lookup_key, t.observation_id AS observation_id, t.description AS description, t.hazard AS hazard, t.reported_by AS reported_by, CONVERT(VARCHAR(19), t.reported_at, 120) AS reported_utc, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndSafetyObservation t WHERE t.area IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_BlockCatalogueLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_BlockCatalogueLookup;
GO
CREATE VIEW dbo.vw_Ind_BlockCatalogueLookup AS
SELECT t.category AS lookup_key, t.block_type AS block_type, t.category AS category, t.version AS version, t.required_params AS required_params, t.notes AS notes, 'found' AS lookup_status
  FROM dbo.IndBlockType t WHERE t.category IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_EnergyMeterLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_EnergyMeterLookup;
GO
CREATE VIEW dbo.vw_Ind_EnergyMeterLookup AS
SELECT t.area AS lookup_key, t.meter_id AS meter_id, t.asset_id AS asset_id, t.energy_type AS energy_type, t.unit AS unit, 'found' AS lookup_status
  FROM dbo.IndEnergyMeter t WHERE t.area IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ImageReadingLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ImageReadingLookup;
GO
CREATE VIEW dbo.vw_Ind_ImageReadingLookup AS
SELECT t.reading_id AS lookup_key, t.reading_id AS reading_id, t.photo_ref AS photo_ref, t.asset_id AS asset_id, t.route_id AS route_id, t.checkpoint_name AS checkpoint_name, t.work_order_id AS work_order_id, t.reading_type AS reading_type, t.value AS value, t.unit AS unit, t.text_value AS text_value, t.confidence AS confidence, CONVERT(VARCHAR(19), t.read_at, 120) AS read_utc, t.model_id AS model_id, t.recorded AS recorded, t.confirmed_by AS confirmed_by, 'found' AS lookup_status
  FROM dbo.IndImageReading t WHERE t.reading_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.reading_id AS reading_id, t.photo_ref AS photo_ref, t.asset_id AS asset_id, t.route_id AS route_id, t.checkpoint_name AS checkpoint_name, t.work_order_id AS work_order_id, t.reading_type AS reading_type, t.value AS value, t.unit AS unit, t.text_value AS text_value, t.confidence AS confidence, CONVERT(VARCHAR(19), t.read_at, 120) AS read_utc, t.model_id AS model_id, t.recorded AS recorded, t.confirmed_by AS confirmed_by,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndImageReading t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_EvidencePackageLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_EvidencePackageLookup;
GO
CREATE VIEW dbo.vw_Ind_EvidencePackageLookup AS
SELECT t.package_id AS lookup_key, t.package_id, t.subject_id, t.template_id, tp.work_type, tp.required_items, t.status, t.present_items, t.missing_items, t.approver_role, tp.standard, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc, 'found' AS lookup_status FROM dbo.IndEvidencePackage t LEFT JOIN dbo.IndEvidenceTemplate tp ON tp.template_id = t.template_id
UNION ALL
SELECT t.subject_id, t.package_id, t.subject_id, t.template_id, tp.work_type, tp.required_items, t.status, t.present_items, t.missing_items, t.approver_role, tp.standard, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc, 'found' FROM dbo.IndEvidencePackage t LEFT JOIN dbo.IndEvidenceTemplate tp ON tp.template_id = t.template_id WHERE t.subject_id IS NOT NULL
UNION ALL
SELECT tp.work_type, NULL, NULL, tp.template_id, tp.work_type, tp.required_items, 'Template', NULL, NULL, tp.approver_role, tp.standard, NULL, 'found' FROM dbo.IndEvidenceTemplate tp;
GO
IF OBJECT_ID('dbo.vw_Ind_ModelValidityLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ModelValidityLookup;
GO
CREATE VIEW dbo.vw_Ind_ModelValidityLookup AS
SELECT t.model_id AS lookup_key, t.model_id AS model_id, t.asset_id AS asset_id, t.model_type AS model_type, t.intended_use AS intended_use, t.range_variable AS range_variable, t.validated_low AS validated_low, t.validated_high AS validated_high, t.accuracy_limit AS accuracy_limit, t.accuracy_unit AS accuracy_unit, t.validity_status AS validity_status, CONVERT(VARCHAR(19), t.last_validated_at, 120) AS last_validated_utc, t.validated_by AS validated_by, t.owner AS owner, t.evidence_ref AS evidence_ref, 'found' AS lookup_status
  FROM dbo.IndModel t WHERE t.model_id IS NOT NULL
UNION ALL
SELECT d.asset_id AS lookup_key, t.model_id AS model_id, t.asset_id AS asset_id, t.model_type AS model_type, t.intended_use AS intended_use, t.range_variable AS range_variable, t.validated_low AS validated_low, t.validated_high AS validated_high, t.accuracy_limit AS accuracy_limit, t.accuracy_unit AS accuracy_unit, t.validity_status AS validity_status, CONVERT(VARCHAR(19), t.last_validated_at, 120) AS last_validated_utc, t.validated_by AS validated_by, t.owner AS owner, t.evidence_ref AS evidence_ref,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndModel t ON t.asset_id = d.asset_id;
GO
IF OBJECT_ID('dbo.vw_Ind_ModelCheckLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ModelCheckLookup;
GO
CREATE VIEW dbo.vw_Ind_ModelCheckLookup AS
SELECT t.model_id AS lookup_key, t.check_id AS check_id, t.model_id AS model_id, CONVERT(VARCHAR(19), t.checked_at, 120) AS checked_utc, t.source AS source, t.case_ref AS case_ref, t.operating_value AS operating_value, t.predicted AS predicted, t.measured AS measured, t.abs_error AS abs_error, t.within_range AS within_range, 'found' AS lookup_status
  FROM dbo.IndModelCheck t WHERE t.model_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_AgentDeploymentLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AgentDeploymentLookup;
GO
CREATE VIEW dbo.vw_Ind_AgentDeploymentLookup AS
SELECT t.agent_id AS lookup_key, t.agent_id AS agent_id, t.offering_id AS offering_id, t.team_id AS team_id, t.site_id AS site_id, t.intended_use AS intended_use, t.authority_stage AS authority_stage, t.model_name AS model_name, t.model_version AS model_version, t.config_version AS config_version, t.test_plan_ref AS test_plan_ref, t.status AS status, t.owner AS owner, CONVERT(VARCHAR(19), t.deployed_at, 120) AS deployed_utc, 'found' AS lookup_status
  FROM dbo.IndAgentDeployment t WHERE t.agent_id IS NOT NULL
UNION ALL
SELECT t.offering_id AS lookup_key, t.agent_id AS agent_id, t.offering_id AS offering_id, t.team_id AS team_id, t.site_id AS site_id, t.intended_use AS intended_use, t.authority_stage AS authority_stage, t.model_name AS model_name, t.model_version AS model_version, t.config_version AS config_version, t.test_plan_ref AS test_plan_ref, t.status AS status, t.owner AS owner, CONVERT(VARCHAR(19), t.deployed_at, 120) AS deployed_utc, 'found' AS lookup_status
  FROM dbo.IndAgentDeployment t WHERE t.offering_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_AgentChangeLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AgentChangeLookup;
GO
CREATE VIEW dbo.vw_Ind_AgentChangeLookup AS
SELECT t.change_id AS lookup_key, t.change_id AS change_id, t.agent_id AS agent_id, t.change_type AS change_type, t.from_version AS from_version, t.to_version AS to_version, t.description AS description, t.moc_id AS moc_id, t.changed_by AS changed_by, CONVERT(VARCHAR(19), t.changed_at, 120) AS changed_utc, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndAgentChange t WHERE t.change_id IS NOT NULL
UNION ALL
SELECT t.agent_id AS lookup_key, t.change_id AS change_id, t.agent_id AS agent_id, t.change_type AS change_type, t.from_version AS from_version, t.to_version AS to_version, t.description AS description, t.moc_id AS moc_id, t.changed_by AS changed_by, CONVERT(VARCHAR(19), t.changed_at, 120) AS changed_utc, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndAgentChange t WHERE t.agent_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ScenarioLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ScenarioLookup;
GO
CREATE VIEW dbo.vw_Ind_ScenarioLookup AS
SELECT t.offering_id AS lookup_key, t.scenario_id AS scenario_id, t.offering_id AS offering_id, t.title AS title, t.scenario_class AS scenario_class, t.coverage_tags AS coverage_tags, t.expected_outcome AS expected_outcome, t.runs AS runs, t.pass_rate AS pass_rate, t.uncertainty AS uncertainty, CONVERT(VARCHAR(19), t.last_run_at, 120) AS last_run_utc, t.simulator_ref AS simulator_ref, 'found' AS lookup_status
  FROM dbo.IndScenario t WHERE t.offering_id IS NOT NULL
UNION ALL
SELECT t.scenario_id AS lookup_key, t.scenario_id AS scenario_id, t.offering_id AS offering_id, t.title AS title, t.scenario_class AS scenario_class, t.coverage_tags AS coverage_tags, t.expected_outcome AS expected_outcome, t.runs AS runs, t.pass_rate AS pass_rate, t.uncertainty AS uncertainty, CONVERT(VARCHAR(19), t.last_run_at, 120) AS last_run_utc, t.simulator_ref AS simulator_ref, 'found' AS lookup_status
  FROM dbo.IndScenario t WHERE t.scenario_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ScenarioRunLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ScenarioRunLookup;
GO
CREATE VIEW dbo.vw_Ind_ScenarioRunLookup AS
SELECT t.request_id AS lookup_key, t.run_id AS run_id, t.request_id AS request_id, t.scenario_id AS scenario_id, t.agent_id AS agent_id, t.agent_version AS agent_version, t.run_kind AS run_kind, t.simulator_ref AS simulator_ref, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, CONVERT(VARCHAR(19), t.finished_at, 120) AS finished_utc, t.outcome AS outcome, t.score AS score, t.disposition AS disposition, t.evidence_ref AS evidence_ref, 'found' AS lookup_status
  FROM dbo.IndScenarioRun t WHERE t.request_id IS NOT NULL
UNION ALL
SELECT t.agent_id AS lookup_key, t.run_id AS run_id, t.request_id AS request_id, t.scenario_id AS scenario_id, t.agent_id AS agent_id, t.agent_version AS agent_version, t.run_kind AS run_kind, t.simulator_ref AS simulator_ref, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, CONVERT(VARCHAR(19), t.finished_at, 120) AS finished_utc, t.outcome AS outcome, t.score AS score, t.disposition AS disposition, t.evidence_ref AS evidence_ref, 'found' AS lookup_status
  FROM dbo.IndScenarioRun t WHERE t.agent_id IS NOT NULL
UNION ALL
SELECT t.scenario_id AS lookup_key, t.run_id AS run_id, t.request_id AS request_id, t.scenario_id AS scenario_id, t.agent_id AS agent_id, t.agent_version AS agent_version, t.run_kind AS run_kind, t.simulator_ref AS simulator_ref, CONVERT(VARCHAR(19), t.started_at, 120) AS started_utc, CONVERT(VARCHAR(19), t.finished_at, 120) AS finished_utc, t.outcome AS outcome, t.score AS score, t.disposition AS disposition, t.evidence_ref AS evidence_ref, 'found' AS lookup_status
  FROM dbo.IndScenarioRun t WHERE t.scenario_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_AgentTelemetryLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AgentTelemetryLookup;
GO
CREATE VIEW dbo.vw_Ind_AgentTelemetryLookup AS
SELECT t.agent_id AS lookup_key, t.agent_id AS agent_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, t.period_hours AS period_hours, t.decisions AS decisions, t.tool_calls AS tool_calls, t.tool_failures AS tool_failures, t.plan_cycles AS plan_cycles, t.reflection_cycles AS reflection_cycles, t.actions_released AS actions_released, t.actions_refused AS actions_refused, t.actions_rejected AS actions_rejected, t.outcomes_checked AS outcomes_checked, t.outcomes_as_expected AS outcomes_as_expected, t.median_latency_s AS median_latency_s, 'found' AS lookup_status
  FROM dbo.IndAgentTelemetry t WHERE t.agent_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_SupplierLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SupplierLookup;
GO
CREATE VIEW dbo.vw_Ind_SupplierLookup AS
SELECT t.supplier_id AS lookup_key, t.supplier_id AS supplier_id, t.name AS name, t.commodity AS commodity, t.status AS status, t.approved AS approved, t.single_source_items AS single_source_items, t.on_time_pct AS on_time_pct, t.quality_ppm AS quality_ppm, t.esg_rating AS esg_rating, CONVERT(VARCHAR(19), t.esg_updated_at, 120) AS esg_updated_utc, t.documents_status AS documents_status, CONVERT(VARCHAR(19), t.documents_expire_at, 120) AS documents_expire_utc, 'found' AS lookup_status
  FROM dbo.IndSupplier t WHERE t.supplier_id IS NOT NULL
UNION ALL
SELECT t.commodity AS lookup_key, t.supplier_id AS supplier_id, t.name AS name, t.commodity AS commodity, t.status AS status, t.approved AS approved, t.single_source_items AS single_source_items, t.on_time_pct AS on_time_pct, t.quality_ppm AS quality_ppm, t.esg_rating AS esg_rating, CONVERT(VARCHAR(19), t.esg_updated_at, 120) AS esg_updated_utc, t.documents_status AS documents_status, CONVERT(VARCHAR(19), t.documents_expire_at, 120) AS documents_expire_utc, 'found' AS lookup_status
  FROM dbo.IndSupplier t WHERE t.commodity IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_PurchaseOrderLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_PurchaseOrderLookup;
GO
CREATE VIEW dbo.vw_Ind_PurchaseOrderLookup AS
SELECT t.po_id AS lookup_key, t.po_id AS po_id, t.line_no AS line_no, t.supplier_id AS supplier_id, t.item_id AS item_id, t.item_revision AS item_revision, t.qty AS qty, t.unit AS unit, t.unit_price AS unit_price, t.currency AS currency, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.confirmed_at, 120) AS confirmed_utc, t.status AS status, t.received_qty AS received_qty, t.buyer AS buyer, 'found' AS lookup_status
  FROM dbo.IndPurchaseOrder t WHERE t.po_id IS NOT NULL
UNION ALL
SELECT t.supplier_id AS lookup_key, t.po_id AS po_id, t.line_no AS line_no, t.supplier_id AS supplier_id, t.item_id AS item_id, t.item_revision AS item_revision, t.qty AS qty, t.unit AS unit, t.unit_price AS unit_price, t.currency AS currency, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.confirmed_at, 120) AS confirmed_utc, t.status AS status, t.received_qty AS received_qty, t.buyer AS buyer, 'found' AS lookup_status
  FROM dbo.IndPurchaseOrder t WHERE t.supplier_id IS NOT NULL
UNION ALL
SELECT t.item_id AS lookup_key, t.po_id AS po_id, t.line_no AS line_no, t.supplier_id AS supplier_id, t.item_id AS item_id, t.item_revision AS item_revision, t.qty AS qty, t.unit AS unit, t.unit_price AS unit_price, t.currency AS currency, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.confirmed_at, 120) AS confirmed_utc, t.status AS status, t.received_qty AS received_qty, t.buyer AS buyer, 'found' AS lookup_status
  FROM dbo.IndPurchaseOrder t WHERE t.item_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ReceiptLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ReceiptLookup;
GO
CREATE VIEW dbo.vw_Ind_ReceiptLookup AS
SELECT t.receipt_id AS lookup_key, t.receipt_id AS receipt_id, t.po_id AS po_id, t.line_no AS line_no, t.dock AS dock, CONVERT(VARCHAR(19), t.slot_start_at, 120) AS slot_start_utc, CONVERT(VARCHAR(19), t.delivered_at, 120) AS delivered_utc, t.qty AS qty, t.qty_damaged AS qty_damaged, t.unit AS unit, t.inspection_status AS inspection_status, t.note AS note, 'found' AS lookup_status
  FROM dbo.IndReceipt t WHERE t.receipt_id IS NOT NULL
UNION ALL
SELECT t.po_id AS lookup_key, t.receipt_id AS receipt_id, t.po_id AS po_id, t.line_no AS line_no, t.dock AS dock, CONVERT(VARCHAR(19), t.slot_start_at, 120) AS slot_start_utc, CONVERT(VARCHAR(19), t.delivered_at, 120) AS delivered_utc, t.qty AS qty, t.qty_damaged AS qty_damaged, t.unit AS unit, t.inspection_status AS inspection_status, t.note AS note, 'found' AS lookup_status
  FROM dbo.IndReceipt t WHERE t.po_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_InvoiceLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_InvoiceLookup;
GO
CREATE VIEW dbo.vw_Ind_InvoiceLookup AS
SELECT t.invoice_id AS lookup_key, t.invoice_id AS invoice_id, t.line_no AS line_no, t.invoice_type AS invoice_type, t.supplier_id AS supplier_id, t.po_id AS po_id, t.po_line AS po_line, t.shipment_id AS shipment_id, t.qty AS qty, t.unit_price AS unit_price, t.amount AS amount, t.currency AS currency, CONVERT(VARCHAR(19), t.received_at, 120) AS received_utc, t.match_status AS match_status, t.variance_amount AS variance_amount, t.variance_reason AS variance_reason, 'found' AS lookup_status
  FROM dbo.IndInvoice t WHERE t.invoice_id IS NOT NULL
UNION ALL
SELECT t.po_id AS lookup_key, t.invoice_id AS invoice_id, t.line_no AS line_no, t.invoice_type AS invoice_type, t.supplier_id AS supplier_id, t.po_id AS po_id, t.po_line AS po_line, t.shipment_id AS shipment_id, t.qty AS qty, t.unit_price AS unit_price, t.amount AS amount, t.currency AS currency, CONVERT(VARCHAR(19), t.received_at, 120) AS received_utc, t.match_status AS match_status, t.variance_amount AS variance_amount, t.variance_reason AS variance_reason, 'found' AS lookup_status
  FROM dbo.IndInvoice t WHERE t.po_id IS NOT NULL
UNION ALL
SELECT t.shipment_id AS lookup_key, t.invoice_id AS invoice_id, t.line_no AS line_no, t.invoice_type AS invoice_type, t.supplier_id AS supplier_id, t.po_id AS po_id, t.po_line AS po_line, t.shipment_id AS shipment_id, t.qty AS qty, t.unit_price AS unit_price, t.amount AS amount, t.currency AS currency, CONVERT(VARCHAR(19), t.received_at, 120) AS received_utc, t.match_status AS match_status, t.variance_amount AS variance_amount, t.variance_reason AS variance_reason, 'found' AS lookup_status
  FROM dbo.IndInvoice t WHERE t.shipment_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_DemandandSupplyPlanLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DemandandSupplyPlanLookup;
GO
CREATE VIEW dbo.vw_Ind_DemandandSupplyPlanLookup AS
SELECT t.item_id AS lookup_key, t.plan_id AS plan_id, t.item_id AS item_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, t.demand_qty AS demand_qty, t.supply_qty AS supply_qty, t.capacity_qty AS capacity_qty, t.unit AS unit, t.plan_version AS plan_version, t.source AS source, 'found' AS lookup_status
  FROM dbo.IndDemandPlan t WHERE t.item_id IS NOT NULL
UNION ALL
SELECT t.plan_id AS lookup_key, t.plan_id AS plan_id, t.item_id AS item_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, t.demand_qty AS demand_qty, t.supply_qty AS supply_qty, t.capacity_qty AS capacity_qty, t.unit AS unit, t.plan_version AS plan_version, t.source AS source, 'found' AS lookup_status
  FROM dbo.IndDemandPlan t WHERE t.plan_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_SupplierCapacityLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SupplierCapacityLookup;
GO
CREATE VIEW dbo.vw_Ind_SupplierCapacityLookup AS
SELECT t.supplier_id AS lookup_key, t.supplier_id AS supplier_id, t.item_id AS item_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, t.forecast_shared AS forecast_shared, t.forecast_new AS forecast_new, t.capacity_confirmed AS capacity_confirmed, t.unit AS unit, CONVERT(VARCHAR(19), t.confirmed_at, 120) AS confirmed_utc, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndSupplierCapacity t WHERE t.supplier_id IS NOT NULL
UNION ALL
SELECT t.item_id AS lookup_key, t.supplier_id AS supplier_id, t.item_id AS item_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, t.forecast_shared AS forecast_shared, t.forecast_new AS forecast_new, t.capacity_confirmed AS capacity_confirmed, t.unit AS unit, CONVERT(VARCHAR(19), t.confirmed_at, 120) AS confirmed_utc, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndSupplierCapacity t WHERE t.item_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ContractLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ContractLookup;
GO
CREATE VIEW dbo.vw_Ind_ContractLookup AS
SELECT t.contract_id AS lookup_key, t.contract_id AS contract_id, t.supplier_id AS supplier_id, t.title AS title, t.obligation AS obligation, t.clause_ref AS clause_ref, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.renewal_at, 120) AS renewal_utc, t.notice_days AS notice_days, t.status AS status, t.owner AS owner, 'found' AS lookup_status
  FROM dbo.IndContract t WHERE t.contract_id IS NOT NULL
UNION ALL
SELECT t.supplier_id AS lookup_key, t.contract_id AS contract_id, t.supplier_id AS supplier_id, t.title AS title, t.obligation AS obligation, t.clause_ref AS clause_ref, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, CONVERT(VARCHAR(19), t.renewal_at, 120) AS renewal_utc, t.notice_days AS notice_days, t.status AS status, t.owner AS owner, 'found' AS lookup_status
  FROM dbo.IndContract t WHERE t.supplier_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_OrderRequestLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_OrderRequestLookup;
GO
CREATE VIEW dbo.vw_Ind_OrderRequestLookup AS
SELECT t.intake_id AS lookup_key, t.intake_id AS intake_id, t.channel AS channel, CONVERT(VARCHAR(19), t.received_at, 120) AS received_utc, t.sender AS sender, t.document_ref AS document_ref, t.customer_id AS customer_id, t.item_id AS item_id, t.qty AS qty, t.unit AS unit, CONVERT(VARCHAR(19), t.requested_date_at, 120) AS requested_date_utc, t.delivery_site AS delivery_site, t.missing_fields AS missing_fields, t.field_sources AS field_sources, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndOrderRequest t WHERE t.intake_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_ShipmentLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ShipmentLookup;
GO
CREATE VIEW dbo.vw_Ind_ShipmentLookup AS
SELECT t.shipment_id AS lookup_key, t.shipment_id AS shipment_id, t.origin AS origin, t.destination AS destination, t.lane AS lane, t.mode AS mode, t.carrier_id AS carrier_id, t.weight_t AS weight_t, CONVERT(VARCHAR(19), t.ready_at, 120) AS ready_utc, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.status AS status, t.agreed_rate AS agreed_rate, t.currency AS currency, 'found' AS lookup_status
  FROM dbo.IndShipment t WHERE t.shipment_id IS NOT NULL
UNION ALL
SELECT t.destination AS lookup_key, t.shipment_id AS shipment_id, t.origin AS origin, t.destination AS destination, t.lane AS lane, t.mode AS mode, t.carrier_id AS carrier_id, t.weight_t AS weight_t, CONVERT(VARCHAR(19), t.ready_at, 120) AS ready_utc, CONVERT(VARCHAR(19), t.due_at, 120) AS due_utc, t.status AS status, t.agreed_rate AS agreed_rate, t.currency AS currency, 'found' AS lookup_status
  FROM dbo.IndShipment t WHERE t.destination IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_CarrierRateLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_CarrierRateLookup;
GO
CREATE VIEW dbo.vw_Ind_CarrierRateLookup AS
SELECT t.lane AS lookup_key, t.carrier_id AS carrier_id, t.lane AS lane, t.mode AS mode, t.rate_per_t AS rate_per_t, t.min_charge AS min_charge, t.currency AS currency, CONVERT(VARCHAR(19), t.rate_valid_to, 120) AS rate_valid_to_utc, t.on_time_pct AS on_time_pct, 'found' AS lookup_status
  FROM dbo.IndCarrierRate t WHERE t.lane IS NOT NULL
UNION ALL
SELECT t.carrier_id AS lookup_key, t.carrier_id AS carrier_id, t.lane AS lane, t.mode AS mode, t.rate_per_t AS rate_per_t, t.min_charge AS min_charge, t.currency AS currency, CONVERT(VARCHAR(19), t.rate_valid_to, 120) AS rate_valid_to_utc, t.on_time_pct AS on_time_pct, 'found' AS lookup_status
  FROM dbo.IndCarrierRate t WHERE t.carrier_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_NetworkScenarioLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_NetworkScenarioLookup;
GO
CREATE VIEW dbo.vw_Ind_NetworkScenarioLookup AS
SELECT t.scenario_id AS lookup_key, t.scenario_id AS scenario_id, t.review_id AS review_id, t.title AS title, t.change_summary AS change_summary, t.total_cost AS total_cost, t.currency AS currency, t.service_level_pct AS service_level_pct, t.lead_time_days AS lead_time_days, t.risk_score AS risk_score, t.source AS source, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc, 'found' AS lookup_status
  FROM dbo.IndNetworkScenario t WHERE t.scenario_id IS NOT NULL
UNION ALL
SELECT t.review_id AS lookup_key, t.scenario_id AS scenario_id, t.review_id AS review_id, t.title AS title, t.change_summary AS change_summary, t.total_cost AS total_cost, t.currency AS currency, t.service_level_pct AS service_level_pct, t.lead_time_days AS lead_time_days, t.risk_score AS risk_score, t.source AS source, CONVERT(VARCHAR(19), t.created_at, 120) AS created_utc, 'found' AS lookup_status
  FROM dbo.IndNetworkScenario t WHERE t.review_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_OptionStudyLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_OptionStudyLookup;
GO
CREATE VIEW dbo.vw_Ind_OptionStudyLookup AS
SELECT t.study_id AS lookup_key, t.study_id AS study_id, t.option_id AS option_id, t.criterion AS criterion, t.decision AS decision, t.weight AS weight, t.score AS score, t.direction AS direction, t.hard_constraint AS hard_constraint, t.constraint_met AS constraint_met, t.source AS source, CONVERT(VARCHAR(19), t.updated_at, 120) AS updated_utc, 'found' AS lookup_status
  FROM dbo.IndOptionStudy t WHERE t.study_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_RecordMatchLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_RecordMatchLookup;
GO
CREATE VIEW dbo.vw_Ind_RecordMatchLookup AS
SELECT t.run_id AS lookup_key, t.match_id AS match_id, t.run_id AS run_id, t.entity AS entity, t.key_value AS key_value, t.system_a AS system_a, t.value_a AS value_a, t.system_b AS system_b, t.value_b AS value_b, t.mismatch_class AS mismatch_class, t.proposed_fix AS proposed_fix, t.rows_affected AS rows_affected, CONVERT(VARCHAR(19), t.checked_at, 120) AS checked_utc, 'found' AS lookup_status
  FROM dbo.IndRecordMatch t WHERE t.run_id IS NOT NULL
UNION ALL
SELECT t.key_value AS lookup_key, t.match_id AS match_id, t.run_id AS run_id, t.entity AS entity, t.key_value AS key_value, t.system_a AS system_a, t.value_a AS value_a, t.system_b AS system_b, t.value_b AS value_b, t.mismatch_class AS mismatch_class, t.proposed_fix AS proposed_fix, t.rows_affected AS rows_affected, CONVERT(VARCHAR(19), t.checked_at, 120) AS checked_utc, 'found' AS lookup_status
  FROM dbo.IndRecordMatch t WHERE t.key_value IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_CustomerShipmentLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_CustomerShipmentLookup;
GO
CREATE VIEW dbo.vw_Ind_CustomerShipmentLookup AS
SELECT t.lot_id AS lookup_key, t.cship_id AS cship_id, t.customer_id AS customer_id, t.lot_id AS lot_id, t.sales_order AS sales_order, CONVERT(VARCHAR(19), t.shipped_at, 120) AS shipped_utc, t.qty AS qty, t.unit AS unit, t.notice_hours AS notice_hours, t.customer_contact AS customer_contact, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndCustomerShipment t WHERE t.lot_id IS NOT NULL
UNION ALL
SELECT t.cship_id AS lookup_key, t.cship_id AS cship_id, t.customer_id AS customer_id, t.lot_id AS lot_id, t.sales_order AS sales_order, CONVERT(VARCHAR(19), t.shipped_at, 120) AS shipped_utc, t.qty AS qty, t.unit AS unit, t.notice_hours AS notice_hours, t.customer_contact AS customer_contact, t.status AS status, 'found' AS lookup_status
  FROM dbo.IndCustomerShipment t WHERE t.cship_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_AlertOutcomeLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_AlertOutcomeLookup;
GO
CREATE VIEW dbo.vw_Ind_AlertOutcomeLookup AS
SELECT d.asset_id AS lookup_key, t.alert_id AS alert_id, t.work_order_id AS work_order_id, t.asset_id AS asset_id, t.asset_class AS asset_class, t.detection_source AS detection_source, t.alert_type AS alert_type, CONVERT(VARCHAR(19), t.alerted_at, 120) AS alerted_utc, t.diagnosed_mode AS diagnosed_mode, t.confirmed_mode AS confirmed_mode, t.outcome AS outcome, t.label_source AS label_source, t.findings AS findings, CONVERT(VARCHAR(19), t.closed_at, 120) AS closed_utc, CONVERT(VARCHAR(19), t.labelled_at, 120) AS labelled_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndAlertOutcome t ON t.asset_id = d.asset_id
UNION ALL
SELECT t.work_order_id AS lookup_key, t.alert_id AS alert_id, t.work_order_id AS work_order_id, t.asset_id AS asset_id, t.asset_class AS asset_class, t.detection_source AS detection_source, t.alert_type AS alert_type, CONVERT(VARCHAR(19), t.alerted_at, 120) AS alerted_utc, t.diagnosed_mode AS diagnosed_mode, t.confirmed_mode AS confirmed_mode, t.outcome AS outcome, t.label_source AS label_source, t.findings AS findings, CONVERT(VARCHAR(19), t.closed_at, 120) AS closed_utc, CONVERT(VARCHAR(19), t.labelled_at, 120) AS labelled_utc, 'found' AS lookup_status
  FROM dbo.IndAlertOutcome t WHERE t.work_order_id IS NOT NULL
UNION ALL
SELECT t.asset_class AS lookup_key, t.alert_id AS alert_id, t.work_order_id AS work_order_id, t.asset_id AS asset_id, t.asset_class AS asset_class, t.detection_source AS detection_source, t.alert_type AS alert_type, CONVERT(VARCHAR(19), t.alerted_at, 120) AS alerted_utc, t.diagnosed_mode AS diagnosed_mode, t.confirmed_mode AS confirmed_mode, t.outcome AS outcome, t.label_source AS label_source, t.findings AS findings, CONVERT(VARCHAR(19), t.closed_at, 120) AS closed_utc, CONVERT(VARCHAR(19), t.labelled_at, 120) AS labelled_utc, 'found' AS lookup_status
  FROM dbo.IndAlertOutcome t WHERE t.asset_class IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_PatternCheckLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_PatternCheckLookup;
GO
CREATE VIEW dbo.vw_Ind_PatternCheckLookup AS
SELECT t.subject_id AS lookup_key, t.check_id, t.subject_id, t.check_type, t.group_key, t.observed, t.base_rate, t.result, t.detail, t.sources, CONVERT(VARCHAR(19), t.window_start, 120) AS window_start_utc, CONVERT(VARCHAR(19), t.window_end, 120) AS window_end_utc, CONVERT(VARCHAR(19), t.calculated_at, 120) AS calculated_utc, 'found' AS lookup_status FROM dbo.IndPatternCheck t
UNION ALL
SELECT a.asset_id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'no records' FROM dbo.IndAsset a
  WHERE NOT EXISTS (SELECT 1 FROM dbo.IndPatternCheck p WHERE p.subject_id = a.asset_id);
GO
IF OBJECT_ID('dbo.vw_Ind_DowntimeRankingLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DowntimeRankingLookup;
GO
CREATE VIEW dbo.vw_Ind_DowntimeRankingLookup AS
SELECT x.line_id AS lookup_key, x.line_id, CONVERT(VARCHAR(19), x.shift_start, 120) AS shift_start_utc, x.reason_code, x.reason, x.planned, x.stops, x.stop_minutes,
       CASE WHEN x.rankable = 1 THEN RANK() OVER (PARTITION BY x.line_id, x.shift_start, x.rankable ORDER BY x.stop_minutes DESC) END AS rank_by_minutes,
       CASE WHEN x.rankable = 1 THEN RANK() OVER (PARTITION BY x.line_id, x.shift_start, x.rankable ORDER BY x.stops DESC) END AS rank_by_stops,
       CASE WHEN x.planned = 1 THEN NULL ELSE CAST(100.0 * x.stop_minutes / NULLIF(SUM(CASE WHEN x.planned = 1 THEN 0 ELSE x.stop_minutes END)
            OVER (PARTITION BY x.line_id, x.shift_start), 0) AS DECIMAL(9,1)) END AS share_of_unplanned_minutes_pct,
       'found' AS lookup_status
  FROM (SELECT g.line_id, g.shift_start, g.reason_code, g.reason, g.planned, g.stops, g.stop_minutes,
               CASE WHEN g.reason_code = '(uncoded)' OR g.category = 'Other' OR g.planned = 1 THEN 0 ELSE 1 END AS rankable
          FROM (SELECT t.line_id, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', t.started_at) / 8) * 8, CAST('20000101' AS DATETIME2)) AS shift_start, COALESCE(t.reason_code, '(uncoded)') AS reason_code,
                       COALESCE(rc.description, 'No reason code') AS reason, COALESCE(rc.category, '') AS category, COALESCE(rc.planned, 0) AS planned,
                       COUNT(*) AS stops, SUM(t.duration_min) AS stop_minutes
                  FROM dbo.IndDowntime t LEFT JOIN dbo.IndReasonCode rc ON rc.reason_code = t.reason_code
                 WHERE t.started_at >= DATEADD(DAY, -7, SYSUTCDATETIME())
                 GROUP BY t.line_id, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', t.started_at) / 8) * 8, CAST('20000101' AS DATETIME2)), COALESCE(t.reason_code, '(uncoded)'), COALESCE(rc.description, 'No reason code'),
                          COALESCE(rc.category, ''), COALESCE(rc.planned, 0)) g) x
UNION ALL
SELECT l.line_id, l.line_id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'no records' FROM dbo.IndLine l
  WHERE NOT EXISTS (SELECT 1 FROM dbo.IndDowntime d WHERE d.line_id = l.line_id AND d.started_at >= DATEADD(DAY, -7, SYSUTCDATETIME()));
GO
IF OBJECT_ID('dbo.vw_Ind_BadActorRankingLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_BadActorRankingLookup;
GO
CREATE VIEW dbo.vw_Ind_BadActorRankingLookup AS
SELECT a.site_id AS lookup_key, a.asset_id, a.asset_class, f.failures, f.downtime_hours, f.repair_cost,
       CAST(f.downtime_hours / NULLIF(f.failures, 0) AS DECIMAL(9,1)) AS mttr_hours,
       CASE WHEN f.failures IS NOT NULL THEN RANK() OVER (PARTITION BY a.site_id, CASE WHEN f.failures IS NULL THEN 1 ELSE 0 END ORDER BY f.downtime_hours DESC) END AS rank_by_downtime,
       CASE WHEN f.failures IS NOT NULL THEN RANK() OVER (PARTITION BY a.site_id, CASE WHEN f.failures IS NULL THEN 1 ELSE 0 END ORDER BY f.failures DESC) END AS rank_by_failures,
       CASE WHEN f.failures IS NOT NULL THEN RANK() OVER (PARTITION BY a.site_id, CASE WHEN f.failures IS NULL THEN 1 ELSE 0 END ORDER BY f.repair_cost DESC) END AS rank_by_cost,
       tc.cause AS top_cause, tc.n AS top_cause_count,
       CASE WHEN f.failures IS NULL THEN 'No failure history (unreported)' ELSE 'Reported' END AS history_status,
       CONVERT(VARCHAR(19), DATEADD(DAY, -730, SYSUTCDATETIME()), 120) AS window_start_utc, 'found' AS lookup_status
  FROM dbo.IndAsset a
  LEFT JOIN (SELECT asset_id, COUNT(*) AS failures, SUM(downtime_hours) AS downtime_hours, SUM(repair_cost) AS repair_cost
               FROM dbo.IndFailure WHERE failed_at >= DATEADD(DAY, -730, SYSUTCDATETIME()) GROUP BY asset_id) f ON f.asset_id = a.asset_id
  OUTER APPLY (SELECT TOP 1 x.cause, COUNT(*) AS n FROM dbo.IndFailure x
                WHERE x.asset_id = a.asset_id AND x.failed_at >= DATEADD(DAY, -730, SYSUTCDATETIME()) GROUP BY x.cause ORDER BY COUNT(*) DESC, x.cause) tc
 WHERE a.asset_class <> 'Process unit';
GO
IF OBJECT_ID('dbo.vw_Ind_SiblingRepairNotesLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SiblingRepairNotesLookup;
GO
CREATE VIEW dbo.vw_Ind_SiblingRepairNotesLookup AS
SELECT ma.asset_id AS lookup_key, w.asset_id AS source_asset_id, CASE WHEN w.asset_id = ma.asset_id THEN 'This asset' ELSE 'Same model' END AS relation, mw.make, mw.model, w.work_order_id, CONVERT(VARCHAR(19), w.actual_finish, 120) AS closed_utc, w.failure_code, CAST(w.description AS NVARCHAR(400)) AS close_out_text,
       CASE WHEN EXISTS (SELECT 1 FROM dbo.IndWorkOrder w2 JOIN dbo.IndAssetModel m2 ON m2.asset_id = w2.asset_id
                          WHERE CAST(w2.description AS NVARCHAR(400)) = CAST(w.description AS NVARCHAR(400)) AND m2.make <> mw.make)
            THEN 'Same text on another make: template, not evidence' ELSE '' END AS template_flag, 'found' AS lookup_status
  FROM dbo.IndAssetModel ma JOIN dbo.IndAssetModel mw ON mw.model = ma.model
  JOIN dbo.IndWorkOrder w ON w.asset_id = mw.asset_id AND w.status IN ('Closed', 'Completed')
UNION ALL
SELECT a.asset_id, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'no records' FROM dbo.IndAsset a
  WHERE NOT EXISTS (SELECT 1 FROM dbo.IndAssetModel ma JOIN dbo.IndAssetModel mw ON mw.model = ma.model
                    JOIN dbo.IndWorkOrder w ON w.asset_id = mw.asset_id AND w.status IN ('Closed', 'Completed') WHERE ma.asset_id = a.asset_id);
GO
IF OBJECT_ID('dbo.vw_Ind_ApprovedNormalizationLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ApprovedNormalizationLookup;
GO
CREATE VIEW dbo.vw_Ind_ApprovedNormalizationLookup AS
SELECT t.entity AS lookup_key, t.rule_id, t.entity, t.mismatch_class, t.rule_text, t.example_from, t.example_to, t.status, t.approved_by, CONVERT(VARCHAR(19), t.approved_at, 120) AS approved_utc, 'found' AS lookup_status FROM dbo.IndNormalization t
UNION ALL
SELECT DISTINCT r.entity, NULL, r.entity, NULL, NULL, NULL, NULL, NULL, NULL, NULL, 'no records' FROM dbo.IndRecordMatch r
  WHERE NOT EXISTS (SELECT 1 FROM dbo.IndNormalization n WHERE n.entity = r.entity);
GO
IF OBJECT_ID('dbo.vw_Ind_SourceFreshnessLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_SourceFreshnessLookup;
GO
CREATE VIEW dbo.vw_Ind_SourceFreshnessLookup AS
SELECT t.site_id AS lookup_key, t.source_id, t.system_name, t.data_kind, t.expected_every_min, CONVERT(VARCHAR(19), t.last_arrived_at, 120) AS last_arrived_utc,
       DATEDIFF(MINUTE, t.last_arrived_at, SYSUTCDATETIME()) AS age_minutes, t.last_rows,
       CASE WHEN t.last_arrived_at IS NULL THEN 'Missing'
            WHEN t.expected_every_min IS NULL OR t.expected_every_min <= 0 THEN 'Unknown'
            WHEN DATEDIFF(MINUTE, t.last_arrived_at, SYSUTCDATETIME()) > 2 * t.expected_every_min THEN 'Missing'
            WHEN DATEDIFF(MINUTE, t.last_arrived_at, SYSUTCDATETIME()) > t.expected_every_min THEN 'Late'
            WHEN DATEDIFF(MINUTE, t.last_arrived_at, SYSUTCDATETIME()) <= t.expected_every_min THEN 'Current'
            ELSE 'Unknown' END AS status,
       'found' AS lookup_status
  FROM dbo.IndSourceFeed t;
GO
IF OBJECT_ID('dbo.vw_Ind_NonconformanceHistoryLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_NonconformanceHistoryLookup;
GO
CREATE VIEW dbo.vw_Ind_NonconformanceHistoryLookup AS
SELECT n.lot_id AS lookup_key, n.nc_id, n.lot_id, po.material_id, n.description, n.status, n.capa_id, n.root_cause, CONVERT(VARCHAR(19), n.opened_at, 120) AS opened_utc, 'found' AS lookup_status FROM dbo.IndNonconformance n OUTER APPLY (SELECT TOP 1 q.order_id FROM dbo.IndQualityResult q WHERE q.lot_id = n.lot_id ORDER BY q.inspected_at) q
  LEFT JOIN dbo.IndProductionOrder po ON po.order_id = q.order_id
UNION ALL
SELECT po.material_id, n.nc_id, n.lot_id, po.material_id, n.description, n.status, n.capa_id, n.root_cause, CONVERT(VARCHAR(19), n.opened_at, 120) AS opened_utc, 'found' FROM dbo.IndNonconformance n OUTER APPLY (SELECT TOP 1 q.order_id FROM dbo.IndQualityResult q WHERE q.lot_id = n.lot_id ORDER BY q.inspected_at) q
  LEFT JOIN dbo.IndProductionOrder po ON po.order_id = q.order_id WHERE po.material_id IS NOT NULL
UNION ALL
SELECT m.material_id, NULL, NULL, m.material_id, NULL, NULL, NULL, NULL, NULL, 'no records' FROM dbo.IndMaterialMaster m
  WHERE NOT EXISTS (SELECT 1 FROM dbo.IndNonconformance n JOIN dbo.IndQualityResult q ON q.lot_id = n.lot_id
                    JOIN dbo.IndProductionOrder po ON po.order_id = q.order_id WHERE po.material_id = m.material_id);
GO
IF OBJECT_ID('dbo.vw_Ind_BoilerAuditLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_BoilerAuditLookup;
GO
CREATE VIEW dbo.vw_Ind_BoilerAuditLookup AS
SELECT d.asset_id AS lookup_key, t.audit_id AS audit_id, t.asset_id AS asset_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, CONVERT(VARCHAR(19), t.period_end, 120) AS period_end_utc, CONVERT(VARCHAR(19), t.baseline_start, 120) AS baseline_start_utc, CONVERT(VARCHAR(19), t.baseline_end, 120) AS baseline_end_utc, t.efficiency_pct AS efficiency_pct, t.baseline_efficiency_pct AS baseline_efficiency_pct, t.excess_gas_mscf AS excess_gas_mscf, t.excess_mmbtu AS excess_mmbtu, t.uncertainty_mmbtu AS uncertainty_mmbtu, t.excess_cost AS excess_cost, t.currency AS currency, t.excess_co2_t AS excess_co2_t, t.comparable_hours AS comparable_hours, t.excluded_hours AS excluded_hours, t.annual_hours AS annual_hours, t.annual_cost AS annual_cost, t.annual_co2_t AS annual_co2_t, t.gas_price AS gas_price, t.hhv_btu_scf AS hhv_btu_scf, t.co2_t_per_mmbtu AS co2_t_per_mmbtu, t.method_ref AS method_ref, CONVERT(VARCHAR(19), t.calculated_at, 120) AS calculated_utc,
       CASE WHEN t.asset_id IS NULL THEN 'no records' ELSE 'found' END AS lookup_status
  FROM dbo.IndAsset d LEFT JOIN dbo.IndBoilerAudit t ON t.asset_id = d.asset_id
UNION ALL
SELECT t.audit_id AS lookup_key, t.audit_id AS audit_id, t.asset_id AS asset_id, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, CONVERT(VARCHAR(19), t.period_end, 120) AS period_end_utc, CONVERT(VARCHAR(19), t.baseline_start, 120) AS baseline_start_utc, CONVERT(VARCHAR(19), t.baseline_end, 120) AS baseline_end_utc, t.efficiency_pct AS efficiency_pct, t.baseline_efficiency_pct AS baseline_efficiency_pct, t.excess_gas_mscf AS excess_gas_mscf, t.excess_mmbtu AS excess_mmbtu, t.uncertainty_mmbtu AS uncertainty_mmbtu, t.excess_cost AS excess_cost, t.currency AS currency, t.excess_co2_t AS excess_co2_t, t.comparable_hours AS comparable_hours, t.excluded_hours AS excluded_hours, t.annual_hours AS annual_hours, t.annual_cost AS annual_cost, t.annual_co2_t AS annual_co2_t, t.gas_price AS gas_price, t.hhv_btu_scf AS hhv_btu_scf, t.co2_t_per_mmbtu AS co2_t_per_mmbtu, t.method_ref AS method_ref, CONVERT(VARCHAR(19), t.calculated_at, 120) AS calculated_utc, 'found' AS lookup_status
  FROM dbo.IndBoilerAudit t WHERE t.audit_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_BoilerAuditFindingLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_BoilerAuditFindingLookup;
GO
CREATE VIEW dbo.vw_Ind_BoilerAuditFindingLookup AS
SELECT t.audit_id AS lookup_key, t.finding_id AS finding_id, t.audit_id AS audit_id, t.asset_id AS asset_id, t.finding_kind AS finding_kind, t.subject AS subject, t.status AS status, CONVERT(VARCHAR(19), t.period_start, 120) AS period_start_utc, CONVERT(VARCHAR(19), t.period_end, 120) AS period_end_utc, t.excess_mmbtu AS excess_mmbtu, t.annual_cost AS annual_cost, t.evidence AS evidence, t.instrument AS instrument, t.check_action AS check_action, t.alternatives AS alternatives, t.overlaps_with AS overlaps_with, t.priority AS priority, t.source_ref AS source_ref, CONVERT(VARCHAR(19), t.calculated_at, 120) AS calculated_utc, 'found' AS lookup_status
  FROM dbo.IndBoilerAuditFinding t WHERE t.audit_id IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_DrawingChecklistLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DrawingChecklistLookup;
GO
CREATE VIEW dbo.vw_Ind_DrawingChecklistLookup AS
SELECT t.asset_class AS lookup_key, t.checklist_id AS checklist_id, t.item_key AS item_key, t.asset_class AS asset_class, t.item AS item, t.look_for AS look_for, t.not_shown_when AS not_shown_when, t.unclear_when AS unclear_when, t.addresses_loss AS addresses_loss, t.item_order AS item_order, t.version AS version, 'found' AS lookup_status
  FROM dbo.IndDrawingChecklist t WHERE t.asset_class IS NOT NULL;
GO
IF OBJECT_ID('dbo.vw_Ind_DrawingElementLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_DrawingElementLookup;
GO
CREATE VIEW dbo.vw_Ind_DrawingElementLookup AS
SELECT t.document_id AS lookup_key, t.element_id AS element_id, t.document_id AS document_id, t.sheet AS sheet, t.element_type AS element_type, t.tag AS tag, t.description AS description, t.connects_from AS connects_from, t.connects_to AS connects_to, t.confidence AS confidence, t.model_id AS model_id, CONVERT(VARCHAR(19), t.extracted_at, 120) AS extracted_utc, 'found' AS lookup_status
  FROM dbo.IndDrawingElement t WHERE t.document_id IS NOT NULL;
GO

-- ---------------------------------------------------------------------------
-- Part 3  Event derivation triggers
-- Collector streams write events directly to dbo.IndEvent; these triggers add the events
-- that follow from changes in the context tables, so the rules live in one place.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.trg_IndTagValue_Limit','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndTagValue_Limit;
GO
CREATE TRIGGER dbo.trg_IndTagValue_Limit ON dbo.IndTagValue AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source, data_quality)
    SELECT 'LX-' + n.tag_id + '-' + CONVERT(VARCHAR(19), n.value_at, 126), COALESCE(n.value_at, SYSUTCDATETIME()), 'LIMIT_EXCURSION', g.asset_id, n.tag_id,
           CASE l.limit_type WHEN 'Trip' THEN 'Critical' WHEN 'Integrity' THEN 'High' ELSE 'Medium' END,
           n.tag_id + ' = ' + CONVERT(VARCHAR(40), n.value) + ' ' + COALESCE(g.unit, '') + ' outside ' + l.limit_type + ' limit '
           + COALESCE(CONVERT(VARCHAR(40), l.low_value), '-') + ' to ' + COALESCE(CONVERT(VARCHAR(40), l.high_value), '-') + ' (' + COALESCE(l.source, 'no source') + ')',
           'trg_IndTagValue_Limit', n.quality
      FROM inserted n
      JOIN dbo.IndTag g ON g.tag_id = n.tag_id
      JOIN dbo.IndOperatingLimit l ON l.tag_id = n.tag_id AND l.active = 1 AND l.limit_type IN ('Operating', 'Integrity', 'Trip')
      LEFT JOIN deleted o ON o.tag_id = n.tag_id
     WHERE (n.value < l.low_value OR n.value > l.high_value)
       AND (o.tag_id IS NULL OR (o.value BETWEEN COALESCE(l.low_value, o.value) AND COALESCE(l.high_value, o.value)))
       AND NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'LX-' + n.tag_id + '-' + CONVERT(VARCHAR(19), n.value_at, 126));
END;
GO
IF OBJECT_ID('dbo.trg_IndDowntime_Uncoded','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndDowntime_Uncoded;
GO
CREATE TRIGGER dbo.trg_IndDowntime_Uncoded ON dbo.IndDowntime AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'SU-' + n.stop_id, n.ended_at, 'STOP_UNCODED', n.asset_id, n.stop_id, 'Low',
           'Stop ' + n.stop_id + ' on line ' + COALESCE(n.line_id, '?') + ', ' + CONVERT(VARCHAR(20), n.duration_min) + ' min, state '
           + COALESCE(n.machine_state, '?') + ', note: ' + COALESCE(n.operator_note, '(none)'), 'trg_IndDowntime_Uncoded'
      FROM inserted n
     WHERE n.ended_at IS NOT NULL AND NULLIF(n.reason_code, '') IS NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'SU-' + n.stop_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndSPCSample_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndSPCSample_New;
GO
CREATE TRIGGER dbo.trg_IndSPCSample_New ON dbo.IndSPCSample AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'SP-' + n.sample_id, n.sampled_at, 'SPC_SAMPLE', NULL, n.characteristic_id, 'Low',
           'Sample ' + n.sample_id + ' on ' + n.characteristic_id + ' = ' + CONVERT(VARCHAR(40), n.value) + COALESCE(' (lot ' + n.lot_id + ')', ''), 'trg_IndSPCSample_New'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'SP-' + n.sample_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndCondition_Alert','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndCondition_Alert;
GO
CREATE TRIGGER dbo.trg_IndCondition_Alert ON dbo.IndCondition AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'CA-' + n.reading_id, n.measured_at, 'CONDITION_ALERT', n.asset_id, n.reading_id,
           CASE WHEN n.value >= n.danger_level THEN 'High' ELSE 'Medium' END,
           n.measurement + ' on ' + n.asset_id + ' = ' + CONVERT(VARCHAR(40), n.value) + ' ' + COALESCE(n.unit, '') + ' (alert ' + CONVERT(VARCHAR(40), n.alert_level)
           + ', danger ' + COALESCE(CONVERT(VARCHAR(40), n.danger_level), '-') + ')', 'trg_IndCondition_Alert'
      FROM inserted n
     WHERE n.value >= n.alert_level AND NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'CA-' + n.reading_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndNotification_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndNotification_New;
GO
CREATE TRIGGER dbo.trg_IndNotification_New ON dbo.IndNotification AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'NN-' + n.notification_id, COALESCE(n.reported_at, SYSUTCDATETIME()), 'NOTIFICATION_NEW', n.asset_id, n.notification_id, n.priority,
           'Request ' + n.notification_id + ' on ' + COALESCE(n.asset_id, '?') + ' by ' + COALESCE(n.reported_by, '?') + ': ' + COALESCE(LEFT(n.description, 300), ''), 'trg_IndNotification_New'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'NN-' + n.notification_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndImageReading_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndImageReading_New;
GO
CREATE TRIGGER dbo.trg_IndImageReading_New ON dbo.IndImageReading AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'IR-' + n.reading_id, COALESCE(n.read_at, SYSUTCDATETIME()), 'IMAGE_READING', n.asset_id, n.reading_id, 'Low',
           'Photo reading ' + n.reading_id + ' on ' + COALESCE(n.asset_id, '?') + ' (' + COALESCE(n.checkpoint_name, n.reading_type, '?') + '): '
           + COALESCE(CONVERT(VARCHAR(40), n.value) + ' ' + COALESCE(n.unit, ''), n.text_value, '?') + ', confidence ' + COALESCE(CONVERT(VARCHAR(20), n.confidence), '?'), 'trg_IndImageReading_New'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'IR-' + n.reading_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndFRSRun_Result','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndFRSRun_Result;
GO
CREATE TRIGGER dbo.trg_IndFRSRun_Result ON dbo.IndFRSRun AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, target_agent, severity, detail, source)
    SELECT 'FR-' + n.frs_run_id, COALESCE(n.ran_at, SYSUTCDATETIME()), 'FRS_RESULT', n.asset_id, n.frs_run_id, n.agent_id, 'Low',
           'FRS ' + COALESCE(n.run_type, '?') + ' run ' + n.frs_run_id + ': allowed ' + CASE WHEN n.allowed = 1 THEN 'yes' ELSE 'no' END
           + ', autonomy ' + COALESCE(n.autonomy_level, '?') + ', confidence ' + COALESCE(n.confidence_tier, '?') + ', Guardian ' + COALESCE(n.guardian_verdict, '?'), 'trg_IndFRSRun_Result'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'FR-' + n.frs_run_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndModelCheck_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndModelCheck_New;
GO
CREATE TRIGGER dbo.trg_IndModelCheck_New ON dbo.IndModelCheck AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'MC-' + n.check_id, COALESCE(n.checked_at, SYSUTCDATETIME()), 'MODEL_CHECK', m.asset_id, n.model_id,
           CASE WHEN n.within_range = 0 OR n.abs_error > m.accuracy_limit THEN 'Medium' ELSE 'Low' END,
           'Model ' + n.model_id + ' check ' + n.check_id + ': predicted ' + COALESCE(CONVERT(VARCHAR(40), n.predicted), '?') + ', measured '
           + COALESCE(CONVERT(VARCHAR(40), n.measured), '?') + ', error ' + COALESCE(CONVERT(VARCHAR(40), n.abs_error), '?')
           + CASE WHEN n.within_range = 0 THEN ', outside the validated range' ELSE '' END, 'trg_IndModelCheck_New'
      FROM inserted n LEFT JOIN dbo.IndModel m ON m.model_id = n.model_id
     WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'MC-' + n.check_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndAgentChange_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndAgentChange_New;
GO
CREATE TRIGGER dbo.trg_IndAgentChange_New ON dbo.IndAgentChange AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'AC-' + n.change_id, COALESCE(n.changed_at, SYSUTCDATETIME()), 'AGENT_CHANGE', NULL, n.change_id, 'Medium',
           'Agent ' + n.agent_id + ' ' + COALESCE(n.change_type, 'change') + ' ' + COALESCE(n.from_version, '?') + ' to ' + COALESCE(n.to_version, '?')
           + ' (' + COALESCE(n.status, '?') + ')', 'trg_IndAgentChange_New'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'AC-' + n.change_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndScenarioRun_Done','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndScenarioRun_Done;
GO
CREATE TRIGGER dbo.trg_IndScenarioRun_Done ON dbo.IndScenarioRun AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'SR-' + n.run_id, COALESCE(n.finished_at, SYSUTCDATETIME()), 'SCENARIO_RESULT', NULL, COALESCE(n.request_id, n.run_id), 'Low',
           'Scenario ' + COALESCE(n.scenario_id, '?') + ' run ' + n.run_id + ' (' + COALESCE(n.run_kind, '?') + ', agent version ' + COALESCE(n.agent_version, '?')
           + '): ' + COALESCE(n.outcome, '?'), 'trg_IndScenarioRun_Done'
      FROM inserted n WHERE n.finished_at IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'SR-' + n.run_id);
END;
GO
IF OBJECT_ID('dbo.trg_IndAgentTelemetry_New','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndAgentTelemetry_New;
GO
CREATE TRIGGER dbo.trg_IndAgentTelemetry_New ON dbo.IndAgentTelemetry AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
    SELECT 'TP-' + n.agent_id + '-' + CONVERT(VARCHAR(19), n.period_start, 126), DATEADD(HOUR, COALESCE(n.period_hours, 24), n.period_start), 'TELEMETRY_PERIOD', NULL, n.agent_id, 'Low',
           'Telemetry for ' + n.agent_id + ': ' + CONVERT(VARCHAR(20), COALESCE(n.decisions, 0)) + ' decisions, ' + CONVERT(VARCHAR(20), COALESCE(n.tool_failures, 0)) + ' tool failures of '
           + CONVERT(VARCHAR(20), COALESCE(n.tool_calls, 0)) + ', ' + CONVERT(VARCHAR(20), COALESCE(n.actions_refused, 0)) + ' actions refused', 'trg_IndAgentTelemetry_New'
      FROM inserted n WHERE NOT EXISTS (SELECT 1 FROM dbo.IndEvent e WHERE e.event_id = 'TP-' + n.agent_id + '-' + CONVERT(VARCHAR(19), n.period_start, 126));
END;
GO

-- ---------------------------------------------------------------------------
-- Part 4  Action pipeline tables
--
-- Life of an agent action (one row in dbo.IndActionRequest):
--   RECEIVED -> REFUSED                                   (checks failed; agent told, re-plans)
--   RECEIVED -> RELEASED -> DISPATCHED -> CONFIRMED | FAILED | UNKNOWN
--   RECEIVED -> PENDING_APPROVAL -> APPROVED -> DISPATCHED -> ...
--                                -> REJECTED | EXPIRED
--                                -> (CHANGED) RECEIVED again with the person's values, re-checked
-- RELEASED and APPROVED mean "allowed and handed to the site integration", not "done".
-- Only CONFIRMED means the change was made in the customer's system.
--
-- Every state change is made by a procedure in one transaction, which also writes
-- dbo.IndAuditLog and an event to the outbox dbo.IndActionEvent. Data Streams only
-- move messages: they never decide.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.IndSetting','U') IS NULL
CREATE TABLE dbo.IndSetting (              -- pipeline settings, maintained by the business
    name NVARCHAR(60) NOT NULL PRIMARY KEY, value NVARCHAR(200) NOT NULL, note NVARCHAR(200) NULL);
GO
IF NOT EXISTS (SELECT 1 FROM dbo.IndSetting)
INSERT INTO dbo.IndSetting (name, value, note) VALUES
 ('approval_hours',        '24', 'An approval card not decided within this many hours expires'),
 ('outcome_timeout_hours', '24', 'A dispatched action with no confirmation within this many hours becomes UNKNOWN'),
 ('setpoint_min_interval_minutes', '30', 'Two bounded setpoint changes on the same tag must be at least this far apart'),
 ('frs_max_age_minutes',   '15', 'An FRS run older than this cannot support a move');
GO

IF OBJECT_ID('dbo.IndTeamScope','U') IS NULL
CREATE TABLE dbo.IndTeamScope (            -- MAGS teams whose actions this pipeline accepts
    team_id NVARCHAR(100) NOT NULL PRIMARY KEY,
    reply_topic_prefix NVARCHAR(200) NULL, -- reply_to must start with this; NULL = not checked
    parent_team_id NVARCHAR(100) NULL,     -- set for a team that is a member of another team (Plant Control Tower)
    active BIT NOT NULL DEFAULT 1);
GO
IF COL_LENGTH('dbo.IndTeamScope', 'parent_team_id') IS NULL ALTER TABLE dbo.IndTeamScope ADD parent_team_id NVARCHAR(100) NULL;

IF OBJECT_ID('dbo.IndTeamAgent','U') IS NULL
CREATE TABLE dbo.IndTeamAgent (            -- agents of each team; an action is accepted only from a listed agent
    team_id NVARCHAR(100) NOT NULL, agent_id NVARCHAR(100) NOT NULL,
    CONSTRAINT PK_IndTeamAgent PRIMARY KEY (team_id, agent_id));

IF OBJECT_ID('dbo.IndActionPermission','U') IS NULL
CREATE TABLE dbo.IndActionPermission (     -- which actions each team's agents may request
    team_id NVARCHAR(100) NOT NULL, action_name NVARCHAR(60) NOT NULL,
    CONSTRAINT PK_IndActionPermission PRIMARY KEY (team_id, action_name));

IF OBJECT_ID('dbo.IndApprover','U') IS NULL
CREATE TABLE dbo.IndApprover (             -- people allowed to decide approval cards, by role
    user_name NVARCHAR(100) NOT NULL, approver_role NVARCHAR(40) NOT NULL,
    CONSTRAINT PK_IndApprover PRIMARY KEY (user_name, approver_role));

IF OBJECT_ID('dbo.IndActionInbox','U') IS NULL
CREATE TABLE dbo.IndActionInbox (          -- written by Stream 51, one row per MQTT message received
    inbox_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    topic NVARCHAR(300) NULL, team_id NVARCHAR(100) NULL, topic_agent NVARCHAR(100) NULL,
    action_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL, plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NULL, reply_to NVARCHAR(300) NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    parameters_json NVARCHAR(MAX) NULL,
    state NVARCHAR(20) NOT NULL DEFAULT 'NEW',   -- NEW | ACCEPTED | DUPLICATE | OUT_OF_SCOPE | INVALID
    note NVARCHAR(400) NULL);

IF OBJECT_ID('dbo.IndActionRequest','U') IS NULL
CREATE TABLE dbo.IndActionRequest (
    entry_id NVARCHAR(100) NOT NULL PRIMARY KEY,   -- MAGS action id; also the idempotency key
    team_id NVARCHAR(100) NOT NULL, agent_id NVARCHAR(100) NOT NULL, plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NOT NULL, reply_to NVARCHAR(300) NULL,
    parameters_json NVARCHAR(MAX) NOT NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    revision INT NOT NULL DEFAULT 1,      -- +1 each time a person changes the values
    changed_by NVARCHAR(100) NULL,        -- the approver who changed the values (revision > 1)
    dedupe_key NVARCHAR(200) NULL,        -- what makes two requests the same (the key parameters of the action, from dbo.IndActionParam); see usp_IndActionIntake
    status NVARCHAR(20) NOT NULL DEFAULT 'RECEIVED',
        -- RECEIVED | REFUSED | RELEASED | PENDING_APPROVAL | APPROVED | REJECTED | EXPIRED
        -- | DISPATCHED | CONFIRMED | FAILED | UNKNOWN
    result NVARCHAR(400) NULL, approver_role NVARCHAR(40) NULL, approval_expires_at DATETIME2 NULL,
    external_ref NVARCHAR(100) NULL,      -- the document number in the customer's system (from the receipt)
    received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), decided_at DATETIME2 NULL,
    dispatched_at DATETIME2 NULL, outcome_at DATETIME2 NULL, updated_at DATETIME2 NULL);
GO
-- Two open requests for the same thing cannot exist: enforced by the database, not by a lookup.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_IndActionRequest_Open')
CREATE UNIQUE INDEX UX_IndActionRequest_Open ON dbo.IndActionRequest (action_name, dedupe_key)
    WHERE dedupe_key IS NOT NULL AND status IN ('RELEASED', 'PENDING_APPROVAL', 'APPROVED', 'DISPATCHED');
GO

IF OBJECT_ID('dbo.IndApproval','U') IS NULL
CREATE TABLE dbo.IndApproval (             -- one card per approval-gated request revision; decided in the approvals app
    approval_id NVARCHAR(60) NOT NULL PRIMARY KEY, entry_id NVARCHAR(100) NOT NULL, revision INT NOT NULL,
    agent_id NVARCHAR(100) NOT NULL, action_name NVARCHAR(60) NOT NULL, headline NVARCHAR(300) NULL, body NVARCHAR(MAX) NULL,
    parameters_json NVARCHAR(MAX) NOT NULL,   -- the values the person is deciding on
    approver_role NVARCHAR(40) NOT NULL, expires_at DATETIME2 NOT NULL,
    state NVARCHAR(10) NOT NULL DEFAULT 'PENDING',  -- PENDING | DECIDED | EXPIRED | VOID
    -- written by the approvals app:
    decision NVARCHAR(20) NULL,           -- APPROVED | CHANGED | REJECTED (anything else is refused)
    changed_parameters_json NVARCHAR(MAX) NULL,   -- CHANGED only: JSON object of the parameters the person changed
    decision_note NVARCHAR(MAX) NULL, decided_by NVARCHAR(100) NULL, decided_at DATETIME2 NULL,
    -- written by usp_IndApplyApproval when a decision cannot be applied:
    decision_error NVARCHAR(400) NULL,
    created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME());

IF OBJECT_ID('dbo.IndActionReceipt','U') IS NULL
CREATE TABLE dbo.IndActionReceipt (        -- written by Stream 53 from the site integration
    receipt_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, received_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    entry_id NVARCHAR(100) NOT NULL, receipt_type NVARCHAR(20) NOT NULL,   -- DISPATCHED | CONFIRMED | FAILED
    external_ref NVARCHAR(100) NULL, detail NVARCHAR(1000) NULL,
    state NVARCHAR(10) NOT NULL DEFAULT 'NEW',   -- NEW | APPLIED | REJECTED
    note NVARCHAR(400) NULL);

IF OBJECT_ID('dbo.IndActionEvent','U') IS NULL
CREATE TABLE dbo.IndActionEvent (          -- outbox: written in the same transaction as each state change
    event_seq BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, created_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    event_type NVARCHAR(20) NOT NULL,     -- DECIDED | APPROVAL_DECIDED | DISPATCHED | OUTCOME | EXPIRED
    entry_id NVARCHAR(100) NOT NULL, team_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL,
    action_name NVARCHAR(60) NULL, reply_to NVARCHAR(300) NULL, headline NVARCHAR(300) NULL,
    req_status NVARCHAR(20) NOT NULL, mags_status NVARCHAR(20) NULL,   -- MAGS action status for DECIDED replies
    result NVARCHAR(400) NULL,
    published_at DATETIME2 NULL);         -- set by Stream 52 after the reply is sent (DECIDED events only)

IF OBJECT_ID('dbo.IndAuditLog','U') IS NULL
CREATE TABLE dbo.IndAuditLog (             -- one row per state change, written by the procedures
    audit_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, audit_timestamp DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    entry_id NVARCHAR(100) NOT NULL, revision INT NULL, team_id NVARCHAR(100) NULL, agent_id NVARCHAR(100) NULL,
    plan_id NVARCHAR(100) NULL, task_id NVARCHAR(100) NULL, action_name NVARCHAR(60) NULL,
    from_status NVARCHAR(20) NULL, to_status NVARCHAR(20) NOT NULL, result NVARCHAR(400) NULL,
    actor NVARCHAR(100) NOT NULL,         -- pipeline | approver user name | site integration
    parameters_json NVARCHAR(MAX) NULL);


IF OBJECT_ID('dbo.IndLimit','U') IS NULL
CREATE TABLE dbo.IndLimit (               -- authority per action, maintained by the business (see DESIGN.md)
    action_name NVARCHAR(60) NOT NULL PRIMARY KEY,
    authority NVARCHAR(20) NOT NULL,       -- ADVISORY | BOUNDED | APPROVAL | FRS_GUARDED | INTERNAL
    value_param NVARCHAR(60) NULL,         -- BOUNDED: the parameter (or derived value: step, priority_rank) compared with value_limit
    value_rule NVARCHAR(3) NULL,           -- max: value <= limit releases | min: value >= limit releases
    value_limit DECIMAL(18,4) NULL,        -- NULL for step: the tag's max_step in dbo.IndOperatingLimit applies
    approver_role NVARCHAR(40) NOT NULL,
    allowed_modes NVARCHAR(200) NULL,      -- '|' separated asset modes in which the action may run; NULL = any
    effect NVARCHAR(20) NOT NULL DEFAULT 'site',   -- site | team | guardian | hold | unhold | procedure
    note NVARCHAR(300) NULL);

IF OBJECT_ID('dbo.IndActionParam','U') IS NULL
CREATE TABLE dbo.IndActionParam (         -- parameter checks per action, seeded from the action registry
    action_name NVARCHAR(60) NOT NULL, param_name NVARCHAR(60) NOT NULL, ordinal INT NOT NULL,
    required BIT NOT NULL, is_number BIT NOT NULL DEFAULT 0, allowed_values NVARCHAR(400) NULL,   -- '|' separated
    ref_table NVARCHAR(60) NULL,           -- the ID must exist in this table (see vw_IndKnownId)
    is_key BIT NOT NULL DEFAULT 0,         -- part of the dedupe key
    CONSTRAINT PK_IndActionParam PRIMARY KEY (action_name, param_name));

IF OBJECT_ID('dbo.IndResponseCase','U') IS NULL
CREATE TABLE dbo.IndResponseCase (        -- written when a coordinator's record-team-response is released
    case_id NVARCHAR(100) NOT NULL PRIMARY KEY, team_id NVARCHAR(100) NOT NULL, subject_id NVARCHAR(100) NOT NULL,
    response NVARCHAR(40) NOT NULL, owner_agent NVARCHAR(100) NOT NULL,
    status NVARCHAR(10) NOT NULL DEFAULT 'Open', opened_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(),
    closes_at DATETIME2 NOT NULL, note NVARCHAR(400) NULL);
GO
-- Authority and parameter checks for every industrial action (from the action registry).
-- Re-running replaces these rows; change limits here or in dbo.IndLimit, then keep both in step.
DELETE FROM dbo.IndActionParam;
DELETE FROM dbo.IndLimit;
INSERT INTO dbo.IndLimit (action_name, authority, value_param, value_rule, value_limit, approver_role, allowed_modes, effect, note) VALUES
 ('escalate-to-person', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Nothing changes in any system'),
 ('record-recommendation', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a recommendation for a person to act on, as a card with the evidence'),
 ('publish-report', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Publishes a report or handover to the agreed channel (shift log, portal, mail)'),
 ('raise-alert', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Raises an alert on an asset to the operator or maintenance board with the evidence'),
 ('raise-notification', 'BOUNDED', 'priority_rank', 'max', 3, 'Maintenance planner', NULL, 'site', 'Raises a maintenance notification (request) in the maintenance system for an asset'),
 ('assign-reason-code', 'BOUNDED', 'confidence', 'min', 85, 'Shift supervisor', NULL, 'site', 'Writes a downtime reason code to a stop record'),
 ('record-lesson', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a lesson learned linked to an asset or asset class'),
 ('flag-data-quality', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Flags a tag as suspect so other agents and people treat its value with care, and raises instrument work if needed'),
 ('create-field-task', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Creates a task for a field operator on an asset (check, reading, local action that does not change the process)'),
 ('propose-asset-context-change', 'APPROVAL', NULL, NULL, NULL, 'Data owner', NULL, 'site', 'Proposes a change to the asset model (a tag, document or attribute linked to an asset)'),
 ('propose-master-data-correction', 'APPROVAL', NULL, NULL, NULL, 'Data owner', NULL, 'site', 'Proposes a correction to production master data (routing, recipe, inspection plan)'),
 ('propose-data-stream', 'APPROVAL', NULL, NULL, NULL, 'Data Stream engineer', NULL, 'site', 'Proposes a Data Stream design (blocks, wiring, mappings) as a draft for an engineer to review and import'),
 ('draft-procedure', 'APPROVAL', NULL, NULL, NULL, 'Procedure owner', NULL, 'site', 'Drafts a procedure or a revision for the procedure owner to review'),
 ('record-procedure-step', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records the result of one procedure step (done, skipped with reason, failed) in the procedure run log'),
 ('record-request-screening', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records the screening result on a maintenance request: priority, duplicate of, missing data'),
 ('propose-work-package', 'APPROVAL', NULL, NULL, NULL, 'Maintenance planner', NULL, 'site', 'Proposes the job plan for a work order: tasks, parts, skills, permits, drawings, hours'),
 ('propose-schedule', 'APPROVAL', NULL, NULL, NULL, 'Maintenance planner', NULL, 'site', 'Proposes when a work order is done and by which crew'),
 ('reserve-part', 'BOUNDED', 'qty', 'max', 10, 'Stores', NULL, 'site', 'Reserves spare parts against a work order'),
 ('request-part-reorder', 'APPROVAL', NULL, NULL, NULL, 'Stores', NULL, 'site', 'Requests a reorder of a spare part'),
 ('propose-recovery-plan', 'APPROVAL', NULL, NULL, NULL, 'Shift supervisor', NULL, 'site', 'Proposes a plan to recover output on a line (rate, sequence, staffing)'),
 ('propose-reschedule', 'APPROVAL', NULL, NULL, NULL, 'Scheduler', NULL, 'site', 'Proposes a new job sequence for a line within the scheduling rules'),
 ('flag-risk', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Flags a risk on an order, job, scope item or plan to its owner'),
 ('propose-crew-assignment', 'APPROVAL', NULL, NULL, NULL, 'Shift supervisor', NULL, 'site', 'Proposes a crew for a shift or a job'),
 ('propose-maintenance-window', 'APPROVAL', NULL, NULL, NULL, 'Production manager', NULL, 'site', 'Proposes a maintenance window on an asset or line'),
 ('record-team-response', 'INTERNAL', NULL, NULL, NULL, 'Operations lead', NULL, 'team', 'Records the team''s coordinated response to a situation and names the agent that owns it'),
 ('request-frs-run', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Asks the FRS service to run a move, scenario or contingency through the simulation'),
 ('propose-setpoint-change', 'FRS_GUARDED', NULL, NULL, NULL, 'Operator', 'Normal', 'site', 'Proposes a setpoint move that FRS has already checked'),
 ('trim-setpoint', 'BOUNDED', 'step', 'max', NULL, 'Operator', 'Normal', 'site', 'Makes a small setpoint change inside the approved envelope, step and rate'),
 ('record-guardian-decision', 'INTERNAL', NULL, NULL, NULL, 'Guardian Agent', NULL, 'guardian', 'Records the Guardian Agent''s approve or veto on a pending FRS-checked move'),
 ('start-procedure', 'APPROVAL', NULL, NULL, NULL, 'Operator', NULL, 'procedure', 'Starts a procedure through the procedure sequencer'),
 ('propose-limit-change', 'APPROVAL', NULL, NULL, NULL, 'Process engineer', NULL, 'site', 'Proposes a change to an operating, advanced control or optimizer limit'),
 ('propose-alarm-change', 'APPROVAL', NULL, NULL, NULL, 'Alarm management', NULL, 'site', 'Proposes an alarm change (setpoint, priority, delay, removal) for the alarm management process'),
 ('open-nonconformance', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Opens a nonconformance on a lot with the evidence, the requirement it breaks and the suspect scope'),
 ('propose-quality-hold', 'APPROVAL', NULL, NULL, NULL, 'Quality', NULL, 'site', 'Proposes a quality hold on a lot or serial range'),
 ('propose-disposition', 'APPROVAL', NULL, NULL, NULL, 'Quality', NULL, 'site', 'Proposes the disposition of a nonconforming lot'),
 ('update-capa', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records progress on a corrective action: step completed, evidence, effectiveness check result'),
 ('submit-batch-review', 'APPROVAL', NULL, NULL, NULL, 'Quality assurance', NULL, 'site', 'Submits a batch record review by exception to quality assurance for release or investigation'),
 ('request-supplier-corrective-action', 'APPROVAL', NULL, NULL, NULL, 'Quality', NULL, 'site', 'Requests a corrective action from a supplier for a nonconforming lot'),
 ('propose-load-shift', 'APPROVAL', NULL, NULL, NULL, 'Energy manager', NULL, 'site', 'Proposes moving a flexible load in time to avoid a demand peak'),
 ('flag-permit-conflict', 'ADVISORY', NULL, NULL, NULL, 'Permit issuer', NULL, 'site', 'Flags a conflict or gap on a permit to work to the permit issuer'),
 ('record-moc-impact', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records the documents, alarms, procedures and training a change affects on the MOC record'),
 ('record-hazard', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a hazard and a proposed control against a safety observation'),
 ('draft-hazop-worksheet', 'APPROVAL', NULL, NULL, NULL, 'HAZOP leader', NULL, 'site', 'Drafts HAZOP worksheet rows for a node for the study team'),
 ('record-compliance-gap', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a compliance gap against a requirement and routes it to the owner'),
 ('place-safety-hold', 'INTERNAL', NULL, NULL, NULL, 'Shift supervisor', NULL, 'hold', 'Places a safety hold on an asset: from then on no bounded or FRS-guarded action on it is released until a person lifts the hold'),
 ('request-hold-release', 'APPROVAL', NULL, NULL, NULL, 'Shift supervisor', NULL, 'unhold', 'Asks the shift supervisor to lift a safety hold on an asset'),
 ('propose-maintenance-strategy-change', 'APPROVAL', NULL, NULL, NULL, 'Reliability engineer', NULL, 'site', 'Proposes a change to a maintenance strategy item (PM interval, task, criticality, failure mode)'),
 ('return-work-order', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Returns a completed work order to the technician for missing completion data'),
 ('propose-dispatch-change', 'APPROVAL', NULL, NULL, NULL, 'Dispatcher', NULL, 'site', 'Proposes a change to equipment assignment or routing (trucks, pumps, feeders, wells)'),
 ('record-inspection-result', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records an inspection result against a lot and characteristic using the right plan and specification'),
 ('publish-forecast', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Publishes a forecast with its uncertainty band to the planning system'),
 ('submit-evidence-package', 'APPROVAL', NULL, NULL, NULL, 'Quality assurance', NULL, 'site', 'Submits an evidence package for regulated work to the named approver, listing every required item as present (with its record ID) or missing'),
 ('record-reading', 'BOUNDED', 'confidence', 'min', 90, 'Field operator', NULL, 'site', 'Records a value or identifier read from a photo against its round, inspection or work order'),
 ('record-validity-status', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a model''s validity status for its intended use, with the validated range and the evidence, in the model register and as a card for the model owner'),
 ('request-scenario-replay', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Asks the simulator integration to rerun a set of accepted scenarios against the changed agent version'),
 ('record-retest-result', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records the comparison of the changed agent''s scenario results with its last accepted results, for the agent owner'),
 ('propose-test-set', 'APPROVAL', NULL, NULL, NULL, 'Test lead', NULL, 'site', 'Proposes a focused set of scenarios for live, factory or customer testing, ranked by coverage and uncertainty, for the test lead to approve'),
 ('propose-test-plan', 'APPROVAL', NULL, NULL, NULL, 'Test lead', NULL, 'site', 'Submits a drafted test and evaluation plan for an agent deployment to the test lead, with the sources used and the generating prompt stored with the plan'),
 ('record-performance-finding', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a performance finding on a deployed agent (a signal, its trend and the evidence) as a card for the agent owner'),
 ('share-forecast-with-supplier', 'BOUNDED', 'change_pct', 'max', 15, 'Planner', NULL, 'site', 'Shares an updated forecast for an item with the supplier through the agreed supplier channel and asks the supplier to confirm capacity'),
 ('record-capacity-confirmation', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records a supplier''s capacity confirmation, change or refusal against the forecast it was asked to confirm, as a card for the planner'),
 ('propose-plan-change', 'APPROVAL', NULL, NULL, NULL, 'Planner', NULL, 'site', 'Proposes a change to the agreed demand, supply or production plan for an item, with the periods and quantities affected'),
 ('propose-delivery-slot', 'APPROVAL', NULL, NULL, NULL, 'Receiving lead', NULL, 'site', 'Proposes a delivery slot and dock for an inbound purchase order'),
 ('record-receipt-exception', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records an exception on a delivery (damaged, short, over, late, wrong item or missing documents) as a card for the buyer and stores, with the quantities'),
 ('propose-invoice-resolution', 'APPROVAL', NULL, NULL, NULL, 'Accounts payable', NULL, 'site', 'Proposes how to settle an invoice that did not match (pay, pay the matched amount and dispute the rest, hold, request a credit note or reject)'),
 ('create-draft-order', 'APPROVAL', NULL, NULL, NULL, 'Customer service', NULL, 'site', 'Creates a draft order from an emailed or document request, with every field and its source, for customer service to check and release'),
 ('publish-analysis', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Publishes an analysis (comparison, plan or balance) with its figures, sources and assumptions to the agreed channel for the people who decide'),
 ('flag-contract-obligation', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Flags a contract obligation, milestone or renewal date to its owner before the due or notice date, with the clause'),
 ('propose-supplier-approval', 'APPROVAL', NULL, NULL, NULL, 'Procurement manager', NULL, 'site', 'Proposes approving, conditionally approving or not approving a supplier, with the documents checked and any missing'),
 ('propose-sourcing-request', 'APPROVAL', NULL, NULL, NULL, 'Buyer', NULL, 'site', 'Proposes an alternate-source request for quotation for an item: the candidate suppliers, the drawing or specification revision, the demand figures and the response format'),
 ('draft-customer-notification', 'APPROVAL', NULL, NULL, NULL, 'Quality manager', NULL, 'site', 'Drafts the customer notification for suspect product at or on its way to a customer, against the contractual notice window'),
 ('propose-record-correction', 'APPROVAL', NULL, NULL, NULL, 'Data owner', NULL, 'site', 'Proposes a correction rule for records that do not match between two systems (for example a format or unit rule), with the rows it would change'),
 ('record-alert-outcome', 'ADVISORY', NULL, NULL, NULL, 'Operations lead', NULL, 'site', 'Records the outcome label of an alert that led to work, with the confirmed failure mode and where the label came from, and returns it to the system that raised the alert'),
 ('propose-alert-rule-change', 'APPROVAL', NULL, NULL, NULL, 'Reliability engineer', NULL, 'site', 'Proposes a change to an alert level, threshold or alert rule on an asset or asset class, with the outcome labels as evidence'),
 ('request-model-retraining', 'APPROVAL', NULL, NULL, NULL, 'Model owner', NULL, 'site', 'Sends a retraining request with the outcome labels to the owner of a predictive or detection model'),
 ('propose-drawing-review', 'APPROVAL', NULL, NULL, NULL, 'Energy engineer', NULL, 'site', 'Proposes the energy equipment review of one drawing revision: for each checklist item, whether the drawing shows it, with the tags and sheet behind it');
INSERT INTO dbo.IndActionParam (action_name, param_name, ordinal, required, is_number, allowed_values, ref_table, is_key) VALUES
 ('escalate-to-person', 'severity', 1, 1, 0, 'Low|Medium|High|Critical', NULL, 0),
 ('escalate-to-person', 'subject_id', 2, 1, 0, NULL, NULL, 1),
 ('record-recommendation', 'subject_id', 1, 1, 0, NULL, NULL, 1),
 ('record-recommendation', 'recommendation_type', 2, 1, 0, 'Operate|Maintain|Inspect|Investigate|Improve|Plan|Report', NULL, 1),
 ('publish-report', 'report_type', 1, 1, 0, 'Shift handover|Daily operations|OEE loss|Quality|Energy|Emissions|Turnaround|Investigation|Reliability|Compliance', NULL, 1),
 ('publish-report', 'scope', 2, 1, 0, NULL, NULL, 1),
 ('publish-report', 'period', 3, 1, 0, NULL, NULL, 1),
 ('raise-alert', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('raise-alert', 'severity', 2, 1, 0, 'Low|Medium|High|Critical', NULL, 0),
 ('raise-alert', 'alert_type', 3, 1, 0, 'Condition|Process|Quality|Energy|Safety|Data quality|Production', NULL, 1),
 ('raise-notification', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('raise-notification', 'priority', 2, 1, 0, 'Low|Medium|High|Emergency', NULL, 0),
 ('raise-notification', 'symptom', 3, 1, 0, NULL, NULL, 1),
 ('assign-reason-code', 'stop_id', 1, 1, 0, NULL, 'IndDowntime', 1),
 ('assign-reason-code', 'reason_code', 2, 1, 0, NULL, NULL, 0),
 ('assign-reason-code', 'confidence', 3, 1, 1, NULL, NULL, 0),
 ('record-lesson', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('record-lesson', 'title', 2, 1, 0, NULL, NULL, 1),
 ('flag-data-quality', 'tag_id', 1, 1, 0, NULL, 'IndTag', 1),
 ('flag-data-quality', 'issue', 2, 1, 0, 'Flatline|Drift|Gap|Bad timestamp|Out of range|Bias against lab', NULL, 1),
 ('create-field-task', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('create-field-task', 'description', 2, 1, 0, NULL, NULL, 1),
 ('create-field-task', 'due_hours', 3, 1, 1, NULL, NULL, 0),
 ('propose-asset-context-change', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-asset-context-change', 'field', 2, 1, 0, NULL, NULL, 1),
 ('propose-asset-context-change', 'proposed_value', 3, 1, 0, NULL, NULL, 0),
 ('propose-asset-context-change', 'source_ref', 4, 1, 0, NULL, NULL, 0),
 ('propose-master-data-correction', 'material_id', 1, 1, 0, NULL, 'IndMaterialMaster', 1),
 ('propose-master-data-correction', 'field', 2, 1, 0, NULL, NULL, 1),
 ('propose-master-data-correction', 'proposed_value', 3, 1, 0, NULL, NULL, 0),
 ('propose-data-stream', 'stream_name', 1, 1, 0, NULL, NULL, 1),
 ('propose-data-stream', 'design_json', 2, 1, 0, NULL, NULL, 0),
 ('draft-procedure', 'procedure_title', 1, 1, 0, NULL, NULL, 1),
 ('draft-procedure', 'asset_class', 2, 1, 0, NULL, NULL, 0),
 ('draft-procedure', 'steps', 3, 1, 0, NULL, NULL, 0),
 ('record-procedure-step', 'run_id', 1, 1, 0, NULL, 'IndProcedureRun', 1),
 ('record-procedure-step', 'step', 2, 1, 1, NULL, NULL, 1),
 ('record-procedure-step', 'result', 3, 1, 0, 'Done|Skipped|Failed|Held', NULL, 0),
 ('record-request-screening', 'notification_id', 1, 1, 0, NULL, 'IndNotification', 1),
 ('record-request-screening', 'priority', 2, 1, 0, 'Low|Medium|High|Emergency', NULL, 0),
 ('record-request-screening', 'duplicate_of', 3, 0, 0, NULL, NULL, 0),
 ('record-request-screening', 'missing_data', 4, 0, 0, NULL, NULL, 0),
 ('record-request-screening', 'ambiguous_data', 5, 0, 0, NULL, NULL, 0),
 ('propose-work-package', 'work_order_id', 1, 1, 0, NULL, 'IndWorkOrder', 1),
 ('propose-work-package', 'tasks', 2, 1, 0, NULL, NULL, 0),
 ('propose-work-package', 'parts', 3, 1, 0, NULL, NULL, 0),
 ('propose-work-package', 'skills', 4, 1, 0, NULL, NULL, 0),
 ('propose-work-package', 'permits', 5, 1, 0, NULL, NULL, 0),
 ('propose-schedule', 'work_order_id', 1, 1, 0, NULL, 'IndWorkOrder', 1),
 ('propose-schedule', 'window_id', 2, 1, 0, NULL, 'IndScheduleWindow', 0),
 ('propose-schedule', 'crew_id', 3, 1, 0, NULL, 'IndCrew', 0),
 ('reserve-part', 'part_id', 1, 1, 0, NULL, 'IndSparePart', 1),
 ('reserve-part', 'qty', 2, 1, 1, NULL, NULL, 0),
 ('reserve-part', 'work_order_id', 3, 1, 0, NULL, 'IndWorkOrder', 1),
 ('request-part-reorder', 'part_id', 1, 1, 0, NULL, 'IndSparePart', 1),
 ('request-part-reorder', 'qty', 2, 1, 1, NULL, NULL, 0),
 ('propose-recovery-plan', 'line_id', 1, 1, 0, NULL, 'IndLine', 1),
 ('propose-recovery-plan', 'plan', 2, 1, 0, NULL, NULL, 0),
 ('propose-reschedule', 'line_id', 1, 1, 0, NULL, 'IndLine', 1),
 ('propose-reschedule', 'order_sequence', 2, 1, 0, NULL, NULL, 0),
 ('propose-reschedule', 'reason', 3, 1, 0, NULL, NULL, 0),
 ('flag-risk', 'subject_id', 1, 1, 0, NULL, NULL, 1),
 ('flag-risk', 'risk_type', 2, 1, 0, 'Material|Capacity|Tooling|Skills|Late|Quality|Critical path|Cost|Safety', NULL, 1),
 ('flag-risk', 'severity', 3, 1, 0, 'Low|Medium|High|Critical', NULL, 0),
 ('propose-crew-assignment', 'crew_id', 1, 1, 0, NULL, 'IndCrew', 1),
 ('propose-crew-assignment', 'assignment', 2, 1, 0, NULL, NULL, 1),
 ('propose-maintenance-window', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-maintenance-window', 'starts_at', 2, 1, 0, NULL, NULL, 0),
 ('propose-maintenance-window', 'hours', 3, 1, 1, NULL, NULL, 0),
 ('propose-maintenance-window', 'work_order_id', 4, 1, 0, NULL, 'IndWorkOrder', 1),
 ('record-team-response', 'subject_id', 1, 1, 0, NULL, NULL, 1),
 ('record-team-response', 'response', 2, 1, 0, 'maintain|reschedule|recover|hold|investigate|reduce load|simulate first', NULL, 0),
 ('record-team-response', 'owner_agent', 3, 1, 0, NULL, NULL, 0),
 ('record-team-response', 'days_open', 4, 1, 1, NULL, NULL, 0),
 ('request-frs-run', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('request-frs-run', 'simulation_id', 2, 1, 0, NULL, NULL, 0),
 ('request-frs-run', 'run_type', 3, 1, 0, 'check|what-if|contingency|overwatch', NULL, 1),
 ('request-frs-run', 'proposed_changes', 4, 1, 0, NULL, NULL, 1),
 ('propose-setpoint-change', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 0),
 ('propose-setpoint-change', 'tag_id', 2, 1, 0, NULL, 'IndTag', 1),
 ('propose-setpoint-change', 'new_value', 3, 1, 1, NULL, NULL, 0),
 ('propose-setpoint-change', 'frs_run_id', 4, 1, 0, NULL, 'IndFRSRun', 0),
 ('trim-setpoint', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 0),
 ('trim-setpoint', 'tag_id', 2, 1, 0, NULL, 'IndTag', 1),
 ('trim-setpoint', 'new_value', 3, 1, 1, NULL, NULL, 0),
 ('record-guardian-decision', 'approval_id', 1, 1, 0, NULL, NULL, 1),
 ('record-guardian-decision', 'decision', 2, 1, 0, 'APPROVE|VETO', NULL, 0),
 ('start-procedure', 'procedure_id', 1, 1, 0, NULL, 'IndProcedure', 1),
 ('start-procedure', 'asset_id', 2, 1, 0, NULL, 'IndAsset', 1),
 ('propose-limit-change', 'tag_id', 1, 1, 0, NULL, 'IndTag', 1),
 ('propose-limit-change', 'limit_type', 2, 1, 0, 'Operating|APC|RTO|Integrity', NULL, 1),
 ('propose-limit-change', 'new_low', 3, 0, 1, NULL, NULL, 0),
 ('propose-limit-change', 'new_high', 4, 0, 1, NULL, NULL, 0),
 ('propose-alarm-change', 'tag_id', 1, 1, 0, NULL, 'IndTag', 0),
 ('propose-alarm-change', 'alarm_id', 2, 1, 0, NULL, NULL, 1),
 ('propose-alarm-change', 'change', 3, 1, 0, 'Setpoint|Priority|Delay|Deadband|Remove|Suppress by state', NULL, 1),
 ('open-nonconformance', 'lot_id', 1, 1, 0, NULL, NULL, 1),
 ('open-nonconformance', 'severity', 2, 1, 0, 'Low|Medium|High|Critical', NULL, 0),
 ('open-nonconformance', 'description', 3, 1, 0, NULL, NULL, 1),
 ('open-nonconformance', 'document_id', 4, 1, 0, NULL, 'IndDocument', 0),
 ('open-nonconformance', 'requirement_location', 5, 1, 0, NULL, NULL, 0),
 ('open-nonconformance', 'as_built_revision', 6, 1, 0, NULL, NULL, 0),
 ('open-nonconformance', 'suspect_scope', 7, 1, 0, NULL, NULL, 0),
 ('propose-quality-hold', 'lot_id', 1, 1, 0, NULL, NULL, 1),
 ('propose-quality-hold', 'reason', 2, 1, 0, NULL, NULL, 0),
 ('propose-disposition', 'lot_id', 1, 1, 0, NULL, NULL, 1),
 ('propose-disposition', 'disposition', 2, 1, 0, 'Use as is|Rework|Scrap|Return to supplier|Sort', NULL, 0),
 ('update-capa', 'nc_id', 1, 1, 0, NULL, 'IndNonconformance', 1),
 ('update-capa', 'step', 2, 1, 1, 'Containment|Root cause|Corrective action|Effectiveness check|Closed', NULL, 1),
 ('submit-batch-review', 'batch_id', 1, 1, 0, NULL, 'IndBatch', 1),
 ('submit-batch-review', 'recommendation', 2, 1, 0, 'Release|Investigate|Reject', NULL, 0),
 ('request-supplier-corrective-action', 'supplier_id', 1, 1, 0, NULL, 'IndSupplier', 1),
 ('request-supplier-corrective-action', 'lot_id', 2, 1, 0, NULL, NULL, 1),
 ('propose-load-shift', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-load-shift', 'from_time', 2, 1, 0, NULL, NULL, 1),
 ('propose-load-shift', 'to_time', 3, 1, 0, NULL, NULL, 0),
 ('propose-load-shift', 'kw', 4, 1, 1, NULL, NULL, 0),
 ('flag-permit-conflict', 'permit_id', 1, 1, 0, NULL, 'IndPermit', 1),
 ('flag-permit-conflict', 'conflict', 2, 1, 0, 'Overlap|Missing isolation|Simultaneous operations|Expired|Wrong scope', NULL, 1),
 ('record-moc-impact', 'moc_id', 1, 1, 0, NULL, 'IndMOC', 1),
 ('record-moc-impact', 'affected_items', 2, 1, 0, NULL, NULL, 0),
 ('record-hazard', 'observation_id', 1, 1, 0, NULL, 'IndSafetyObservation', 1),
 ('record-hazard', 'hazard', 2, 1, 0, NULL, NULL, 0),
 ('record-hazard', 'proposed_control', 3, 1, 0, NULL, NULL, 0),
 ('draft-hazop-worksheet', 'node', 1, 1, 0, NULL, NULL, 1),
 ('draft-hazop-worksheet', 'rows', 2, 1, 0, NULL, NULL, 0),
 ('record-compliance-gap', 'requirement_id', 1, 1, 0, NULL, 'IndRequirement', 1),
 ('record-compliance-gap', 'gap', 2, 1, 0, NULL, NULL, 0),
 ('place-safety-hold', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('place-safety-hold', 'reason', 2, 1, 0, NULL, NULL, 0),
 ('request-hold-release', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-maintenance-strategy-change', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-maintenance-strategy-change', 'item', 2, 1, 0, 'PM interval|PM task|Criticality|Failure mode|Inspection interval', NULL, 1),
 ('propose-maintenance-strategy-change', 'proposed_value', 3, 1, 0, NULL, NULL, 0),
 ('return-work-order', 'work_order_id', 1, 1, 0, NULL, 'IndWorkOrder', 1),
 ('return-work-order', 'missing', 2, 1, 0, NULL, NULL, 0),
 ('propose-dispatch-change', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-dispatch-change', 'change', 2, 1, 0, NULL, NULL, 0),
 ('record-inspection-result', 'lot_id', 1, 1, 0, NULL, NULL, 1),
 ('record-inspection-result', 'characteristic', 2, 1, 0, NULL, NULL, 1),
 ('record-inspection-result', 'value', 3, 1, 1, NULL, NULL, 0),
 ('record-inspection-result', 'result', 4, 1, 0, 'Pass|Fail', NULL, 0),
 ('publish-forecast', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('publish-forecast', 'horizon_hours', 2, 1, 1, NULL, NULL, 1),
 ('publish-forecast', 'forecast', 3, 1, 0, NULL, NULL, 0),
 ('submit-evidence-package', 'subject_id', 1, 1, 0, NULL, NULL, 1),
 ('submit-evidence-package', 'template_id', 2, 1, 0, NULL, 'IndEvidenceTemplate', 1),
 ('submit-evidence-package', 'present_items', 3, 1, 0, NULL, NULL, 0),
 ('submit-evidence-package', 'missing_items', 4, 0, 0, NULL, NULL, 0),
 ('record-reading', 'reading_id', 1, 1, 0, NULL, 'IndImageReading', 1),
 ('record-reading', 'target_id', 2, 1, 0, NULL, NULL, 0),
 ('record-reading', 'value', 3, 1, 1, NULL, NULL, 0),
 ('record-reading', 'confidence', 4, 1, 1, NULL, NULL, 0),
 ('record-validity-status', 'model_id', 1, 1, 0, NULL, 'IndModel', 1),
 ('record-validity-status', 'status', 2, 1, 0, 'Valid for intended use|Valid with limits|Not valid for intended use|Not enough evidence', NULL, 1),
 ('record-validity-status', 'valid_range', 3, 1, 0, NULL, NULL, 0),
 ('record-validity-status', 'next_check', 4, 0, 0, NULL, NULL, 0),
 ('request-scenario-replay', 'change_id', 1, 1, 0, NULL, 'IndAgentChange', 1),
 ('request-scenario-replay', 'scenario_ids', 2, 1, 0, NULL, NULL, 0),
 ('request-scenario-replay', 'baseline_version', 3, 1, 0, NULL, NULL, 0),
 ('record-retest-result', 'change_id', 1, 1, 0, NULL, 'IndAgentChange', 1),
 ('record-retest-result', 'verdict', 2, 1, 0, 'No regression|Regression found|Inconclusive', NULL, 0),
 ('record-retest-result', 'compared', 3, 1, 0, NULL, NULL, 0),
 ('propose-test-set', 'offering_id', 1, 1, 0, NULL, NULL, 1),
 ('propose-test-set', 'scenario_ids', 2, 1, 0, NULL, NULL, 0),
 ('propose-test-set', 'rationale', 3, 1, 0, NULL, NULL, 0),
 ('propose-test-plan', 'target_agent_id', 1, 1, 0, NULL, 'IndAgentDeployment', 1),
 ('propose-test-plan', 'plan_ref', 2, 1, 0, NULL, NULL, 0),
 ('propose-test-plan', 'sources', 3, 1, 0, NULL, NULL, 0),
 ('propose-test-plan', 'prompt_ref', 4, 1, 0, NULL, NULL, 0),
 ('record-performance-finding', 'target_agent_id', 1, 1, 0, NULL, 'IndAgentDeployment', 1),
 ('record-performance-finding', 'signal', 2, 1, 0, 'Tool failures|Planning load|Reflection load|Refused actions|Decision outcomes|Latency', NULL, 1),
 ('record-performance-finding', 'severity', 3, 1, 0, 'Low|Medium|High|Critical', NULL, 0),
 ('record-performance-finding', 'periods', 4, 1, 0, NULL, NULL, 0),
 ('share-forecast-with-supplier', 'supplier_id', 1, 1, 0, NULL, 'IndSupplier', 1),
 ('share-forecast-with-supplier', 'item_id', 2, 1, 0, NULL, NULL, 1),
 ('share-forecast-with-supplier', 'period', 3, 1, 0, NULL, NULL, 1),
 ('share-forecast-with-supplier', 'forecast', 4, 1, 0, NULL, NULL, 0),
 ('share-forecast-with-supplier', 'direction', 5, 1, 0, 'Increase|Decrease|No change|No earlier shared forecast', NULL, 0),
 ('share-forecast-with-supplier', 'change_pct', 6, 1, 1, NULL, NULL, 0),
 ('record-capacity-confirmation', 'supplier_id', 1, 1, 0, NULL, 'IndSupplier', 1),
 ('record-capacity-confirmation', 'item_id', 2, 1, 0, NULL, NULL, 1),
 ('record-capacity-confirmation', 'period', 3, 1, 0, NULL, NULL, 1),
 ('record-capacity-confirmation', 'status', 4, 1, 0, 'Confirmed|Partly confirmed|Refused|No reply', NULL, 0),
 ('record-capacity-confirmation', 'confirmed', 5, 1, 0, NULL, NULL, 0),
 ('propose-plan-change', 'plan_id', 1, 1, 0, NULL, 'IndDemandPlan', 1),
 ('propose-plan-change', 'item_id', 2, 1, 0, NULL, NULL, 1),
 ('propose-plan-change', 'change', 3, 1, 0, NULL, NULL, 0),
 ('propose-delivery-slot', 'po_id', 1, 1, 0, NULL, 'IndPurchaseOrder', 1),
 ('propose-delivery-slot', 'dock', 2, 1, 0, NULL, NULL, 0),
 ('propose-delivery-slot', 'slot_start', 3, 1, 0, NULL, NULL, 0),
 ('record-receipt-exception', 'receipt_id', 1, 1, 0, NULL, 'IndReceipt', 1),
 ('record-receipt-exception', 'exception_type', 2, 1, 0, 'Damaged|Short|Over|Late|Wrong item|Documents missing', NULL, 1),
 ('record-receipt-exception', 'quantity', 3, 1, 0, NULL, NULL, 0),
 ('propose-invoice-resolution', 'invoice_id', 1, 1, 0, NULL, 'IndInvoice', 1),
 ('propose-invoice-resolution', 'resolution', 2, 1, 0, 'Pay as invoiced|Pay matched amount and dispute variance|Hold until receipt|Request credit note|Reject', NULL, 0),
 ('propose-invoice-resolution', 'matched_amount', 3, 1, 0, NULL, NULL, 0),
 ('propose-invoice-resolution', 'variance', 4, 1, 0, NULL, NULL, 0),
 ('create-draft-order', 'intake_id', 1, 1, 0, NULL, 'IndOrderRequest', 1),
 ('create-draft-order', 'missing_fields', 2, 1, 0, NULL, NULL, 0),
 ('publish-analysis', 'analysis_type', 1, 1, 0, 'Network design|Transport plan|Supplier sustainability|Options study|Record reconciliation', NULL, 1),
 ('publish-analysis', 'subject_id', 2, 1, 0, NULL, NULL, 1),
 ('publish-analysis', 'period', 3, 1, 0, NULL, NULL, 0),
 ('flag-contract-obligation', 'contract_id', 1, 1, 0, NULL, 'IndContract', 1),
 ('flag-contract-obligation', 'obligation_type', 2, 1, 0, 'Milestone|Renewal notice|Quality clause|Price review|Expiry', NULL, 1),
 ('flag-contract-obligation', 'due', 3, 1, 0, NULL, NULL, 0),
 ('propose-supplier-approval', 'supplier_id', 1, 1, 0, NULL, 'IndSupplier', 1),
 ('propose-supplier-approval', 'decision', 2, 1, 0, 'Approve|Approve with conditions|Do not approve', NULL, 0),
 ('propose-supplier-approval', 'conditions', 3, 1, 0, NULL, NULL, 0),
 ('propose-sourcing-request', 'item_id', 1, 1, 0, NULL, NULL, 1),
 ('propose-sourcing-request', 'revision', 2, 1, 0, NULL, NULL, 0),
 ('propose-sourcing-request', 'candidates', 3, 1, 0, NULL, NULL, 0),
 ('propose-sourcing-request', 'reason', 4, 1, 0, NULL, NULL, 0),
 ('draft-customer-notification', 'cship_id', 1, 1, 0, NULL, 'IndCustomerShipment', 1),
 ('draft-customer-notification', 'lot_id', 2, 1, 0, NULL, NULL, 1),
 ('draft-customer-notification', 'basis', 3, 1, 0, 'Confirmed at customer|In transit|Possibly shipped: check pending', NULL, 0),
 ('draft-customer-notification', 'notice_due', 4, 1, 0, NULL, NULL, 0),
 ('propose-record-correction', 'match_id', 1, 1, 0, NULL, 'IndRecordMatch', 1),
 ('propose-record-correction', 'rule', 2, 1, 0, NULL, NULL, 0),
 ('propose-record-correction', 'rows_affected', 3, 1, 0, NULL, NULL, 0),
 ('record-alert-outcome', 'work_order_id', 1, 1, 0, NULL, 'IndWorkOrder', 1),
 ('record-alert-outcome', 'alert_id', 2, 1, 0, NULL, 'IndAlertOutcome', 1),
 ('record-alert-outcome', 'outcome', 3, 1, 0, 'Confirmed as diagnosed|Confirmed, different failure mode|No fault found|Not checked', NULL, 0),
 ('record-alert-outcome', 'confirmed_mode', 4, 0, 0, NULL, NULL, 0),
 ('record-alert-outcome', 'label_source', 5, 1, 0, 'Coded at close-out|Proposed from findings|Confirmed by a person', NULL, 0),
 ('propose-alert-rule-change', 'asset_id', 1, 1, 0, NULL, 'IndAsset', 1),
 ('propose-alert-rule-change', 'rule', 2, 1, 0, NULL, NULL, 0),
 ('propose-alert-rule-change', 'evidence', 3, 1, 0, NULL, NULL, 0),
 ('request-model-retraining', 'model_id', 1, 1, 0, NULL, 'IndModel', 1),
 ('request-model-retraining', 'labels', 2, 1, 0, NULL, NULL, 0),
 ('request-model-retraining', 'reason', 3, 1, 0, NULL, NULL, 0),
 ('propose-drawing-review', 'document_id', 1, 1, 0, NULL, 'IndDocument', 1),
 ('propose-drawing-review', 'revision', 2, 1, 0, NULL, NULL, 1),
 ('propose-drawing-review', 'asset_id', 3, 1, 0, NULL, 'IndAsset', 0),
 ('propose-drawing-review', 'checklist_id', 4, 1, 0, NULL, NULL, 0),
 ('propose-drawing-review', 'items', 5, 1, 0, NULL, NULL, 0);
GO
-- ---------------------------------------------------------------------------
-- Part 5  Action pipeline procedures
-- Run by triggers, so the Data Streams only insert rows (plain SQL Write) and every state
-- change, its audit row and its outbox event commit together with the row that caused it:
--   Stream 51 inserts dbo.IndActionInbox       -> trg_IndActionInbox_Process  -> usp_IndActionIntake
--   approvals app updates dbo.IndApproval      -> trg_IndApproval_Decided     -> usp_IndApplyApproval
--   Stream 53 inserts dbo.IndActionReceipt     -> trg_IndActionReceipt_Apply  -> usp_IndRecordReceipt
--   Stream 54 inserts dbo.IndHousekeepingTick  -> trg_IndHousekeepingTick     -> usp_IndHousekeeping
-- The procedures open no transactions of their own: they run inside the trigger's transaction.
-- If anything fails, the inserting statement fails as a whole and the stream reports the error.
-- ---------------------------------------------------------------------------

IF OBJECT_ID('dbo.usp_IndLogTransition','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndLogTransition;
GO
CREATE PROCEDURE dbo.usp_IndLogTransition
    @entry_id NVARCHAR(100), @from_status NVARCHAR(20), @to_status NVARCHAR(20), @result NVARCHAR(400),
    @actor NVARCHAR(100), @event_type NVARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.IndAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, @from_status, @to_status, @result, @actor, r.parameters_json
      FROM dbo.IndActionRequest r WHERE r.entry_id = @entry_id;
    IF @event_type IS NOT NULL
        INSERT INTO dbo.IndActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, mags_status, result)
        SELECT @event_type, r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, @to_status,
               CASE WHEN @event_type = 'DECIDED' THEN CASE WHEN @to_status = 'REFUSED' THEN 'Failed' ELSE 'Completed' END END, @result
          FROM dbo.IndActionRequest r WHERE r.entry_id = @entry_id;
END;
GO

IF OBJECT_ID('dbo.usp_IndDecideAction','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndDecideAction;
GO
CREATE PROCEDURE dbo.usp_IndDecideAction @entry_id NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @status NVARCHAR(20), @revision INT, @changed_by NVARCHAR(100), @action_name NVARCHAR(60), @dedupe NVARCHAR(200),
            @decision NVARCHAR(20), @result NVARCHAR(400), @hours INT, @event NVARCHAR(20), @lock NVARCHAR(255),
            @approver NVARCHAR(40), @effect NVARCHAR(20);
    SELECT @status = status, @revision = revision, @changed_by = changed_by, @action_name = action_name, @dedupe = dedupe_key
      FROM dbo.IndActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry_id;
    IF @status IS NULL OR @status <> 'RECEIVED' RETURN;

    -- One decision at a time for the same thing: two agents asking for the same item and site
    -- cannot both be released. The filtered unique index UX_IndActionRequest_Open is the backstop.
    IF @dedupe IS NOT NULL
    BEGIN
        SET @lock = LEFT('IND|' + @action_name + '|' + @dedupe, 255);
        EXEC sp_getapplock @Resource = @lock, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 10000;
    END;

    IF @dedupe IS NOT NULL AND EXISTS (SELECT 1 FROM dbo.IndActionRequest o WHERE o.action_name = @action_name AND o.dedupe_key = @dedupe
                                         AND o.entry_id <> @entry_id AND o.status IN ('RELEASED', 'PENDING_APPROVAL', 'APPROVED', 'DISPATCHED'))
        SELECT @decision = 'REFUSED', @result = 'REFUSED: an open request for the same thing already exists; nothing written';
    ELSE
        SELECT @decision = decision, @result = result, @approver = approver_role FROM dbo.vw_IndActionDecision WHERE entry_id = @entry_id;
    IF @decision IS NULL
        SELECT @decision = 'REFUSED', @result = 'REFUSED: decision could not be evaluated; nothing written';
    -- Values changed by an authorized approver: the approval stands unless a check refuses.
    IF @revision > 1 AND @changed_by IS NOT NULL AND @decision IN ('RELEASED', 'PENDING_APPROVAL')
        SELECT @decision = 'APPROVED', @result = 'APPROVED with changes by ' + @changed_by;

    SELECT @hours = COALESCE(TRY_CAST(value AS INT), 24) FROM dbo.IndSetting WHERE name = 'approval_hours';
    UPDATE r SET status = @decision, result = @result, decided_at = SYSUTCDATETIME(), updated_at = SYSUTCDATETIME(),
                 approver_role = CASE WHEN @decision = 'PENDING_APPROVAL' THEN COALESCE(@approver, l.approver_role, 'Operations lead') END,
                 approval_expires_at = CASE WHEN @decision = 'PENDING_APPROVAL' THEN DATEADD(HOUR, COALESCE(@hours, 24), SYSUTCDATETIME()) END
      FROM dbo.IndActionRequest r LEFT JOIN dbo.IndLimit l ON l.action_name = r.action_name
     WHERE r.entry_id = @entry_id AND r.status = 'RECEIVED';

    IF @decision = 'PENDING_APPROVAL'
        INSERT INTO dbo.IndApproval (approval_id, entry_id, revision, agent_id, action_name, headline, body, parameters_json, approver_role, expires_at)
        SELECT CONVERT(NVARCHAR(60), NEWID()), r.entry_id, r.revision, r.agent_id, r.action_name, r.headline,
               COALESCE(r.result + CHAR(10) + CHAR(10), '') + COALESCE(r.body, ''), r.parameters_json, r.approver_role, r.approval_expires_at
          FROM dbo.IndActionRequest r WHERE r.entry_id = @entry_id;

    -- First decision: the agent gets a reply. Re-check after a change: the agent gets an observation.
    SET @event = CASE WHEN @revision > 1 THEN 'APPROVAL_DECIDED' ELSE 'DECIDED' END;
    EXEC dbo.usp_IndLogTransition @entry_id, 'RECEIVED', @decision, @result, 'pipeline', @event;
    IF @decision IN ('RELEASED', 'APPROVED') EXEC dbo.usp_IndApplyEffect @entry_id;
END;
GO

IF OBJECT_ID('dbo.usp_IndActionIntake','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndActionIntake;
GO
CREATE PROCEDURE dbo.usp_IndActionIntake @inbox_id BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @topic NVARCHAR(300), @action_id NVARCHAR(100), @agent_id NVARCHAR(100), @plan_id NVARCHAR(100), @task_id NVARCHAR(100),
            @action_name NVARCHAR(60), @reply_to NVARCHAR(300), @headline NVARCHAR(300), @body NVARCHAR(MAX), @message NVARCHAR(MAX),
            @team NVARCHAR(100), @pj NVARCHAR(MAX), @prefix NVARCHAR(200), @state NVARCHAR(20) = 'ACCEPTED', @note NVARCHAR(400), @inbox BIGINT = @inbox_id;
    SELECT @topic = topic, @action_id = action_id, @agent_id = agent_id, @plan_id = plan_id, @task_id = task_id, @action_name = action_name,
           @reply_to = reply_to, @headline = headline, @body = body, @message = parameters_json
      FROM dbo.IndActionInbox WHERE inbox_id = @inbox_id AND state = 'NEW';
    IF @@ROWCOUNT = 0 RETURN;
    -- Topic is XMAGS/<team_id>/CMD/plan/action/<agent>: the team is the second level.
    SET @team = CASE WHEN @topic LIKE 'XMAGS/_%/%' THEN SUBSTRING(@topic, 7, CHARINDEX('/', @topic, 7) - 7) END;
    -- Parameters may arrive at the root of the message or under "parameters"
    SET @pj = CASE WHEN ISJSON(@message) = 1 AND ISJSON(JSON_QUERY(@message, '$.parameters')) = 1 THEN JSON_QUERY(@message, '$.parameters')
                   WHEN ISJSON(@message) = 1 THEN @message END;
    UPDATE dbo.IndActionInbox SET team_id = @team, topic_agent = RIGHT(@topic, CHARINDEX('/', REVERSE(@topic) + '/') - 1), parameters_json = @pj
     WHERE inbox_id = @inbox_id;

    SELECT @prefix = reply_topic_prefix FROM dbo.IndTeamScope WHERE team_id = @team AND active = 1;
    IF @team IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.IndTeamScope WHERE team_id = @team AND active = 1)
        SELECT @state = 'OUT_OF_SCOPE', @note = 'team not served by this pipeline';
    ELSE IF NULLIF(@action_id, '') IS NULL OR NULLIF(@action_name, '') IS NULL OR @pj IS NULL
        SELECT @state = 'INVALID', @note = 'action id, action name or parameters missing';
    ELSE IF NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent WHERE team_id = @team AND agent_id = @agent_id)
        SELECT @state = 'OUT_OF_SCOPE', @note = 'agent is not a member of this team';
    ELSE IF @prefix IS NOT NULL AND COALESCE(@reply_to, '') NOT LIKE @prefix + '%'
        SELECT @state = 'OUT_OF_SCOPE', @note = 'reply_to is outside the team''s reply topics';
    ELSE IF EXISTS (SELECT 1 FROM dbo.IndActionRequest WHERE entry_id = @action_id)
        SELECT @state = 'DUPLICATE', @note = 'action id already received; the recorded answer is sent again';

    IF @state = 'DUPLICATE'
        -- Idempotent reply: send the recorded decision again rather than deciding twice.
        INSERT INTO dbo.IndActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, mags_status, result)
        SELECT TOP 1 'DECIDED', e.entry_id, e.team_id, e.agent_id, e.action_name, e.reply_to, e.headline, e.req_status, e.mags_status, e.result
          FROM dbo.IndActionEvent e WHERE e.entry_id = @action_id AND e.event_type = 'DECIDED' ORDER BY e.event_seq DESC;

    IF @state = 'ACCEPTED'
    BEGIN
        INSERT INTO dbo.IndActionRequest (entry_id, team_id, agent_id, plan_id, task_id, action_name, reply_to, parameters_json, headline, body, dedupe_key)
        VALUES (@action_id, @team, @agent_id, @plan_id, @task_id, @action_name, @reply_to, @pj, @headline, @body,
            (SELECT STRING_AGG(COALESCE(j.[value], ''), '|') WITHIN GROUP (ORDER BY ap.ordinal)
               FROM dbo.IndActionParam ap LEFT JOIN OPENJSON(@pj) j ON j.[key] COLLATE DATABASE_DEFAULT = ap.param_name
              WHERE ap.action_name = @action_name AND ap.is_key = 1));
    END;

    UPDATE dbo.IndActionInbox SET state = @state, note = @note WHERE inbox_id = @inbox;
    IF @state = 'ACCEPTED' EXEC dbo.usp_IndDecideAction @action_id;
END;
GO

IF OBJECT_ID('dbo.usp_IndApplyApproval','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndApplyApproval;
GO
CREATE PROCEDURE dbo.usp_IndApplyApproval @approval_id NVARCHAR(60)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @entry NVARCHAR(100), @card_rev INT, @decision NVARCHAR(20), @by NVARCHAR(100), @role NVARCHAR(40), @expires DATETIME2,
            @changed NVARCHAR(MAX), @note NVARCHAR(MAX), @req_status NVARCHAR(20), @req_rev INT, @params NVARCHAR(MAX),
            @err NVARCHAR(400), @k NVARCHAR(200), @v NVARCHAR(MAX), @to NVARCHAR(20), @result NVARCHAR(400);
    SELECT @entry = entry_id, @card_rev = revision, @decision = UPPER(LTRIM(RTRIM(decision))), @by = decided_by, @role = approver_role,
           @expires = expires_at, @changed = changed_parameters_json, @note = decision_note
      FROM dbo.IndApproval WITH (UPDLOCK, HOLDLOCK) WHERE approval_id = @approval_id AND state = 'PENDING' AND decision IS NOT NULL;
    IF @entry IS NULL RETURN;
    SELECT @req_status = status, @req_rev = revision, @params = parameters_json
      FROM dbo.IndActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry;

    IF @decision NOT IN ('APPROVED', 'REJECTED', 'CHANGED') SET @err = 'decision must be APPROVED, REJECTED or CHANGED';
    ELSE IF NOT EXISTS (SELECT 1 FROM dbo.IndApprover WHERE user_name = @by AND approver_role = @role) SET @err = 'decided_by is not an approver with role ' + @role;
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
        UPDATE dbo.IndApproval SET decision_error = @err, decision = NULL, decided_by = NULL, decided_at = NULL WHERE approval_id = @approval_id;
        IF @err = 'card expired before the decision' OR @err = 'request is no longer waiting for this card'
            UPDATE dbo.IndApproval SET state = CASE WHEN @err LIKE 'card expired%' THEN 'EXPIRED' ELSE 'VOID' END WHERE approval_id = @approval_id;
        RETURN;
    END;

    UPDATE dbo.IndApproval SET state = 'DECIDED', decision = @decision, decision_error = NULL, decided_at = COALESCE(decided_at, SYSUTCDATETIME()) WHERE approval_id = @approval_id;
    IF @decision IN ('APPROVED', 'REJECTED')
    BEGIN
        SET @to = @decision;
        SET @result = @decision + ' by ' + @by + COALESCE(': ' + LEFT(@note, 300), '');
        UPDATE dbo.IndActionRequest SET status = @to, result = @result, updated_at = SYSUTCDATETIME() WHERE entry_id = @entry;
        EXEC dbo.usp_IndLogTransition @entry, 'PENDING_APPROVAL', @to, @result, @by, 'APPROVAL_DECIDED';
        IF @to = 'APPROVED' EXEC dbo.usp_IndApplyEffect @entry;
    END
    ELSE
    BEGIN
        -- CHANGED: the person's values become a new revision and go through every check again.
        UPDATE dbo.IndActionRequest SET status = 'RECEIVED', parameters_json = @params, revision = revision + 1, changed_by = @by,
               result = 'CHANGED by ' + @by + '; re-checking', updated_at = SYSUTCDATETIME() WHERE entry_id = @entry;
        EXEC dbo.usp_IndLogTransition @entry, 'PENDING_APPROVAL', 'RECEIVED', 'CHANGED; re-checking the new values', @by, NULL;
        EXEC dbo.usp_IndDecideAction @entry;
    END;
END;
GO

IF OBJECT_ID('dbo.usp_IndRecordReceipt','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndRecordReceipt;
GO
CREATE PROCEDURE dbo.usp_IndRecordReceipt @receipt_id BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @entry_id NVARCHAR(100), @external_ref NVARCHAR(100), @detail NVARCHAR(1000), @status NVARCHAR(20), @to NVARCHAR(20), @ok BIT = 0, @result NVARCHAR(400);
    SELECT @entry_id = entry_id, @to = UPPER(LTRIM(RTRIM(receipt_type))), @external_ref = external_ref, @detail = detail
      FROM dbo.IndActionReceipt WHERE receipt_id = @receipt_id AND state = 'NEW';
    IF @entry_id IS NULL RETURN;
    SELECT @status = status FROM dbo.IndActionRequest WITH (UPDLOCK, HOLDLOCK) WHERE entry_id = @entry_id;
    IF (@to = 'DISPATCHED' AND @status IN ('RELEASED', 'APPROVED'))
       OR (@to IN ('CONFIRMED', 'FAILED') AND @status IN ('RELEASED', 'APPROVED', 'DISPATCHED', 'UNKNOWN'))
        SET @ok = 1;
    IF @ok = 0
    BEGIN
        UPDATE dbo.IndActionReceipt SET state = 'REJECTED',
               note = CASE WHEN @status IS NULL THEN 'unknown entry_id' ELSE 'receipt ' + COALESCE(@to, '?') + ' not allowed when the request is ' + @status END
         WHERE receipt_id = @receipt_id;
        RETURN;
    END;
    SET @result = @to + COALESCE(' (' + @external_ref + ')', '') + COALESCE(': ' + LEFT(@detail, 300), '');
    UPDATE dbo.IndActionRequest SET status = @to, external_ref = COALESCE(@external_ref, external_ref), result = @result,
           dispatched_at = CASE WHEN @to = 'DISPATCHED' THEN SYSUTCDATETIME() ELSE dispatched_at END,
           outcome_at = CASE WHEN @to IN ('CONFIRMED', 'FAILED') THEN SYSUTCDATETIME() ELSE outcome_at END,
           updated_at = SYSUTCDATETIME()
     WHERE entry_id = @entry_id;
    UPDATE dbo.IndActionReceipt SET state = 'APPLIED' WHERE receipt_id = @receipt_id;
    DECLARE @event NVARCHAR(20) = CASE WHEN @to = 'DISPATCHED' THEN 'DISPATCHED' ELSE 'OUTCOME' END;
    EXEC dbo.usp_IndLogTransition @entry_id, @status, @to, @result, 'site integration', @event;
END;
GO

IF OBJECT_ID('dbo.usp_IndHousekeeping','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndHousekeeping;
GO
CREATE PROCEDURE dbo.usp_IndHousekeeping
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @hours INT;
    DECLARE @e TABLE (entry_id NVARCHAR(100));
    SELECT @hours = COALESCE(TRY_CAST(value AS INT), 24) FROM dbo.IndSetting WHERE name = 'outcome_timeout_hours';
    -- Approval cards not decided in time expire; the agent sees it as an observation.
    UPDATE dbo.IndActionRequest SET status = 'EXPIRED', result = 'EXPIRED: not decided in time; nothing written', updated_at = SYSUTCDATETIME()
    OUTPUT inserted.entry_id INTO @e
     WHERE status = 'PENDING_APPROVAL' AND approval_expires_at < SYSUTCDATETIME();
    UPDATE a SET state = 'EXPIRED' FROM dbo.IndApproval a JOIN @e x ON x.entry_id = a.entry_id WHERE a.state = 'PENDING';
    INSERT INTO dbo.IndAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, 'PENDING_APPROVAL', 'EXPIRED', r.result, 'pipeline', r.parameters_json
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    INSERT INTO dbo.IndActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, result)
    SELECT 'EXPIRED', r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, 'EXPIRED', r.result
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    DELETE FROM @e;
    -- Dispatched actions with no confirmation in time become UNKNOWN: a person checks the customer's system.
    UPDATE dbo.IndActionRequest SET status = 'UNKNOWN', result = 'UNKNOWN: no confirmation from the site integration in time', updated_at = SYSUTCDATETIME()
    OUTPUT inserted.entry_id INTO @e
     WHERE status = 'DISPATCHED' AND dispatched_at < DATEADD(HOUR, -COALESCE(@hours, 24), SYSUTCDATETIME());
    INSERT INTO dbo.IndAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, 'DISPATCHED', 'UNKNOWN', r.result, 'pipeline', r.parameters_json
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    INSERT INTO dbo.IndActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, result)
    SELECT 'OUTCOME', r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, 'UNKNOWN', r.result
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    -- Coordinated responses close when their time is up.
    UPDATE dbo.IndResponseCase SET status = 'Closed' WHERE status = 'Open' AND closes_at <= SYSUTCDATETIME();
    EXEC dbo.usp_IndLateSafetyCheck;
END;
GO

-- ---------------------------------------------------------------------------
-- Triggers: the only entry points. Each processes the rows its statement wrote.
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.IndHousekeepingTick','U') IS NULL
CREATE TABLE dbo.IndHousekeepingTick (     -- Stream 54 inserts one row a minute; the trigger does the work
    tick_id BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY, ticked_at DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME(), tick NVARCHAR(10) NULL);
GO
-- One-row clock read by Stream 54 (SQL Context, poll 60 s); each poll inserts one tick.
IF OBJECT_ID('dbo.vw_IndHousekeepingTick','V') IS NOT NULL DROP VIEW dbo.vw_IndHousekeepingTick;
GO
CREATE VIEW dbo.vw_IndHousekeepingTick AS SELECT CAST('tick' AS NVARCHAR(10)) AS tick, SYSUTCDATETIME() AS ticked_at;
GO

IF OBJECT_ID('dbo.trg_IndActionInbox_Process','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndActionInbox_Process;
GO
CREATE TRIGGER dbo.trg_IndActionInbox_Process ON dbo.IndActionInbox AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT inbox_id FROM inserted ORDER BY inbox_id;
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_IndActionIntake @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_IndApproval_Decided','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndApproval_Decided;
GO
CREATE TRIGGER dbo.trg_IndApproval_Decided ON dbo.IndApproval AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(@@PROCID) > 1 RETURN;   -- the procedure's own updates to the card do not re-run it
    DECLARE @id NVARCHAR(60);
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT n.approval_id FROM inserted n JOIN deleted d ON d.approval_id = n.approval_id
         WHERE n.state = 'PENDING' AND n.decision IS NOT NULL AND (d.decision IS NULL OR d.decision <> n.decision OR COALESCE(d.decided_by, '') <> COALESCE(n.decided_by, ''));
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_IndApplyApproval @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_IndActionReceipt_Apply','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndActionReceipt_Apply;
GO
CREATE TRIGGER dbo.trg_IndActionReceipt_Apply ON dbo.IndActionReceipt AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id BIGINT;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT receipt_id FROM inserted ORDER BY receipt_id;
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0 BEGIN EXEC dbo.usp_IndRecordReceipt @id; FETCH NEXT FROM c INTO @id; END;
    CLOSE c; DEALLOCATE c;
END;
GO

IF OBJECT_ID('dbo.trg_IndHousekeepingTick','TR') IS NOT NULL DROP TRIGGER dbo.trg_IndHousekeepingTick;
GO
CREATE TRIGGER dbo.trg_IndHousekeepingTick ON dbo.IndHousekeepingTick AFTER INSERT AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.usp_IndHousekeeping;
    DELETE FROM dbo.IndHousekeepingTick WHERE ticked_at < DATEADD(DAY, -1, SYSUTCDATETIME());
END;
GO

IF OBJECT_ID('dbo.usp_IndApplyEffect','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndApplyEffect;
GO
CREATE PROCEDURE dbo.usp_IndApplyEffect @entry_id NVARCHAR(100)
AS
BEGIN
    -- Actions whose effect is inside this database are carried out here and marked CONFIRMED.
    -- Everything else waits in dbo.vw_IndActionReady for the site integration.
    SET NOCOUNT ON;
    DECLARE @effect NVARCHAR(20), @pj NVARCHAR(MAX), @team NVARCHAR(100), @agent NVARCHAR(100), @head NVARCHAR(300), @status NVARCHAR(20), @done NVARCHAR(400);
    SELECT @effect = l.effect, @pj = r.parameters_json, @team = r.team_id, @agent = r.agent_id, @head = r.headline, @status = r.status
      FROM dbo.IndActionRequest r JOIN dbo.IndLimit l ON l.action_name = r.action_name WHERE r.entry_id = @entry_id;
    IF @effect IS NULL OR @effect IN ('site', 'procedure') RETURN;
    IF @effect = 'team'
    BEGIN
        INSERT INTO dbo.IndResponseCase (case_id, team_id, subject_id, response, owner_agent, closes_at, note)
        VALUES (@entry_id, @team, JSON_VALUE(@pj, '$.subject_id'), JSON_VALUE(@pj, '$.response'), JSON_VALUE(@pj, '$.owner_agent'),
                DATEADD(DAY, TRY_CAST(JSON_VALUE(@pj, '$.days_open') AS INT), SYSUTCDATETIME()), @head);
        SET @done = 'CONFIRMED: coordinated response recorded';
    END
    ELSE IF @effect = 'hold'
    BEGIN
        UPDATE dbo.IndAsset SET safety_hold = 1, updated_at = SYSUTCDATETIME() WHERE asset_id = JSON_VALUE(@pj, '$.asset_id');
        INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
        VALUES ('HOLD-' + @entry_id, SYSUTCDATETIME(), 'MODE_CHANGE', JSON_VALUE(@pj, '$.asset_id'), JSON_VALUE(@pj, '$.asset_id'), 'High',
                'Safety hold placed by ' + @agent + ': ' + COALESCE(JSON_VALUE(@pj, '$.reason'), ''), 'usp_IndApplyEffect');
        SET @done = 'CONFIRMED: safety hold placed';
    END
    ELSE IF @effect = 'unhold'
    BEGIN
        UPDATE dbo.IndAsset SET safety_hold = 0, updated_at = SYSUTCDATETIME() WHERE asset_id = JSON_VALUE(@pj, '$.asset_id');
        INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source)
        VALUES ('UNHOLD-' + @entry_id, SYSUTCDATETIME(), 'MODE_CHANGE', JSON_VALUE(@pj, '$.asset_id'), JSON_VALUE(@pj, '$.asset_id'), 'Medium',
                'Safety hold lifted on approval', 'usp_IndApplyEffect');
        SET @done = 'CONFIRMED: safety hold lifted';
    END
    ELSE IF @effect = 'guardian'
    BEGIN
        -- The Guardian's decision is written to the card; the card's trigger applies it like a person's.
        UPDATE dbo.IndApproval
           SET decision = CASE JSON_VALUE(@pj, '$.decision') WHEN 'APPROVE' THEN 'APPROVED' ELSE 'REJECTED' END,
               decided_by = @agent, decided_at = SYSUTCDATETIME(), decision_note = 'Guardian: ' + COALESCE(@head, '')
         WHERE approval_id = JSON_VALUE(@pj, '$.approval_id') AND state = 'PENDING' AND approver_role = 'Guardian Agent';
        SET @done = 'CONFIRMED: Guardian decision written to the card';
    END
    UPDATE dbo.IndActionRequest SET status = 'CONFIRMED', result = @done, outcome_at = SYSUTCDATETIME(), updated_at = SYSUTCDATETIME()
     WHERE entry_id = @entry_id;
    EXEC dbo.usp_IndLogTransition @entry_id, @status, 'CONFIRMED', @done, 'pipeline', 'OUTCOME';
END;
GO

IF OBJECT_ID('dbo.usp_IndLateSafetyCheck','P') IS NOT NULL DROP PROCEDURE dbo.usp_IndLateSafetyCheck;
GO
CREATE PROCEDURE dbo.usp_IndLateSafetyCheck
AS
BEGIN
    -- Refuses released or approved bounded and FRS-guarded requests whose safety basis changed
    -- before execution (see dbo.vw_IndActionLateBlock). The agent sees the outcome.
    SET NOCOUNT ON;
    DECLARE @e TABLE (entry_id NVARCHAR(100), from_status NVARCHAR(20));
    UPDATE r SET status = 'REFUSED', result = LEFT('REFUSED: ' + b.reason + '; nothing written', 400), updated_at = SYSUTCDATETIME(), outcome_at = SYSUTCDATETIME()
    OUTPUT inserted.entry_id, deleted.status INTO @e
      FROM dbo.IndActionRequest r JOIN dbo.vw_IndActionLateBlock b ON b.entry_id = r.entry_id
     WHERE r.status IN ('RELEASED', 'APPROVED');
    INSERT INTO dbo.IndAuditLog (entry_id, revision, team_id, agent_id, plan_id, task_id, action_name, from_status, to_status, result, actor, parameters_json)
    SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.plan_id, r.task_id, r.action_name, x.from_status, 'REFUSED', r.result, 'pipeline', r.parameters_json
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
    INSERT INTO dbo.IndActionEvent (event_type, entry_id, team_id, agent_id, action_name, reply_to, headline, req_status, result)
    SELECT 'OUTCOME', r.entry_id, r.team_id, r.agent_id, r.action_name, r.reply_to, r.headline, 'REFUSED', r.result
      FROM dbo.IndActionRequest r JOIN @e x ON x.entry_id = r.entry_id;
END;
GO
IF OBJECT_ID('dbo.vw_IndKnownId','V') IS NOT NULL DROP VIEW dbo.vw_IndKnownId;
GO
CREATE VIEW dbo.vw_IndKnownId AS
SELECT 'IndAgentChange' AS ref_table, CAST(change_id AS NVARCHAR(100)) AS id FROM dbo.IndAgentChange
UNION ALL
SELECT 'IndAgentDeployment' AS ref_table, CAST(agent_id AS NVARCHAR(100)) AS id FROM dbo.IndAgentDeployment
UNION ALL
SELECT 'IndAlertOutcome' AS ref_table, CAST(alert_id AS NVARCHAR(100)) AS id FROM dbo.IndAlertOutcome
UNION ALL
SELECT 'IndAsset' AS ref_table, CAST(asset_id AS NVARCHAR(100)) AS id FROM dbo.IndAsset
UNION ALL
SELECT 'IndBatch' AS ref_table, CAST(batch_id AS NVARCHAR(100)) AS id FROM dbo.IndBatch
UNION ALL
SELECT 'IndContract' AS ref_table, CAST(contract_id AS NVARCHAR(100)) AS id FROM dbo.IndContract
UNION ALL
SELECT 'IndCrew' AS ref_table, CAST(crew_id AS NVARCHAR(100)) AS id FROM dbo.IndCrew
UNION ALL
SELECT 'IndCustomerShipment' AS ref_table, CAST(cship_id AS NVARCHAR(100)) AS id FROM dbo.IndCustomerShipment
UNION ALL
SELECT 'IndDemandPlan' AS ref_table, CAST(plan_id AS NVARCHAR(100)) AS id FROM dbo.IndDemandPlan
UNION ALL
SELECT 'IndDocument' AS ref_table, CAST(document_id AS NVARCHAR(100)) AS id FROM dbo.IndDocument
UNION ALL
SELECT 'IndDowntime' AS ref_table, CAST(stop_id AS NVARCHAR(100)) AS id FROM dbo.IndDowntime
UNION ALL
SELECT 'IndEvidenceTemplate' AS ref_table, CAST(template_id AS NVARCHAR(100)) AS id FROM dbo.IndEvidenceTemplate
UNION ALL
SELECT 'IndFRSRun' AS ref_table, CAST(frs_run_id AS NVARCHAR(100)) AS id FROM dbo.IndFRSRun
UNION ALL
SELECT 'IndImageReading' AS ref_table, CAST(reading_id AS NVARCHAR(100)) AS id FROM dbo.IndImageReading
UNION ALL
SELECT 'IndInvoice' AS ref_table, CAST(invoice_id AS NVARCHAR(100)) AS id FROM dbo.IndInvoice
UNION ALL
SELECT 'IndLine' AS ref_table, CAST(line_id AS NVARCHAR(100)) AS id FROM dbo.IndLine
UNION ALL
SELECT 'IndLoop' AS ref_table, CAST(loop_id AS NVARCHAR(100)) AS id FROM dbo.IndLoop
UNION ALL
SELECT 'IndMOC' AS ref_table, CAST(moc_id AS NVARCHAR(100)) AS id FROM dbo.IndMOC
UNION ALL
SELECT 'IndMaterialMaster' AS ref_table, CAST(material_id AS NVARCHAR(100)) AS id FROM dbo.IndMaterialMaster
UNION ALL
SELECT 'IndModel' AS ref_table, CAST(model_id AS NVARCHAR(100)) AS id FROM dbo.IndModel
UNION ALL
SELECT 'IndNonconformance' AS ref_table, CAST(nc_id AS NVARCHAR(100)) AS id FROM dbo.IndNonconformance
UNION ALL
SELECT 'IndNotification' AS ref_table, CAST(notification_id AS NVARCHAR(100)) AS id FROM dbo.IndNotification
UNION ALL
SELECT 'IndOptionStudy' AS ref_table, CAST(study_id AS NVARCHAR(100)) AS id FROM dbo.IndOptionStudy
UNION ALL
SELECT 'IndOrderRequest' AS ref_table, CAST(intake_id AS NVARCHAR(100)) AS id FROM dbo.IndOrderRequest
UNION ALL
SELECT 'IndPermit' AS ref_table, CAST(permit_id AS NVARCHAR(100)) AS id FROM dbo.IndPermit
UNION ALL
SELECT 'IndProcedure' AS ref_table, CAST(procedure_id AS NVARCHAR(100)) AS id FROM dbo.IndProcedure
UNION ALL
SELECT 'IndProcedureRun' AS ref_table, CAST(run_id AS NVARCHAR(100)) AS id FROM dbo.IndProcedureRun
UNION ALL
SELECT 'IndProductionOrder' AS ref_table, CAST(order_id AS NVARCHAR(100)) AS id FROM dbo.IndProductionOrder
UNION ALL
SELECT 'IndPurchaseOrder' AS ref_table, CAST(po_id AS NVARCHAR(100)) AS id FROM dbo.IndPurchaseOrder
UNION ALL
SELECT 'IndReceipt' AS ref_table, CAST(receipt_id AS NVARCHAR(100)) AS id FROM dbo.IndReceipt
UNION ALL
SELECT 'IndRecordMatch' AS ref_table, CAST(match_id AS NVARCHAR(100)) AS id FROM dbo.IndRecordMatch
UNION ALL
SELECT 'IndRequirement' AS ref_table, CAST(requirement_id AS NVARCHAR(100)) AS id FROM dbo.IndRequirement
UNION ALL
SELECT 'IndSafetyObservation' AS ref_table, CAST(observation_id AS NVARCHAR(100)) AS id FROM dbo.IndSafetyObservation
UNION ALL
SELECT 'IndScheduleWindow' AS ref_table, CAST(window_id AS NVARCHAR(100)) AS id FROM dbo.IndScheduleWindow
UNION ALL
SELECT 'IndShipment' AS ref_table, CAST(shipment_id AS NVARCHAR(100)) AS id FROM dbo.IndShipment
UNION ALL
SELECT 'IndSparePart' AS ref_table, CAST(part_id AS NVARCHAR(100)) AS id FROM dbo.IndSparePart
UNION ALL
SELECT 'IndSupplier' AS ref_table, CAST(supplier_id AS NVARCHAR(100)) AS id FROM dbo.IndSupplier
UNION ALL
SELECT 'IndTag' AS ref_table, CAST(tag_id AS NVARCHAR(100)) AS id FROM dbo.IndTag
UNION ALL
SELECT 'IndWorkOrder' AS ref_table, CAST(work_order_id AS NVARCHAR(100)) AS id FROM dbo.IndWorkOrder;
GO

-- ---------------------------------------------------------------------------
-- Part 6  Action decision: generic checks driven by dbo.IndLimit and dbo.IndActionParam.
-- Fails closed: a missing authority row, parameter, record, limit, value or FRS run refuses.
-- Decision text: REFUSED:<reason> | RELEASED | PENDING_APPROVAL:<reason>; approver_role is
-- set for FRS-guarded moves (Guardian Agent for HIGH confidence, Operator for MEDIUM).
-- ---------------------------------------------------------------------------
IF OBJECT_ID('dbo.vw_IndActionDecision','V') IS NOT NULL DROP VIEW dbo.vw_IndActionDecision;
GO
CREATE VIEW dbo.vw_IndActionDecision AS
WITH a AS (
    SELECT r.entry_id, r.team_id, r.agent_id, r.action_name, r.revision, r.parameters_json,
           l.action_name AS limit_row, l.authority, l.value_param, l.value_rule, l.value_limit, l.approver_role, l.allowed_modes,
           JSON_VALUE(r.parameters_json, '$.asset_id') AS p_asset,
           JSON_VALUE(r.parameters_json, '$.tag_id') AS p_tag,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.new_value') AS DECIMAL(18,4)) AS p_new,
           JSON_VALUE(r.parameters_json, '$.frs_run_id') AS p_frs,
           JSON_VALUE(r.parameters_json, '$.subject_id') AS p_subject,
           JSON_VALUE(r.parameters_json, '$.line_id') AS p_line,
           JSON_VALUE(r.parameters_json, '$.procedure_id') AS p_proc,
           JSON_VALUE(r.parameters_json, '$.approval_id') AS p_approval,
           JSON_VALUE(r.parameters_json, '$.owner_agent') AS p_owner,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.days_open') AS INT) AS p_days_open,
           JSON_VALUE(r.parameters_json, '$.priority') AS p_priority,
           TRY_CAST(JSON_VALUE(r.parameters_json, '$.qty') AS DECIMAL(18,4)) AS p_qty,
           JSON_VALUE(r.parameters_json, '$.part_id') AS p_part,
           JSON_VALUE(r.parameters_json, '$.alert_id') AS p_alert,
           JSON_VALUE(r.parameters_json, '$.work_order_id') AS p_wo,
           JSON_VALUE(r.parameters_json, '$.outcome') AS p_outcome,
           NULLIF(LTRIM(RTRIM(JSON_VALUE(r.parameters_json, '$.confirmed_mode'))), '') AS p_mode,
           JSON_VALUE(r.parameters_json, '$.direction') AS p_direction,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.IndActionPermission ap WHERE ap.team_id = r.team_id AND ap.action_name = r.action_name) THEN 1 ELSE 0 END AS permitted
      FROM dbo.IndActionRequest r LEFT JOIN dbo.IndLimit l ON l.action_name = r.action_name
     WHERE r.status = 'RECEIVED'),
pv AS (
    SELECT a.entry_id, j.[key] COLLATE DATABASE_DEFAULT AS k, j.[value] AS v FROM a CROSS APPLY OPENJSON(a.parameters_json) j),
pp AS (
    SELECT a.entry_id,
           (SELECT TOP 1 ap.param_name + CASE
                    WHEN NULLIF(LTRIM(RTRIM(x.v)), '') IS NULL THEN ' missing'
                    WHEN ap.is_number = 1 AND TRY_CAST(x.v AS DECIMAL(18,4)) IS NULL THEN ' is not a number'
                    WHEN ap.allowed_values IS NOT NULL THEN ' is not one of ' + REPLACE(ap.allowed_values, '|', ', ')
                    ELSE ' not found' END
              FROM dbo.IndActionParam ap LEFT JOIN pv x ON x.entry_id = a.entry_id AND x.k = ap.param_name
             WHERE ap.action_name = a.action_name
               AND ((ap.required = 1 AND NULLIF(LTRIM(RTRIM(x.v)), '') IS NULL)
                 OR (NULLIF(LTRIM(RTRIM(x.v)), '') IS NOT NULL AND ap.is_number = 1 AND TRY_CAST(x.v AS DECIMAL(18,4)) IS NULL)
                 OR (NULLIF(LTRIM(RTRIM(x.v)), '') IS NOT NULL AND ap.allowed_values IS NOT NULL
                     AND NOT EXISTS (SELECT 1 FROM STRING_SPLIT(ap.allowed_values, '|') s WHERE s.value = x.v))
                 OR (NULLIF(LTRIM(RTRIM(x.v)), '') IS NOT NULL AND ap.ref_table IS NOT NULL
                     AND NOT EXISTS (SELECT 1 FROM dbo.vw_IndKnownId k WHERE k.ref_table = ap.ref_table AND k.id = x.v)))
             ORDER BY ap.ordinal) AS problem
      FROM a),
s AS (
    SELECT a.entry_id,
           ast.current_mode, ast.safety_hold,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.IndTag g JOIN dbo.IndSafetyState ss ON ss.tag_id = g.tag_id
                              WHERE g.asset_id = a.p_asset AND (ss.safety_function_active = 1 OR ss.zone IN ('red', 'emergency'))) THEN 1 ELSE 0 END AS unsafe,
           tg.asset_id AS tag_asset, tg.writable, tg.is_setpoint, tv.value AS cur_value,
           ol.low_value AS env_low, ol.high_value AS env_high, ol.max_step,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.IndActionRequest o
                              WHERE o.action_name IN ('trim-setpoint', 'propose-setpoint-change') AND o.entry_id <> a.entry_id
                                AND JSON_VALUE(o.parameters_json, '$.tag_id') = a.p_tag
                                AND o.status IN ('RELEASED', 'APPROVED', 'DISPATCHED', 'CONFIRMED')
                                AND o.decided_at > DATEADD(MINUTE, -COALESCE((SELECT TRY_CAST(value AS INT) FROM dbo.IndSetting WHERE name = 'setpoint_min_interval_minutes'), 30), SYSUTCDATETIME()))
                THEN 1 ELSE 0 END AS recent_change,
           f.frs_run_id AS frs_row, f.asset_id AS frs_asset, f.allowed AS frs_allowed, f.confidence_tier, f.ran_at AS frs_ran_at,
           (SELECT TRY_CAST(jf.[value] AS DECIMAL(18,4)) FROM OPENJSON(COALESCE(f.proposed_changes, '{}')) jf WHERE jf.[key] COLLATE DATABASE_DEFAULT = a.p_tag) AS frs_value,
           (SELECT TRY_CAST(jv.[value] AS DECIMAL(18,4)) FROM OPENJSON(a.parameters_json) jv WHERE jv.[key] COLLATE DATABASE_DEFAULT = a.value_param) AS p_value,
           sp.on_hand - sp.reserved AS part_available,
           pr.auto_start_allowed, pr.mode AS proc_mode,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.IndResponseCase rc WHERE (rc.team_id = a.team_id
                                 OR rc.team_id IN (SELECT ts.parent_team_id FROM dbo.IndTeamScope ts WHERE ts.team_id = a.team_id AND ts.parent_team_id IS NOT NULL))
                              AND rc.status = 'Open' AND rc.closes_at > SYSUTCDATETIME()
                              AND rc.owner_agent <> a.agent_id AND rc.subject_id IN (a.p_asset, a.p_subject, a.p_line)) THEN 1 ELSE 0 END AS conflict
      FROM a
      LEFT JOIN dbo.IndAsset ast ON ast.asset_id = a.p_asset
      LEFT JOIN dbo.IndTag tg ON tg.tag_id = a.p_tag
      LEFT JOIN dbo.IndTagValue tv ON tv.tag_id = a.p_tag
      LEFT JOIN dbo.IndOperatingLimit ol ON ol.tag_id = a.p_tag AND ol.limit_type = 'Operating' AND ol.active = 1
      LEFT JOIN dbo.IndFRSRun f ON f.frs_run_id = a.p_frs
      LEFT JOIN dbo.IndSparePart sp ON sp.part_id = a.p_part
      LEFT JOIN dbo.IndProcedure pr ON pr.procedure_id = a.p_proc),
c AS (
    SELECT a.entry_id, a.revision,
      CASE
        WHEN a.permitted = 0 THEN 'REFUSED:action not permitted for this team'
        WHEN a.limit_row IS NULL THEN 'REFUSED:no authority row in dbo.IndLimit for this action'
        WHEN pp.problem IS NOT NULL THEN 'REFUSED:' + pp.problem
        WHEN a.authority IN ('BOUNDED', 'FRS_GUARDED') AND a.p_asset IS NOT NULL AND s.safety_hold = 1 THEN 'REFUSED:asset is under a safety hold'
        WHEN a.authority IN ('BOUNDED', 'FRS_GUARDED') AND s.unsafe = 1 THEN 'REFUSED:a tag on the asset is red or emergency, or a safety function is active'
        WHEN a.allowed_modes IS NOT NULL AND (s.current_mode IS NULL OR NOT EXISTS (SELECT 1 FROM STRING_SPLIT(a.allowed_modes, '|') m WHERE m.value = s.current_mode))
             THEN 'REFUSED:not allowed in the asset''s current mode (' + COALESCE(s.current_mode, 'unknown') + ')'
        WHEN a.action_name = 'record-team-response' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent ta WHERE ta.team_id = a.team_id AND ta.agent_id = a.p_owner AND ta.agent_id <> a.agent_id)
                  AND NOT EXISTS (SELECT 1 FROM dbo.IndTeamAgent ta WHERE ta.agent_id = a.p_owner AND ta.team_id <> a.team_id
                                  AND EXISTS (SELECT 1 FROM dbo.IndTeamScope sc WHERE sc.team_id = ta.team_id AND sc.parent_team_id = a.team_id))
                  THEN 'REFUSED:owner_agent is not another agent of this team or of a member team'
             WHEN a.p_days_open IS NULL OR a.p_days_open NOT BETWEEN 1 AND 30 THEN 'REFUSED:days_open outside 1 to 30'
             WHEN EXISTS (SELECT 1 FROM dbo.IndResponseCase rc WHERE rc.team_id = a.team_id AND rc.subject_id = a.p_subject AND rc.status = 'Open' AND rc.closes_at > SYSUTCDATETIME())
                  THEN 'PENDING_APPROVAL:a coordinated response is already open for this subject'
             ELSE 'RELEASED' END
        WHEN a.action_name = 'record-guardian-decision' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.IndApprover ar WHERE ar.user_name = a.agent_id AND ar.approver_role = 'Guardian Agent') THEN 'REFUSED:agent is not registered as a Guardian approver'
             WHEN NOT EXISTS (SELECT 1 FROM dbo.IndApproval ap WHERE ap.approval_id = a.p_approval AND ap.state = 'PENDING' AND ap.approver_role = 'Guardian Agent')
                  THEN 'REFUSED:no pending Guardian card with this approval_id'
             ELSE 'RELEASED' END
        WHEN a.action_name = 'place-safety-hold' THEN 'RELEASED'
        WHEN s.conflict = 1 THEN 'PENDING_APPROVAL:conflicts with an open coordinated response owned by another agent'
        WHEN a.action_name = 'start-procedure' THEN CASE
             WHEN s.auto_start_allowed = 1 AND s.proc_mode = s.current_mode AND COALESCE(s.safety_hold, 0) = 0 THEN 'RELEASED'
             ELSE 'PENDING_APPROVAL:the operator starts this procedure in the current mode' END
        WHEN a.action_name = 'reserve-part' AND (s.part_available IS NULL OR a.p_qty > s.part_available) THEN 'REFUSED:quantity is more than is available'
        WHEN a.action_name = 'record-alert-outcome' THEN CASE
             WHEN NOT EXISTS (SELECT 1 FROM dbo.IndAlertOutcome ao WHERE ao.alert_id = a.p_alert AND ao.work_order_id = a.p_wo)
                  THEN 'REFUSED:the alert is not linked to this work order'
             WHEN a.p_outcome = 'Not checked' THEN CASE
                  WHEN EXISTS (SELECT 1 FROM dbo.IndWorkOrder w WHERE w.work_order_id = a.p_wo AND w.status IN ('Completed', 'Closed', 'Cancelled')) THEN 'RELEASED'
                  ELSE 'REFUSED:the work order is not completed, closed or cancelled' END
             WHEN NOT EXISTS (SELECT 1 FROM dbo.IndWorkOrder w WHERE w.work_order_id = a.p_wo AND w.status IN ('Completed', 'Closed')
                                AND NULLIF(LTRIM(RTRIM(w.failure_code)), '') IS NOT NULL)
               OR NOT EXISTS (SELECT 1 FROM dbo.IndAlertOutcome ao WHERE ao.alert_id = a.p_alert AND NULLIF(LTRIM(RTRIM(ao.findings)), '') IS NOT NULL)
                  THEN 'REFUSED:the close-out is not complete (status, failure code or findings missing)'
             WHEN a.p_outcome LIKE 'Confirmed%' AND (a.p_mode IS NULL OR a.p_mode = 'none')
                  THEN 'REFUSED:a confirmed fault needs the confirmed failure mode'
             ELSE 'RELEASED' END
        WHEN a.action_name = 'share-forecast-with-supplier' AND s.p_value < 0 THEN 'REFUSED:change_pct is a magnitude and cannot be negative'
        WHEN a.action_name = 'share-forecast-with-supplier' AND a.p_direction = 'No earlier shared forecast'
             THEN 'PENDING_APPROVAL:no earlier shared forecast to compare against; ' + a.approver_role + ' approves'
        WHEN a.authority = 'ADVISORY' THEN 'RELEASED'
        WHEN a.authority = 'APPROVAL' THEN 'PENDING_APPROVAL:' + a.approver_role + ' approves this action'
        WHEN a.authority = 'BOUNDED' AND a.value_param = 'step' THEN CASE
             WHEN s.tag_asset IS NULL OR s.tag_asset <> a.p_asset THEN 'REFUSED:tag does not belong to the asset'
             WHEN COALESCE(s.writable, 0) = 0 OR COALESCE(s.is_setpoint, 0) = 0 THEN 'REFUSED:tag is not a writable setpoint'
             WHEN s.env_low IS NULL OR s.env_high IS NULL OR s.max_step IS NULL THEN 'REFUSED:no approved operating envelope and step for the tag'
             WHEN a.p_new < s.env_low OR a.p_new > s.env_high THEN 'REFUSED:new value is outside the operating envelope'
             WHEN s.cur_value IS NULL THEN 'REFUSED:current value not available'
             WHEN ABS(a.p_new - s.cur_value) > s.max_step THEN 'PENDING_APPROVAL:step is larger than the approved maximum step'
             WHEN s.recent_change = 1 THEN 'PENDING_APPROVAL:the tag was changed within the minimum interval'
             ELSE 'RELEASED' END
        WHEN a.authority = 'BOUNDED' AND a.value_param = 'priority_rank' THEN CASE
             WHEN CASE a.p_priority WHEN 'Low' THEN 1 WHEN 'Medium' THEN 2 WHEN 'High' THEN 3 WHEN 'Emergency' THEN 4 END > a.value_limit
                  THEN 'PENDING_APPROVAL:' + a.p_priority + ' priority needs the ' + a.approver_role
             ELSE 'RELEASED' END
        WHEN a.authority = 'BOUNDED' THEN CASE
             WHEN s.p_value IS NULL OR a.value_limit IS NULL THEN 'REFUSED:' + COALESCE(a.value_param, 'value') + ' or its limit missing'
             WHEN a.value_rule = 'min' AND s.p_value >= a.value_limit THEN 'RELEASED'
             WHEN a.value_rule = 'max' AND s.p_value <= a.value_limit THEN 'RELEASED'
             ELSE 'PENDING_APPROVAL:' + a.value_param + ' outside the limit for automatic release' END
        WHEN a.authority = 'FRS_GUARDED' THEN CASE
             WHEN s.frs_row IS NULL THEN 'REFUSED:no FRS run with this frs_run_id'
             WHEN s.frs_asset <> a.p_asset THEN 'REFUSED:the FRS run is for another asset'
             WHEN COALESCE(s.frs_allowed, 0) = 0 THEN 'REFUSED:FRS did not allow this move'
             WHEN s.frs_ran_at < DATEADD(MINUTE, -COALESCE((SELECT TRY_CAST(value AS INT) FROM dbo.IndSetting WHERE name = 'frs_max_age_minutes'), 15), SYSUTCDATETIME())
                  THEN 'REFUSED:the FRS run is too old; run it again'
             WHEN s.frs_value IS NULL OR s.frs_value <> a.p_new THEN 'REFUSED:the move differs from the one FRS checked'
             WHEN s.env_low IS NULL OR a.p_new < s.env_low OR a.p_new > s.env_high THEN 'REFUSED:new value is outside the operating envelope'
             WHEN s.confidence_tier = 'HIGH' THEN 'PENDING_APPROVAL:HIGH confidence; the Guardian Agent decides'
             WHEN s.confidence_tier = 'MEDIUM' THEN 'PENDING_APPROVAL:MEDIUM confidence; the operator decides'
             ELSE 'REFUSED:FRS confidence is LOW; advisory only' END
        ELSE 'REFUSED:action not recognized by the action pipeline'
      END AS decision_raw
    FROM a JOIN pp ON pp.entry_id = a.entry_id JOIN s ON s.entry_id = a.entry_id)
SELECT c.entry_id, c.revision,
       CASE WHEN c.decision_raw LIKE 'REFUSED:%' THEN 'REFUSED'
            WHEN c.decision_raw LIKE 'PENDING_APPROVAL%' THEN 'PENDING_APPROVAL'
            WHEN c.decision_raw = 'RELEASED' THEN 'RELEASED' ELSE 'REFUSED' END AS decision,
       CASE WHEN c.decision_raw LIKE 'REFUSED:%' THEN 'REFUSED: ' + SUBSTRING(c.decision_raw, 9, 380) + '; nothing written'
            WHEN c.decision_raw LIKE 'PENDING_APPROVAL:%' THEN 'AWAITING APPROVAL: ' + SUBSTRING(c.decision_raw, 18, 370)
            WHEN c.decision_raw = 'RELEASED' THEN 'RELEASED; outcome to follow'
            ELSE 'REFUSED: decision could not be evaluated; nothing written' END AS result,
       CASE WHEN c.decision_raw LIKE 'PENDING_APPROVAL:HIGH confidence%' THEN 'Guardian Agent'
            WHEN c.decision_raw LIKE 'PENDING_APPROVAL:MEDIUM confidence%' THEN 'Operator' END AS approver_role
  FROM c;
GO

-- Late safety check: a bounded or FRS-guarded request that was released or approved earlier
-- is blocked if the asset has since gone on a safety hold, a tag on it has turned red or
-- emergency, a safety function is active, or (FRS-guarded) its FRS run is no longer allowed
-- or has passed its maximum age. Blocked requests never appear in vw_IndActionReady;
-- usp_IndLateSafetyCheck (run by housekeeping, Stream 54) refuses them and tells the agent.
IF OBJECT_ID('dbo.vw_IndActionLateBlock','V') IS NOT NULL DROP VIEW dbo.vw_IndActionLateBlock;
GO
CREATE VIEW dbo.vw_IndActionLateBlock AS
WITH q AS (
    SELECT r.entry_id, r.status, l.authority,
           JSON_VALUE(r.parameters_json, '$.asset_id') AS p_asset,
           JSON_VALUE(r.parameters_json, '$.frs_run_id') AS p_frs
      FROM dbo.IndActionRequest r JOIN dbo.IndLimit l ON l.action_name = r.action_name
     WHERE r.status IN ('RELEASED', 'APPROVED') AND l.authority IN ('BOUNDED', 'FRS_GUARDED') AND l.effect IN ('site', 'procedure'))
SELECT q.entry_id,
       CASE
         WHEN ast.safety_hold = 1 THEN 'the asset went on a safety hold before execution'
         WHEN EXISTS (SELECT 1 FROM dbo.IndTag g JOIN dbo.IndSafetyState ss ON ss.tag_id = g.tag_id
                       WHERE g.asset_id = q.p_asset AND (ss.safety_function_active = 1 OR ss.zone IN ('red', 'emergency')))
              THEN 'a tag on the asset turned red or emergency, or a safety function became active, before execution'
         WHEN q.authority = 'FRS_GUARDED' AND (f.frs_run_id IS NULL OR COALESCE(f.allowed, 0) = 0)
              THEN 'the FRS run no longer allows the move'
         WHEN q.authority = 'FRS_GUARDED' AND f.ran_at < DATEADD(MINUTE, -COALESCE((SELECT TRY_CAST(value AS INT) FROM dbo.IndSetting WHERE name = 'frs_max_age_minutes'), 15), SYSUTCDATETIME())
              THEN 'the FRS run passed its maximum age before execution; run it again'
       END AS reason
  FROM q
  LEFT JOIN dbo.IndAsset ast ON ast.asset_id = q.p_asset
  LEFT JOIN dbo.IndFRSRun f ON f.frs_run_id = q.p_frs
 WHERE ast.safety_hold = 1
    OR EXISTS (SELECT 1 FROM dbo.IndTag g JOIN dbo.IndSafetyState ss ON ss.tag_id = g.tag_id
                WHERE g.asset_id = q.p_asset AND (ss.safety_function_active = 1 OR ss.zone IN ('red', 'emergency')))
    OR (q.authority = 'FRS_GUARDED' AND (f.frs_run_id IS NULL OR COALESCE(f.allowed, 0) = 0
        OR f.ran_at < DATEADD(MINUTE, -COALESCE((SELECT TRY_CAST(value AS INT) FROM dbo.IndSetting WHERE name = 'frs_max_age_minutes'), 15), SYSUTCDATETIME())));
GO

-- Requests the site integration carries out (the executor contract): it makes the change in
-- its own system and reports DISPATCHED, then CONFIRMED or FAILED, on Stream 53.
-- Requests blocked by the late safety check are excluded.
IF OBJECT_ID('dbo.vw_IndActionReady','V') IS NOT NULL DROP VIEW dbo.vw_IndActionReady;
GO
CREATE VIEW dbo.vw_IndActionReady AS
SELECT r.entry_id, r.revision, r.team_id, r.agent_id, r.action_name, r.parameters_json, r.headline, r.status, l.effect,
       CONVERT(VARCHAR(19), COALESCE(r.updated_at, r.decided_at), 120) AS ready_utc
  FROM dbo.IndActionRequest r JOIN dbo.IndLimit l ON l.action_name = r.action_name
 WHERE r.status IN ('RELEASED', 'APPROVED') AND l.effect IN ('site', 'procedure')
   AND NOT EXISTS (SELECT 1 FROM dbo.vw_IndActionLateBlock b WHERE b.entry_id = r.entry_id);
GO

IF OBJECT_ID('dbo.vw_IndActionReplyOutbox','V') IS NOT NULL DROP VIEW dbo.vw_IndActionReplyOutbox;
GO
CREATE VIEW dbo.vw_IndActionReplyOutbox AS
SELECT e.event_seq, e.entry_id, e.agent_id, e.reply_to, e.mags_status AS status, e.result
  FROM dbo.IndActionEvent e
 WHERE e.event_type = 'DECIDED' AND e.published_at IS NULL AND e.reply_to IS NOT NULL;
GO


-- ---------------------------------------------------------------------------
-- Part 7  Observation feed: every event any agent can observe, in one shape.
--   business events (dbo.IndEvent), PROPOSAL_PENDING (approval cards), ACTION_UPDATE (what
--   happened to an agent's own action after the first reply), TEAM_RESPONSE (a coordinator's
--   response naming the agent), TEAM_EVENT (a member's refusal, approval wait or escalation,
--   for the team coordinator; coordinators' events are repeated for the parent team; a released
--   diagnosis with a downtime handoff, for its own team's coordinator). Since rev 4 (V17-02) every
--   escalation, team response and downtime handoff row carries the handoff check AND the body, so the
--   receiver reads the evidence itself, not only the check.
-- Each agent's view keeps the event types it observes; its stream keeps rows whose
-- target_agent is empty or itself and whose team_id is empty or its own team.
-- ---------------------------------------------------------------------------
-- v1.7 handoff check (EVIDENCE_RULES.md, rule E4), corrected in rev 4 (V17-02, V17-03): a calculation the
-- coordinator and the receiving agent read. A line counts only when it is present AND carries a value: a
-- label followed by nothing (or by '...') is blank, not complete. 'none found' and 'none' are values.
-- A body with a '### Downtime handoff' block must also carry its Asset, Stop, Diagnosed cause and
-- Reason code lines (DOWNTIME_HANDOFF_CONTRACT.md).
IF OBJECT_ID('dbo.fn_IndHandoffValue','FN') IS NOT NULL DROP FUNCTION dbo.fn_IndHandoffValue;
GO
CREATE FUNCTION dbo.fn_IndHandoffValue (@body NVARCHAR(MAX), @label NVARCHAR(40)) RETURNS NVARCHAR(400)
AS
BEGIN
    -- The text after @label up to the end of its line (or the next ' - ' list marker or '###' heading; for 'IDs as written:'
    -- also the ';' before 'normalized:'), trimmed, with trailing full stops removed. NULL: the label is absent.
    DECLARE @p INT = CASE WHEN @body IS NULL THEN 0 ELSE CHARINDEX(@label, @body) END;
    IF @p = 0 RETURN NULL;
    DECLARE @rest NVARCHAR(400) = SUBSTRING(@body, @p + LEN(@label), 400);
    DECLARE @end INT = LEN(@rest) + 1, @q INT;
    SET @q = CHARINDEX(CHAR(10), @rest); IF @q > 0 AND @q < @end SET @end = @q;
    SET @q = CHARINDEX(CHAR(13), @rest); IF @q > 0 AND @q < @end SET @end = @q;
    SET @q = CHARINDEX(' - ', @rest); IF @q > 0 AND @q < @end SET @end = @q;
    SET @q = CHARINDEX('###', @rest); IF @q > 0 AND @q < @end SET @end = @q;
    IF @label = 'IDs as written:' BEGIN SET @q = CHARINDEX(';', @rest); IF @q > 0 AND @q < @end SET @end = @q; END;
    DECLARE @v NVARCHAR(400) = LTRIM(RTRIM(LEFT(@rest, @end - 1)));
    WHILE LEN(@v) > 0 AND RIGHT(@v, 1) IN ('.', ',', ';') SET @v = LTRIM(RTRIM(LEFT(@v, LEN(@v) - 1)));
    RETURN @v;
END;
GO
IF OBJECT_ID('dbo.fn_IndHandoffCheck','FN') IS NOT NULL DROP FUNCTION dbo.fn_IndHandoffCheck;
GO
CREATE FUNCTION dbo.fn_IndHandoffCheck (@body NVARCHAR(MAX)) RETURNS NVARCHAR(400)
AS
BEGIN
    DECLARE @dt BIT = CASE WHEN @body LIKE '%### Downtime handoff%' THEN 1 ELSE 0 END;
    DECLARE @ef NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Evidence for:'),
            @ea NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Evidence against:'),
            @cc NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Competing candidates:'),
            @as NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Approval state:'),
            @iw NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'IDs as written:'),
            @nz NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'normalized:'),
            @da NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Asset:'),
            @ds NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Stop:'),
            @dc NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Diagnosed cause:'),
            @dr NVARCHAR(400) = dbo.fn_IndHandoffValue(@body, 'Reason code:');
    DECLARE @missing NVARCHAR(400) = CONCAT_WS(', ',
        CASE WHEN @ef IS NULL THEN 'evidence for' END, CASE WHEN @ea IS NULL THEN 'evidence against' END,
        CASE WHEN @cc IS NULL THEN 'competing candidates' END, CASE WHEN @as IS NULL THEN 'approval state' END,
        CASE WHEN @iw IS NULL OR @nz IS NULL THEN 'IDs as written and normalized' END,
        CASE WHEN @dt = 1 AND @da IS NULL THEN 'asset' END, CASE WHEN @dt = 1 AND @ds IS NULL THEN 'stop' END,
        CASE WHEN @dt = 1 AND @dc IS NULL THEN 'diagnosed cause' END, CASE WHEN @dt = 1 AND @dr IS NULL THEN 'reason code' END);
    DECLARE @blank NVARCHAR(400) = CONCAT_WS(', ',
        CASE WHEN @ef = '' THEN 'evidence for' END, CASE WHEN @ea = '' THEN 'evidence against' END,
        CASE WHEN @cc = '' THEN 'competing candidates' END, CASE WHEN @as = '' THEN 'approval state' END,
        CASE WHEN @iw = '' OR @nz = '' THEN 'IDs as written and normalized' END,
        CASE WHEN @dt = 1 AND @da = '' THEN 'asset' END, CASE WHEN @dt = 1 AND @ds = '' THEN 'stop' END,
        CASE WHEN @dt = 1 AND @dc = '' THEN 'diagnosed cause' END, CASE WHEN @dt = 1 AND @dr = '' THEN 'reason code' END);
    RETURN (CASE WHEN @missing = '' AND @blank = '' THEN ' [handoff complete]'
                 ELSE ' [handoff incomplete:' + CASE WHEN @missing <> '' THEN ' missing ' + @missing ELSE '' END
                      + CASE WHEN @missing <> '' AND @blank <> '' THEN ';' ELSE '' END
                      + CASE WHEN @blank <> '' THEN ' blank ' + @blank ELSE '' END + ']' END);
END;
GO
IF OBJECT_ID('dbo.vw_IndEventFeed','V') IS NOT NULL DROP VIEW dbo.vw_IndEventFeed;
GO
CREATE VIEW dbo.vw_IndEventFeed AS
SELECT e.event_id, e.event_timestamp, e.event_type, COALESCE(e.subject_id, e.asset_id) AS subject_id, e.target_agent,
       CAST(NULL AS NVARCHAR(100)) AS team_id,
       COALESCE(e.severity + ': ', '') + COALESCE(e.detail, '') + COALESCE(' [data ' + e.data_quality + ']', '') AS detail
  FROM dbo.IndEvent e
UNION ALL
SELECT 'PP-' + a.approval_id, a.created_at, 'PROPOSAL_PENDING', a.entry_id, NULL, NULL,
       a.approver_role + ' decides ' + a.action_name + ' from ' + a.agent_id + ' (approval_id ' + a.approval_id + ', covers revision '
       + CAST(a.revision AS VARCHAR(10)) + ' only): ' + COALESCE(a.headline, '')
  FROM dbo.IndApproval a WHERE a.state = 'PENDING'
UNION ALL
SELECT 'AU-' + CAST(v.event_seq AS VARCHAR(20)), v.created_at, 'ACTION_UPDATE', v.entry_id, v.agent_id, v.team_id,
       v.action_name + ' ' + v.entry_id + ' is ' + v.req_status + ': ' + COALESCE(v.result, '')
  FROM dbo.IndActionEvent v WHERE v.event_type IN ('APPROVAL_DECIDED', 'DISPATCHED', 'OUTCOME', 'EXPIRED')
UNION ALL
SELECT 'TR-' + rc.case_id, rc.opened_at, 'TEAM_RESPONSE', rc.subject_id, rc.owner_agent, NULL,
       'Coordinated response ' + rc.response + ' on ' + rc.subject_id + ', owned by ' + rc.owner_agent + ' until '
       + CONVERT(VARCHAR(16), rc.closes_at, 120) + ' UTC: ' + COALESCE(rc.note, '') + dbo.fn_IndHandoffCheck(r.body) + ' / ' + COALESCE(r.body, '')
  FROM dbo.IndResponseCase rc LEFT JOIN dbo.IndActionRequest r ON r.entry_id = rc.case_id WHERE rc.status = 'Open'
UNION ALL
SELECT 'DH-' + r.entry_id, COALESCE(r.decided_at, r.received_at), 'DIAGNOSIS_HANDOFF', JSON_VALUE(r.parameters_json, '$.subject_id'), NULL, NULL,
       r.agent_id + ': ' + COALESCE(r.headline, '') + dbo.fn_IndHandoffCheck(r.body) + ' / ' + COALESCE(r.body, '')
  FROM dbo.IndActionRequest r
 WHERE r.action_name = 'record-recommendation' AND r.status IN ('RELEASED', 'DISPATCHED', 'CONFIRMED')
   AND r.body LIKE '%### Downtime handoff%'
UNION ALL
SELECT 'DT-' + r.entry_id, COALESCE(r.decided_at, r.received_at), 'TEAM_EVENT', JSON_VALUE(r.parameters_json, '$.subject_id'), NULL, r.team_id,
       r.agent_id + ' record-recommendation is ' + r.status + ' (downtime handoff): ' + COALESCE(r.headline, '') + dbo.fn_IndHandoffCheck(r.body) + ' / ' + COALESCE(r.body, '')
  FROM dbo.IndActionRequest r
 WHERE r.action_name = 'record-recommendation' AND r.status IN ('RELEASED', 'DISPATCHED', 'CONFIRMED')
   AND r.body LIKE '%### Downtime handoff%'
UNION ALL
SELECT 'TE-' + CAST(v.event_seq AS VARCHAR(20)), v.created_at, 'TEAM_EVENT', v.entry_id, NULL, v.team_id,
       v.agent_id + ' ' + v.action_name + ' is ' + v.req_status + ': ' + COALESCE(v.headline, '') + ' / ' + COALESCE(v.result, '')
       + CASE WHEN v.action_name = 'escalate-to-person' THEN dbo.fn_IndHandoffCheck(r.body) + ' / ' + COALESCE(r.body, '') ELSE '' END
  FROM dbo.IndActionEvent v LEFT JOIN dbo.IndActionRequest r ON r.entry_id = v.entry_id
 WHERE v.event_type = 'DECIDED' AND (v.req_status IN ('PENDING_APPROVAL', 'REFUSED') OR v.action_name = 'escalate-to-person')
UNION ALL
SELECT 'TP-' + CAST(v.event_seq AS VARCHAR(20)), v.created_at, 'TEAM_EVENT', v.entry_id, NULL, sc.parent_team_id,
       'Team ' + v.team_id + ': ' + v.agent_id + ' ' + v.action_name + ' is ' + v.req_status + ': ' + COALESCE(v.headline, '')
       + dbo.fn_IndHandoffCheck(r.body) + ' / ' + COALESCE(r.body, '')
  FROM dbo.IndActionEvent v JOIN dbo.IndTeamScope sc ON sc.team_id = v.team_id LEFT JOIN dbo.IndActionRequest r ON r.entry_id = v.entry_id
 WHERE sc.parent_team_id IS NOT NULL AND v.event_type = 'DECIDED' AND v.action_name IN ('record-team-response', 'escalate-to-person');
GO
-- v1.7 rev 4 (V17-04): rerun check for unattended runs. dbo.IndScheduledRun is the run ledger the site's
-- scheduler writes (one row per scheduled run, keyed by the report key: the action name and its key
-- parameters joined with '|', the same string as action_name + '|' + dedupe_key in dbo.IndActionRequest).
-- A rerun is every run after the first for one agent and key; a duplicate is every output after the first.
-- Measure 'Reruns without duplicates' = (SUM(reruns) - SUM(duplicate_outputs)) / SUM(reruns).
IF OBJECT_ID('dbo.vw_IndRerunCheck','V') IS NOT NULL DROP VIEW dbo.vw_IndRerunCheck;
GO
CREATE VIEW dbo.vw_IndRerunCheck AS
SELECT s.agent_id, s.run_key, COUNT(*) AS runs, COUNT(*) - 1 AS reruns,
       SUM(CASE WHEN s.entry_id IS NULL THEN 1 ELSE 0 END) AS runs_without_output,
       o.outputs, CASE WHEN o.outputs > 1 THEN o.outputs - 1 ELSE 0 END AS duplicate_outputs,
       MIN(s.started_at) AS first_run_at, MAX(s.started_at) AS last_run_at
  FROM dbo.IndScheduledRun s
 OUTER APPLY (SELECT COUNT(*) AS outputs FROM dbo.IndActionRequest r
               WHERE r.agent_id = s.agent_id AND r.dedupe_key IS NOT NULL AND r.action_name + '|' + r.dedupe_key = s.run_key
                 AND r.status <> 'REFUSED') o
 GROUP BY s.agent_id, s.run_key, o.outputs;
GO

IF OBJECT_ID('dbo.vw_IndEvents_A1','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A1;
GO
CREATE VIEW dbo.vw_IndEvents_A1 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_A2','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A2;
GO
CREATE VIEW dbo.vw_IndEvents_A2 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SHIFT_END', 'DAY_END', 'DIAGNOSIS_HANDOFF', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B7','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B7;
GO
CREATE VIEW dbo.vw_IndEvents_B7 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('OEE_SHIFT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B8','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B8;
GO
CREATE VIEW dbo.vw_IndEvents_B8 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('STOP_UNCODED', 'DIAGNOSIS_HANDOFF', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F40','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F40;
GO
CREATE VIEW dbo.vw_IndEvents_F40 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SPC_SAMPLE', 'SPC_RULE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I62','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I62;
GO
CREATE VIEW dbo.vw_IndEvents_I62 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ENERGY_DEVIATION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D19','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D19;
GO
CREATE VIEW dbo.vw_IndEvents_D19 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('CONDITION_ALERT', 'PREDICTION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D20','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D20;
GO
CREATE VIEW dbo.vw_IndEvents_D20 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ALERT_RAISED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D21','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D21;
GO
CREATE VIEW dbo.vw_IndEvents_D21 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PREDICTION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D22','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D22;
GO
CREATE VIEW dbo.vw_IndEvents_D22 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ALERT_RAISED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E32','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E32;
GO
CREATE VIEW dbo.vw_IndEvents_E32 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('NOTIFICATION_NEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E33','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E33;
GO
CREATE VIEW dbo.vw_IndEvents_E33 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_APPROVED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E34','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E34;
GO
CREATE VIEW dbo.vw_IndEvents_E34 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_PLANNED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E35','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E35;
GO
CREATE VIEW dbo.vw_IndEvents_E35 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_PLANNED', 'PART_SHORT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B9','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B9;
GO
CREATE VIEW dbo.vw_IndEvents_B9 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('BEHIND_PLAN', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B14','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B14;
GO
CREATE VIEW dbo.vw_IndEvents_B14 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ORDER_RISK', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_C15','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_C15;
GO
CREATE VIEW dbo.vw_IndEvents_C15 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SCHEDULE_BREAK', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_C16','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_C16;
GO
CREATE VIEW dbo.vw_IndEvents_C16 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ORDER_RELEASE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_C17','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_C17;
GO
CREATE VIEW dbo.vw_IndEvents_C17 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('CREW_GAP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_C18','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_C18;
GO
CREATE VIEW dbo.vw_IndEvents_C18 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WINDOW_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R2','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R2;
GO
CREATE VIEW dbo.vw_IndEvents_R2 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ALARM_FLOOD', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D25','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D25;
GO
CREATE VIEW dbo.vw_IndEvents_D25 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G51','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G51;
GO
CREATE VIEW dbo.vw_IndEvents_G51 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FRS_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_S1','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_S1;
GO
CREATE VIEW dbo.vw_IndEvents_S1 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FRS_DUE', 'FRS_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_S2','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_S2;
GO
CREATE VIEW dbo.vw_IndEvents_S2 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FRS_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_S4','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_S4;
GO
CREATE VIEW dbo.vw_IndEvents_S4 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FRS_DUE', 'MODE_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_S5','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_S5;
GO
CREATE VIEW dbo.vw_IndEvents_S5 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('OUTCOME_DUE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_A3','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A3;
GO
CREATE VIEW dbo.vw_IndEvents_A3 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ROUND_DUE', 'ROUND_READING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_A4','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A4;
GO
CREATE VIEW dbo.vw_IndEvents_A4 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PROCEDURE_STEP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_A5','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A5;
GO
CREATE VIEW dbo.vw_IndEvents_A5 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('INCIDENT_CLOSED', 'WO_COMPLETED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_A6','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_A6;
GO
CREATE VIEW dbo.vw_IndEvents_A6 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DOCUMENT_NEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D23','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D23;
GO
CREATE VIEW dbo.vw_IndEvents_D23 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('CONDITION_ALERT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D24','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D24;
GO
CREATE VIEW dbo.vw_IndEvents_D24 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D26','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D26;
GO
CREATE VIEW dbo.vw_IndEvents_D26 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D27','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D27;
GO
CREATE VIEW dbo.vw_IndEvents_D27 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D28','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D28;
GO
CREATE VIEW dbo.vw_IndEvents_D28 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D29','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D29;
GO
CREATE VIEW dbo.vw_IndEvents_D29 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D30','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D30;
GO
CREATE VIEW dbo.vw_IndEvents_D30 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DATA_QUALITY', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_D31','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_D31;
GO
CREATE VIEW dbo.vw_IndEvents_D31 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('INSPECTION_IMAGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E36','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E36;
GO
CREATE VIEW dbo.vw_IndEvents_E36 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_COMPLETED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E37','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E37;
GO
CREATE VIEW dbo.vw_IndEvents_E37 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('FAILURE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E39','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E39;
GO
CREATE VIEW dbo.vw_IndEvents_E39 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TURNAROUND_UPDATE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_K71','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_K71;
GO
CREATE VIEW dbo.vw_IndEvents_K71 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DOCUMENT_NEW', 'MASTER_DATA_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_K72','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_K72;
GO
CREATE VIEW dbo.vw_IndEvents_K72 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DATA_QUALITY', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_K73','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_K73;
GO
CREATE VIEW dbo.vw_IndEvents_K73 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('STREAM_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_K74','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_K74;
GO
CREATE VIEW dbo.vw_IndEvents_K74 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('MASTER_DATA_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R9','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R9;
GO
CREATE VIEW dbo.vw_IndEvents_R9 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ALERT_RAISED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R12','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R12;
GO
CREATE VIEW dbo.vw_IndEvents_R12 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('OPERATOR_ACTION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B10','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B10;
GO
CREATE VIEW dbo.vw_IndEvents_B10 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('OEE_SHIFT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B11','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B11;
GO
CREATE VIEW dbo.vw_IndEvents_B11 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DAY_END', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B12','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B12;
GO
CREATE VIEW dbo.vw_IndEvents_B12 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LINE_STOP', 'SCHEDULE_BREAK', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_B13','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_B13;
GO
CREATE VIEW dbo.vw_IndEvents_B13 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DAY_END', 'NC_OPENED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F42','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F42;
GO
CREATE VIEW dbo.vw_IndEvents_F42 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('NC_OPENED', 'CAPA_DUE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F43','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F43;
GO
CREATE VIEW dbo.vw_IndEvents_F43 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ORDER_RELEASE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F44','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F44;
GO
CREATE VIEW dbo.vw_IndEvents_F44 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('INSPECTION_IMAGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F45','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F45;
GO
CREATE VIEW dbo.vw_IndEvents_F45 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DAY_END', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F46','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F46;
GO
CREATE VIEW dbo.vw_IndEvents_F46 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('BATCH_PHASE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F47','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F47;
GO
CREATE VIEW dbo.vw_IndEvents_F47 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('BATCH_COMPLETE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F48','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F48;
GO
CREATE VIEW dbo.vw_IndEvents_F48 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DEVIATION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F49','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F49;
GO
CREATE VIEW dbo.vw_IndEvents_F49 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SHIP_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_F50','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_F50;
GO
CREATE VIEW dbo.vw_IndEvents_F50 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WARRANTY_CLAIM', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I63','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I63;
GO
CREATE VIEW dbo.vw_IndEvents_I63 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DEMAND_FORECAST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I64','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I64;
GO
CREATE VIEW dbo.vw_IndEvents_I64 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ENERGY_DEVIATION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I65','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I65;
GO
CREATE VIEW dbo.vw_IndEvents_I65 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('EMISSION_READING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_J66','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_J66;
GO
CREATE VIEW dbo.vw_IndEvents_J66 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERMIT_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_J67','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_J67;
GO
CREATE VIEW dbo.vw_IndEvents_J67 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('MOC_OPENED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_J68','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_J68;
GO
CREATE VIEW dbo.vw_IndEvents_J68 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SAFETY_OBSERVATION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_J69','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_J69;
GO
CREATE VIEW dbo.vw_IndEvents_J69 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DOCUMENT_NEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_J70','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_J70;
GO
CREATE VIEW dbo.vw_IndEvents_J70 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('EVIDENCE_DUE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G52','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G52;
GO
CREATE VIEW dbo.vw_IndEvents_G52 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PREDICTION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G53','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G53;
GO
CREATE VIEW dbo.vw_IndEvents_G53 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G54','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G54;
GO
CREATE VIEW dbo.vw_IndEvents_G54 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G55','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G55;
GO
CREATE VIEW dbo.vw_IndEvents_G55 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LOOP_ASSESSED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G56','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G56;
GO
CREATE VIEW dbo.vw_IndEvents_G56 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('APC_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_G57','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_G57;
GO
CREATE VIEW dbo.vw_IndEvents_G57 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LAB_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_H59','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_H59;
GO
CREATE VIEW dbo.vw_IndEvents_H59 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PREDICTION', 'FRS_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_H60','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_H60;
GO
CREATE VIEW dbo.vw_IndEvents_H60 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DAY_END', 'ALARM_FLOOD', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_H61','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_H61;
GO
CREATE VIEW dbo.vw_IndEvents_H61 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LOG_ENTRY', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R1','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R1;
GO
CREATE VIEW dbo.vw_IndEvents_R1 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('LIMIT_EXCURSION', 'TRIP', 'MODE_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R3','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R3;
GO
CREATE VIEW dbo.vw_IndEvents_R3 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TRIP', 'MODE_CHANGE', 'PROCEDURE_STEP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R4','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R4;
GO
CREATE VIEW dbo.vw_IndEvents_R4 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PROPOSAL_PENDING', 'TRIP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R5','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R5;
GO
CREATE VIEW dbo.vw_IndEvents_R5 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R7','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R7;
GO
CREATE VIEW dbo.vw_IndEvents_R7 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('APC_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_R8','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_R8;
GO
CREATE VIEW dbo.vw_IndEvents_R8 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('MODE_CHANGE', 'PROCEDURE_STEP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_S3','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_S3;
GO
CREATE VIEW dbo.vw_IndEvents_S3 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V01','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V01;
GO
CREATE VIEW dbo.vw_IndEvents_V01 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V02','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V02;
GO
CREATE VIEW dbo.vw_IndEvents_V02 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V03','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V03;
GO
CREATE VIEW dbo.vw_IndEvents_V03 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V05','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V05;
GO
CREATE VIEW dbo.vw_IndEvents_V05 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V06','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V06;
GO
CREATE VIEW dbo.vw_IndEvents_V06 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V07','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V07;
GO
CREATE VIEW dbo.vw_IndEvents_V07 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V08','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V08;
GO
CREATE VIEW dbo.vw_IndEvents_V08 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V10','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V10;
GO
CREATE VIEW dbo.vw_IndEvents_V10 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V11','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V11;
GO
CREATE VIEW dbo.vw_IndEvents_V11 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V12','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V12;
GO
CREATE VIEW dbo.vw_IndEvents_V12 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_V13','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_V13;
GO
CREATE VIEW dbo.vw_IndEvents_V13 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'LIMIT_EXCURSION', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_W01','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_W01;
GO
CREATE VIEW dbo.vw_IndEvents_W01 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_COMPLETED', 'PROCEDURE_STEP', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_W02','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_W02;
GO
CREATE VIEW dbo.vw_IndEvents_W02 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_COMPLETED', 'BATCH_COMPLETE', 'EVIDENCE_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_W03','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_W03;
GO
CREATE VIEW dbo.vw_IndEvents_W03 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('IMAGE_READING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_VV01','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_VV01;
GO
CREATE VIEW dbo.vw_IndEvents_VV01 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('MODEL_CHECK', 'FRS_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_VV02','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_VV02;
GO
CREATE VIEW dbo.vw_IndEvents_VV02 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('AGENT_CHANGE', 'SCENARIO_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_VV03','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_VV03;
GO
CREATE VIEW dbo.vw_IndEvents_VV03 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEST_PLAN_DUE', 'SCENARIO_RESULT', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_VV04','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_VV04;
GO
CREATE VIEW dbo.vw_IndEvents_VV04 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEST_PLAN_DUE', 'AGENT_CHANGE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_VV05','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_VV05;
GO
CREATE VIEW dbo.vw_IndEvents_VV05 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TELEMETRY_PERIOD', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_Q01','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_Q01;
GO
CREATE VIEW dbo.vw_IndEvents_Q01 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DECISION_REVIEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_Q02','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_Q02;
GO
CREATE VIEW dbo.vw_IndEvents_Q02 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('RECORD_MISMATCH', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_Q03','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_Q03;
GO
CREATE VIEW dbo.vw_IndEvents_Q03 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SUPPLIER_CAUSE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_Q04','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_Q04;
GO
CREATE VIEW dbo.vw_IndEvents_Q04 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ESCAPE_FOUND', 'NC_OPENED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC17','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC17;
GO
CREATE VIEW dbo.vw_IndEvents_SC17 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PLAN_CYCLE', 'SUPPLIER_CAPACITY', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC18','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC18;
GO
CREATE VIEW dbo.vw_IndEvents_SC18 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DELIVERY_ARRIVED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC19','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC19;
GO
CREATE VIEW dbo.vw_IndEvents_SC19 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('INVOICE_RECEIVED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC20','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC20;
GO
CREATE VIEW dbo.vw_IndEvents_SC20 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('ORDER_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC21','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC21;
GO
CREATE VIEW dbo.vw_IndEvents_SC21 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('NETWORK_REVIEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC22','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC22;
GO
CREATE VIEW dbo.vw_IndEvents_SC22 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('CONTRACT_MILESTONE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC23','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC23;
GO
CREATE VIEW dbo.vw_IndEvents_SC23 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SUPPLIER_REQUEST', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC24','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC24;
GO
CREATE VIEW dbo.vw_IndEvents_SC24 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SHIPMENT_PLAN', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC25','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC25;
GO
CREATE VIEW dbo.vw_IndEvents_SC25 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('INVOICE_RECEIVED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC26','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC26;
GO
CREATE VIEW dbo.vw_IndEvents_SC26 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SUPPLIER_RATING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_E40','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_E40;
GO
CREATE VIEW dbo.vw_IndEvents_E40 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('WO_COMPLETED', 'OUTCOME_REVIEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I75','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I75;
GO
CREATE VIEW dbo.vw_IndEvents_I75 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PERFORMANCE_CALC', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_I76','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_I76;
GO
CREATE VIEW dbo.vw_IndEvents_I76 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('DOCUMENT_NEW', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC05','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC05;
GO
CREATE VIEW dbo.vw_IndEvents_SC05 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('SPC_RULE', 'NC_OPENED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC02','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC02;
GO
CREATE VIEW dbo.vw_IndEvents_SC02 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('NC_OPENED', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC10','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC10;
GO
CREATE VIEW dbo.vw_IndEvents_SC10 AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('PLAN_CYCLE', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T1COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T1COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T1COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T2COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T2COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T2COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T4COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T4COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T4COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T5COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T5COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T5COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T6COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T6COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T6COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_SC16COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_SC16COORD;
GO
CREATE VIEW dbo.vw_IndEvents_SC16COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T7COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T7COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T7COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T8COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T8COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T8COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO

IF OBJECT_ID('dbo.vw_IndEvents_T10COORD','V') IS NOT NULL DROP VIEW dbo.vw_IndEvents_T10COORD;
GO
CREATE VIEW dbo.vw_IndEvents_T10COORD AS
SELECT f.event_id, CAST(f.event_timestamp AS DATETIME) AS event_timestamp, CONVERT(VARCHAR(19), f.event_timestamp, 120) AS event_utc, f.event_type,
       f.subject_id, f.target_agent, f.team_id, f.detail
  FROM dbo.vw_IndEventFeed f WHERE f.event_type IN ('TEAM_EVENT', 'PROPOSAL_PENDING', 'ACTION_UPDATE', 'TEAM_RESPONSE');
GO
IF OBJECT_ID('dbo.vw_Ind_ActionStatusLookup','V') IS NOT NULL DROP VIEW dbo.vw_Ind_ActionStatusLookup;
GO
CREATE VIEW dbo.vw_Ind_ActionStatusLookup AS
SELECT r.entry_id AS lookup_key, r.entry_id, r.agent_id, r.action_name, r.status, r.result, r.revision, r.headline, CONVERT(VARCHAR(19), r.received_at, 120) AS received_utc, CONVERT(VARCHAR(19), r.updated_at, 120) AS updated_utc, r.approver_role, ap.approval_id, r.dedupe_key, r.body, 'found' AS lookup_status FROM dbo.IndActionRequest r LEFT JOIN dbo.IndApproval ap ON ap.entry_id = r.entry_id AND ap.revision = r.revision AND ap.state = 'PENDING'
UNION ALL
SELECT x.agent_id, x.entry_id, x.agent_id, x.action_name, x.status, x.result, x.revision, x.headline, x.received_utc, x.updated_utc, x.approver_role, x.approval_id, x.dedupe_key, NULL, 'found'
  FROM (SELECT r.entry_id, r.agent_id, r.action_name, r.status, r.result, r.revision, r.headline, CONVERT(VARCHAR(19), r.received_at, 120) AS received_utc, CONVERT(VARCHAR(19), r.updated_at, 120) AS updated_utc, r.approver_role, ap.approval_id, r.dedupe_key, ROW_NUMBER() OVER (PARTITION BY r.agent_id ORDER BY r.received_at DESC) AS rn FROM dbo.IndActionRequest r LEFT JOIN dbo.IndApproval ap ON ap.entry_id = r.entry_id AND ap.revision = r.revision AND ap.state = 'PENDING') x WHERE x.rn <= 20
UNION ALL
SELECT r.action_name + '|' + r.dedupe_key, r.entry_id, r.agent_id, r.action_name, r.status, r.result, r.revision, r.headline, CONVERT(VARCHAR(19), r.received_at, 120) AS received_utc, CONVERT(VARCHAR(19), r.updated_at, 120) AS updated_utc, r.approver_role, ap.approval_id, r.dedupe_key, NULL, 'found' FROM dbo.IndActionRequest r LEFT JOIN dbo.IndApproval ap ON ap.entry_id = r.entry_id AND ap.revision = r.revision AND ap.state = 'PENDING' WHERE r.dedupe_key IS NOT NULL;
GO

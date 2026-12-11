SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;  -- filtered indexes need it; sqlcmd leaves it off unless -I
GO
-- =============================================================================
-- Synthetic data for the worked examples (site DEMO). Labeled synthetic: no customer data.
-- Run after 01_Industrial_Foundation_DDL.sql on a test database. Times are relative to now.
-- =============================================================================
SET NOCOUNT ON;
INSERT INTO dbo.IndSite (site_id, name, timezone, country) VALUES ('DEMO', 'Demonstration site (synthetic)', 'UTC', 'n/a');
INSERT INTO dbo.IndLine (line_id, site_id, name, ideal_rate, rate_unit, constraint_asset) VALUES ('L1', 'DEMO', 'Bottling line 1', 5000, 'units/h', 'FIL-1');
INSERT INTO dbo.IndAsset (asset_id, site_id, area, parent_id, asset_class, name, criticality, current_mode, safety_hold, line_id, industry, updated_at) VALUES
 ('U100', 'DEMO', 'U100', NULL, 'Process unit', 'Separation unit U100', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('P-101', 'DEMO', 'U100', 'U100', 'Centrifugal pump', 'Feed pump A', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('P-101B', 'DEMO', 'U100', 'U100', 'Centrifugal pump', 'Feed pump B (spare)', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('K-201', 'DEMO', 'U100', 'U100', 'Centrifugal compressor', 'Recycle compressor', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('H-301', 'DEMO', 'U100', 'U100', 'Fired heater', 'Feed heater', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('C-401', 'DEMO', 'U100', 'U100', 'Distillation column', 'Splitter column', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('CW-1', 'DEMO', 'UT', NULL, 'Centrifugal pump', 'Cooling water pump', 'C', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('AC-1', 'DEMO', 'UT', NULL, 'Air compressor', 'Instrument air compressor', 'B', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('STM-HDR', 'DEMO', 'UT', NULL, 'Steam header', 'Medium pressure steam header', 'B', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('FIL-1', 'DEMO', 'L1', NULL, 'Filler', 'Filler', 'A', 'Normal', 0, 'L1', 'Discrete', SYSUTCDATETIME()),
 ('CAP-1', 'DEMO', 'L1', NULL, 'Capper', 'Capper', 'B', 'Normal', 0, 'L1', 'Discrete', SYSUTCDATETIME()),
 ('LAB-1', 'DEMO', 'L1', NULL, 'Labeller', 'Labeller', 'B', 'Normal', 0, 'L1', 'Discrete', SYSUTCDATETIME()),
 ('GR-1', 'DEMO', 'L1', NULL, 'Grinder', 'Batch grinder', 'C', 'Normal', 0, NULL, 'Discrete', SYSUTCDATETIME()),
 ('PL-2', 'DEMO', 'PIPE', NULL, 'Pipeline', 'Export pipeline 2', 'A', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('W-12', 'DEMO', 'FIELD', NULL, 'Well', 'Producing well 12', 'B', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME()),
 ('GT-1', 'DEMO', 'PWR', NULL, 'Gas turbine', 'Gas turbine 1', 'A', 'Normal', 0, NULL, 'Power', SYSUTCDATETIME()),
 ('PV-1', 'DEMO', 'PWR', NULL, 'Solar farm', 'Solar farm 1', 'B', 'Normal', 0, NULL, 'Power', SYSUTCDATETIME()),
 ('FDR-11', 'DEMO', 'GRID', NULL, 'Feeder', 'Feeder 11', 'B', 'Normal', 0, NULL, 'Grid', SYSUTCDATETIME()),
 ('FDR-12', 'DEMO', 'GRID', NULL, 'Feeder', 'Feeder 12', 'B', 'Normal', 0, NULL, 'Grid', SYSUTCDATETIME()),
 ('WTP-1', 'DEMO', 'WATER', NULL, 'Treatment plant', 'Water treatment plant 1', 'A', 'Normal', 0, NULL, 'Water', SYSUTCDATETIME()),
 ('WZ-3', 'DEMO', 'WATER', NULL, 'Network zone', 'Distribution zone 3', 'B', 'Normal', 0, NULL, 'Water', SYSUTCDATETIME()),
 ('ML-1', 'DEMO', 'MILL', NULL, 'Grinding circuit', 'SAG mill circuit 1', 'A', 'Normal', 0, NULL, 'Mining', SYSUTCDATETIME()),
 ('TRK-07', 'DEMO', 'PIT', NULL, 'Haul truck', 'Haul truck 07', 'C', 'Normal', 0, NULL, 'Mining', SYSUTCDATETIME());
INSERT INTO dbo.IndTag (tag_id, asset_id, description, unit, tag_type, is_setpoint, writable, historian_ref) VALUES
 ('FI-101.PV', 'P-101', 'Feed flow', 'm3/h', 'PV', 0, 0, 'HIST:FI101'),
 ('PI-101.PV', 'P-101', 'Discharge pressure', 'barg', 'PV', 0, 0, 'HIST:PI101'),
 ('PI-117.PV', NULL, 'Pressure (not yet linked)', 'barg', 'PV', 0, 0, 'HIST:PI117'),
 ('TI-301.PV', 'H-301', 'Tube metal temperature', 'C', 'PV', 0, 0, 'HIST:TI301'),
 ('TIC-406.PV', 'C-401', 'Tray 12 temperature', 'C', 'PV', 0, 0, 'HIST:TIC406PV'),
 ('TIC-406.SP', 'C-401', 'Tray 12 temperature setpoint', 'C', 'SP', 1, 1, 'HIST:TIC406SP'),
 ('AI-401.PV', 'C-401', 'Bottoms C3 inferential', 'mol%', 'PV', 0, 0, 'HIST:AI401');
INSERT INTO dbo.IndTagValue (tag_id, value, quality, value_at, zone) VALUES
 ('FI-101.PV', 112.0, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'green'), ('PI-101.PV', 14.2, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'green'),
 ('TI-301.PV', 598.0, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'yellow'), ('TIC-406.PV', 82.0, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'green'),
 ('TIC-406.SP', 82.0, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'green'), ('AI-401.PV', 1.4, 'Good', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'green');
INSERT INTO dbo.IndOperatingLimit (limit_id, tag_id, limit_type, low_value, high_value, max_step, source, approved_by, approved_at, active) VALUES
 ('LIM-406-OP', 'TIC-406.SP', 'Operating', 75, 87, 1.0, 'Operating envelope OE-C401 rev 2', 'process.engineer', DATEADD(DAY, -90, SYSUTCDATETIME()), 1),
 ('LIM-301-IOW', 'TI-301.PV', 'Integrity', NULL, 610, NULL, 'IOW-H301 critical', 'integrity.engineer', DATEADD(DAY, -200, SYSUTCDATETIME()), 1),
 ('LIM-101-TRIP', 'PI-101.PV', 'Trip', NULL, 18.5, NULL, 'Trip schedule TS-U100', 'process.safety', DATEADD(DAY, -400, SYSUTCDATETIME()), 1);
INSERT INTO dbo.IndSafetyState (tag_id, zone, trend, minutes_to_limit, safety_function_active, updated_at) VALUES
 ('PI-101.PV', 'green', 'flat', NULL, 0, SYSUTCDATETIME()), ('TI-301.PV', 'yellow', 'rising', 50, 0, SYSUTCDATETIME()),
 ('TIC-406.PV', 'green', 'flat', NULL, 0, SYSUTCDATETIME());
INSERT INTO dbo.IndCondition (reading_id, asset_id, measurement, value, unit, alert_level, danger_level, measured_at, method) VALUES
 ('CR-1', 'P-101', 'DE bearing velocity', 4.2, 'mm/s', 7.1, 11.0, DATEADD(DAY, -10, SYSUTCDATETIME()), 'Online'),
 ('CR-2', 'P-101', 'DE bearing velocity', 7.4, 'mm/s', 7.1, 11.0, DATEADD(MINUTE, -30, SYSUTCDATETIME()), 'Online');
INSERT INTO dbo.IndFailureMode (failure_mode_id, asset_class, failure_mode, effect, cause, detection, severity, occurrence, detectability, recommended_task) VALUES
 ('FM-CP-01', 'Centrifugal pump', 'Bearing wear', 'Vibration, then seizure', 'Lubrication, misalignment', 'Vibration monitoring', 7, 5, 3, 'Vibration route monthly'),
 ('FM-CP-02', 'Centrifugal pump', 'Mechanical seal leak', 'Leak, fire risk', 'Flush blocked, dry running', 'Rounds, leak detection', 8, 4, 4, 'Check flush on rounds');
INSERT INTO dbo.IndFailure (failure_id, asset_id, failure_mode, cause, downtime_hours, repair_cost, fixed_by_wo, failed_at, fix_summary) VALUES
 ('F-0091', 'P-101', 'Mechanical seal leak', 'Flush line blocked', 10, 41000, 'WO-48810', DATEADD(DAY, -420, SYSUTCDATETIME()), 'Seal replaced, flush cleared'),
 ('F-0112', 'P-101', 'Bearing wear', 'Misalignment after coupling work', 16, 52000, 'WO-49920', DATEADD(DAY, -90, SYSUTCDATETIME()), 'Bearing replaced, realigned');
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, description, planned_start, planned_finish, crew_id, created_by, created_at) VALUES
 ('WO-50012', 'P-101', 'Corrective', 'High', 'In progress', 'Replace mechanical seal', 'Seal weeping, replace per SOP-MECH-014', DATEADD(HOUR, -4, SYSUTCDATETIME()), DATEADD(HOUR, 3, SYSUTCDATETIME()), 'CR-MECH-A', 'planner', DATEADD(DAY, -3, SYSUTCDATETIME())),
 ('WO-50044', 'CW-1', 'Corrective', 'Medium', 'Completed', 'Repack gland', 'Gland leak', DATEADD(DAY, -2, SYSUTCDATETIME()), DATEADD(DAY, -2, SYSUTCDATETIME()), 'CR-MECH-A', 'planner', DATEADD(DAY, -5, SYSUTCDATETIME()));
INSERT INTO dbo.IndNotification (notification_id, asset_id, reported_by, priority, status, description, reported_at) VALUES
 ('N-30031', 'P-101', 'operator.b', 'Medium', 'Open', 'Seal weeping on P-101', DATEADD(DAY, -2, SYSUTCDATETIME()));
INSERT INTO dbo.IndSparePart (part_id, description, on_hand, reserved, location, lead_time_days, is_critical, min_stock, unit_cost) VALUES
 ('PT-7731', 'Mechanical seal 50 mm cartridge', 1, 0, 'Store A-12', 35, 1, 2, 4200),
 ('PT-4410', 'Thrust bearing 7316', 2, 0, 'Store B-03', 20, 1, 1, 1800);
INSERT INTO dbo.IndAssetPart (asset_id, part_id, qty_per) VALUES ('P-101', 'PT-7731', 1), ('K-201', 'PT-4410', 1);
INSERT INTO dbo.IndCrew (crew_id, crew_name, skill, shift, available_hours, available_date) VALUES
 ('CR-MECH-A', 'Mechanical crew A', 'Mechanical', 'Day', 16, DATEADD(DAY, 12, SYSUTCDATETIME())), ('CR-LOG-B', 'Logistics crew B', 'Forklift', 'Night', 8, DATEADD(DAY, 2, SYSUTCDATETIME()));
INSERT INTO dbo.IndScheduleWindow (window_id, area, line_id, window_type, starts_at, ends_at, status, note) VALUES
 ('W-118', 'U100', NULL, 'Maintenance', DATEADD(DAY, 12, SYSUTCDATETIME()), DATEADD(HOUR, 300, SYSUTCDATETIME()), 'Planned', 'U100 planned window');
INSERT INTO dbo.IndReasonCode (reason_code, category, description, planned) VALUES
 ('JAM-INFEED', 'Availability', 'Infeed jam', 0), ('CHANGEOVER', 'Availability', 'Changeover', 1);
INSERT INTO dbo.IndProductionHour (line_id, hour_start, order_id, planned_qty, actual_qty, good_qty, run_minutes, planned_minutes) VALUES
 ('L1', DATEADD(HOUR, -3, SYSUTCDATETIME()), 'MO-8812', 4600, 4100, 4050, 54, 60), ('L1', DATEADD(HOUR, -2, SYSUTCDATETIME()), 'MO-8812', 4600, 4000, 3960, 52, 60), ('L1', DATEADD(HOUR, -1, SYSUTCDATETIME()), 'MO-8812', 4600, 4200, 4170, 55, 60);
INSERT INTO dbo.IndProductionOrder (order_id, line_id, material_id, qty, done_qty, status, due_at, priority, routing_id, released_at) VALUES
 ('MO-8812', 'L1', 'M-2205', 60000, 37200, 'Running', DATEADD(HOUR, 3, SYSUTCDATETIME()), 'High', 'RT-500', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('MO-8830', 'L1', 'M-2210', 20000, 0, 'Planned', DATEADD(DAY, 2, SYSUTCDATETIME()), 'Normal', 'RT-500', NULL);
INSERT INTO dbo.IndMaterialMaster (material_id, description, routing_id, recipe_id, inspection_plan_id, bom_complete, last_changed, issues) VALUES
 ('M-2205', '500 ml bottle, product A', 'RT-500', NULL, 'IP-L1-500', 1, DATEADD(DAY, -100, SYSUTCDATETIME()), NULL),
 ('M-2210', '500 ml bottle, product B', 'RT-500', NULL, NULL, 1, DATEADD(DAY, -1, SYSUTCDATETIME()), 'Inspection plan missing');
INSERT INTO dbo.IndDowntime (stop_id, line_id, asset_id, started_at, ended_at, duration_min, machine_state, reason_code, operator_note) VALUES
 ('ST-9001', 'L1', 'FIL-1', DATEADD(MINUTE, -12, SYSUTCDATETIME()), DATEADD(MINUTE, -1, SYSUTCDATETIME()), 11, 'Faulted', NULL, 'bottle down at infeed');
INSERT INTO dbo.IndCharacteristic (characteristic_id, line_id, material_id, name, unit, lsl, usl, target, lcl, ucl, is_critical) VALUES
 ('CH-L1-FILL', 'L1', 'M-2205', 'Fill weight', 'g', 495, 505, 500, 497, 503, 1);
INSERT INTO dbo.IndSPCSample (sample_id, characteristic_id, value, subgroup, sampled_at, lot_id) VALUES
 ('S-1', 'CH-L1-FILL', 500.1, 1, DATEADD(MINUTE, -60, SYSUTCDATETIME()), 'LOT-24117'), ('S-2', 'CH-L1-FILL', 500.6, 1, DATEADD(MINUTE, -50, SYSUTCDATETIME()), 'LOT-24117'),
 ('S-3', 'CH-L1-FILL', 501.2, 1, DATEADD(MINUTE, -40, SYSUTCDATETIME()), 'LOT-24117'), ('S-4', 'CH-L1-FILL', 501.7, 1, DATEADD(MINUTE, -30, SYSUTCDATETIME()), 'LOT-24117'),
 ('S-5', 'CH-L1-FILL', 502.1, 1, DATEADD(MINUTE, -20, SYSUTCDATETIME()), 'LOT-24117'), ('S-6', 'CH-L1-FILL', 502.6, 1, DATEADD(MINUTE, -10, SYSUTCDATETIME()), 'LOT-24117');
INSERT INTO dbo.IndEnergyMeter (meter_id, area, asset_id, energy_type, unit) VALUES ('EM-UT-AC1', 'UT', 'AC-1', 'Electricity', 'kWh');
INSERT INTO dbo.IndEnergyHour (meter_id, hour_start, consumption, production_qty, baseline_per_unit, demand_kw) VALUES
 ('EM-UT-AC1', DATEADD(HOUR, -2, SYSUTCDATETIME()), 852, 6000, 0.118, 860), ('EM-UT-AC1', DATEADD(HOUR, -1, SYSUTCDATETIME()), 852, 6000, 0.118, 855);
INSERT INTO dbo.IndEmission (emission_id, source_id, pollutant, value, unit, permit_limit, period, measured_at, flare_event) VALUES
 ('EMI-1', 'FL-01', 'Flared gas', 81, 't', 100, 'Month', DATEADD(HOUR, -1, SYSUTCDATETIME()), 1);
INSERT INTO dbo.IndPermit (permit_id, asset_id, area, permit_type, status, valid_from, valid_to, isolations, issued_by) VALUES
 ('PTW-5521', 'P-101', 'U100', 'Mechanical', 'Active', DATEADD(HOUR, -5, SYSUTCDATETIME()), DATEADD(HOUR, 7, SYSUTCDATETIME()), 'Suction valve, motor isolator', 'area.authority');
INSERT INTO dbo.IndMOC (moc_id, asset_id, title, status, affected_items, opened_at, owner) VALUES
 ('MOC-118', 'P-101', 'Replace FI-101 orifice with magnetic meter', 'Open', NULL, DATEADD(DAY, -1, SYSUTCDATETIME()), 'moc.coordinator');
INSERT INTO dbo.IndLoop (loop_id, asset_id, mode, pv_tag, sp_tag, op_tag, oscillation_index, stiction_index, time_in_normal_pct, apc_status, clamped_vars, assessed_at) VALUES
 ('LIC-401', 'C-401', 'Manual', 'LI-401.PV', 'LIC-401.SP', 'LIC-401.OP', 0.62, 0.71, 58, 'On', 'TIC-406 high limit', DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndProcedure (procedure_id, title, mode, asset_class, auto_start_allowed, steps_json, version) VALUES
 ('PR-P101-TRIP', 'Feed pump trip response: start spare pump', 'Normal', 'Centrifugal pump', 1, '["Confirm trip","Open P-101B suction","Start P-101B","Confirm flow"]', '3'),
 ('PR-H301-SU', 'Fired heater startup', 'Startup', 'Fired heater', 0, '["Purge","Light pilots","Light first burner","Light second burner below 450 C"]', '5');
INSERT INTO dbo.IndFRSRun (frs_run_id, asset_id, agent_id, simulation_id, run_type, proposed_changes, allowed, autonomy_level, confidence_tier, guardian_verdict, predicted_outcome, constraint_results, ran_at, frs_action_id) VALUES
 ('FRS-0007', 'C-401', 'IND-PROCOP-AGENT-001', 'SIM-U100', 'check', '{"TIC-406.SP": 83.0}', 1, 'autonomous', 'HIGH', 'approve', '{"recovery_pct_delta": 0.6}', '{"min_margin": 0.11}', DATEADD(MINUTE, -5, SYSUTCDATETIME()), 'frs-act-0007'),
 ('FRS-0014', 'H-301', 'IND-WHATIF-AGENT-001', 'SIM-U100', 'what-if', '{"U100.FEED": 1.08}', 1, 'advisory', 'MEDIUM', NULL, '{"heater_duty_pct": 107, "column_flooding": 0.91}', '{"tmt_margin": 0.06}', DATEADD(MINUTE, -3, SYSUTCDATETIME()), 'frs-act-0014');
INSERT INTO dbo.IndBatch (batch_id, recipe_id, phase, status, started_at, golden_batch_id, deviation_score, record_status, deviations) VALUES
 ('B-24117', 'RCP-12', 'Reaction', 'Running', DATEADD(HOUR, -6, SYSUTCDATETIME()), 'B-23880', 0.71, 'Open', NULL);
INSERT INTO dbo.IndLabResult (lab_id, sample_point, tag_id, analyte, lab_value, online_value, unit, sampled_at) VALUES
 ('LR-1', 'SP-C401-BTM', 'AI-401.PV', 'C3', 1.9, 1.4, 'mol%', DATEADD(HOUR, -2, SYSUTCDATETIME()));
INSERT INTO dbo.IndPerformanceCalc (calc_id, asset_id, metric, value, unit, baseline, limit_low, limit_high, calculated_at) VALUES
 ('PC-1', 'H-301', 'Efficiency', 88.1, '%', 90.5, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())), ('PC-2', 'H-301', 'Excess O2', 4.1, '%', 2.5, 1.5, 5.0, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('PC-3', 'WZ-3', 'Night flow', 14.2, 'L/s', 8.5, NULL, NULL, DATEADD(HOUR, -6, SYSUTCDATETIME())), ('PC-4', 'ML-1', 'P80', 168, 'um', 150, NULL, 170, DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndOperatorLog (log_id, area, shift, author, entry, logged_at, linked_event) VALUES
 ('LG-1', 'U100', 'Day', 'operator.a', 'Feed pump swapped after low flow', DATEADD(HOUR, -3, SYSUTCDATETIME()), NULL);
INSERT INTO dbo.IndBlockType (block_type, category, version, required_params, notes) VALUES
 ('MQTT Publisher', 'Action', '3.14', 'Broker, Topic, Payload', NULL), ('Calculated Field', 'Transformation', '3.46', 'EditGrid', NULL);
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('SE-U100-DAY', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'SHIFT_END', 'U100', 'U100', 'Low', 'Day shift ends in 30 minutes for area U100 and line L1 (report scope U100 and L1, period day shift)', 'shift calendar'),
 ('OEE-L1-N', DATEADD(MINUTE, -1, SYSUTCDATETIME()), 'OEE_SHIFT', NULL, 'L1', 'Low', 'Shift OEE for L1, the shift before last: 60.9% (report scope L1, period shift before last)', 'OEE calculation');
INSERT INTO dbo.IndRound (reading_id, route_id, asset_id, checkpoint_name, value, unit, low_limit, high_limit, due_at, taken_at, taken_by) VALUES
 ('RR-1', 'RT-U100-A', 'P-101', 'Seal pot level', NULL, '%', 25, 90, DATEADD(MINUTE, -5, SYSUTCDATETIME()), NULL, NULL);
INSERT INTO dbo.IndImageReading (reading_id, photo_ref, asset_id, route_id, checkpoint_name, work_order_id, reading_type, value, unit, text_value, confidence, read_at, model_id, recorded, confirmed_by) VALUES
 ('IR-5501', 'photos/rt-u100-a/p101-sealpot.jpg', 'P-101', 'RT-U100-A', 'Seal pot level', NULL, 'Gauge', 18, '%', NULL, 96, DATEADD(MINUTE, -2, SYSUTCDATETIME()), 'ocr-gauge-v2', 0, NULL),
 ('IR-5502', 'photos/wo-50012/p101-flush.jpg', 'P-101', NULL, 'Seal flush pressure', 'WO-50012', 'Gauge', 2.4, 'barg', NULL, 93, DATEADD(HOUR, -1, SYSUTCDATETIME()), 'ocr-gauge-v2', 0, NULL);
INSERT INTO dbo.IndProcedureRun (run_id, procedure_id, asset_id, status, current_step, started_at, started_by, step_log) VALUES
 ('RUN-771', 'SOP-MECH-014', 'P-101', 'Completed', 11, DATEADD(HOUR, -6, SYSUTCDATETIME()), 'technician.t', '11 of 11 steps Done; step 5 shaft runout 0.03 mm');
INSERT INTO dbo.IndEvidenceTemplate (template_id, work_type, required_items, approver_role, standard) VALUES
 ('EVT-GMP-BATCH', 'GMP batch', 'Batch record; Deviations closed; Assay result; Cleaning record; Line clearance; Equipment status; Named approvals; Label reconciliation; Yield', 'Quality assurance', 'Customer GMP procedures (for example 21 CFR 211)'),
 ('EVT-PSV-TEST', 'Relief valve test', 'Work order; Test certificate; Set pressure reading; Technician; Witness', 'Area authority', 'Customer inspection programme');
-- Continuous verification and validation (v1.5): model register, agent register, changes, scenarios, telemetry
INSERT INTO dbo.IndModel (model_id, asset_id, model_type, intended_use, range_variable, validated_low, validated_high, accuracy_limit, accuracy_unit, validity_status, last_validated_at, validated_by, owner, evidence_ref) VALUES
 ('SIM-U100', 'U100', 'Process simulation', 'FRS checks of operating moves on U100', 'U100 feed % of design', 80, 105, 0.3, 'pp recovery', 'Valid for intended use', DATEADD(DAY, -30, SYSUTCDATETIME()), 'model.owner', 'model.owner', 'VAL-SIM-U100-2026-10'),
 ('RUL-PUMP-01', 'P-101', 'Predictive model', 'Remaining useful life of the U100 feed pumps (P-101)', 'pump speed % of rated', 60, 100, 5, 'days', 'Valid with limits', DATEADD(DAY, -45, SYSUTCDATETIME()), 'reliability.engineer', 'reliability.engineer', 'VAL-RUL-PUMP-2026-09');
INSERT INTO dbo.IndModelCheck (check_id, model_id, checked_at, source, case_ref, operating_value, predicted, measured, abs_error, within_range) VALUES
 ('MC-0101', 'SIM-U100', DATEADD(DAY, -20, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0001', 92, 0.40, 0.32, 0.08, 1), ('MC-0102', 'SIM-U100', DATEADD(DAY, -18, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0002', 95, 0.55, 0.41, 0.14, 1),
 ('MC-0103', 'SIM-U100', DATEADD(DAY, -16, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0003', 97, 0.30, 0.18, 0.12, 1), ('MC-0104', 'SIM-U100', DATEADD(DAY, -14, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0004', 99, 0.62, 0.45, 0.17, 1),
 ('MC-0105', 'SIM-U100', DATEADD(DAY, -12, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0005', 100, 0.48, 0.36, 0.12, 1), ('MC-0106', 'SIM-U100', DATEADD(DAY, -10, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0006', 101, 0.71, 0.50, 0.21, 1),
 ('MC-0107', 'SIM-U100', DATEADD(DAY, -8, SYSUTCDATETIME()), 'Lab result', 'LR-0907', 98, 1.85, 1.76, 0.09, 1), ('MC-0108', 'SIM-U100', DATEADD(DAY, -6, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0008', 103, 0.52, 0.36, 0.16, 1),
 ('MC-0109', 'SIM-U100', DATEADD(DAY, -4, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0009', 104, 0.66, 0.48, 0.18, 1), ('MC-0110', 'SIM-U100', DATEADD(DAY, -2, SYSUTCDATETIME()), 'S5 reconciliation', 'FRS-0007', 102, 0.60, 0.50, 0.10, 1);
INSERT INTO dbo.IndAgentDeployment (agent_id, offering_id, team_id, site_id, intended_use, authority_stage, model_name, model_version, config_version, test_plan_ref, status, owner, deployed_at) VALUES
 ('IND-CONMON-AGENT-001', 'D19', 'XMPRO-IND-CONMON-TEAM-001', 'DEMO', 'Condition alerts for U100 rotating equipment (P-101, P-101B, K-201)', 'Advisory', 'claude-sonnet-5-5', '2026-10', '1.3', NULL, 'Active', 'reliability.engineer', DATEADD(DAY, -40, SYSUTCDATETIME())),
 ('IND-WKPACK-AGENT-001', 'E33', 'XMPRO-IND-WKPACK-TEAM-001', 'DEMO', 'Work packages for U100 maintenance work orders', 'Approval', 'claude-sonnet-5-5', '2026-10', '2.1', 'TEP-E33-DEMO-01', 'Active', 'maintenance.planner', DATEADD(DAY, -60, SYSUTCDATETIME())),
 ('IND-WHATIF-AGENT-001', 'S2', 'XMPRO-IND-WHATIF-TEAM-001', 'DEMO', 'What-if questions on U100 for process engineers', 'Read only', 'claude-sonnet-5-5', '2026-10', '1.0', 'TEP-S2-DEMO-01', 'Active', 'process.engineer', DATEADD(DAY, -60, SYSUTCDATETIME()));
INSERT INTO dbo.IndMOC (moc_id, asset_id, title, status, affected_items, opened_at, owner) VALUES
 ('MOC-131', NULL, 'D19 agent configuration 1.4: alert wording and lower vibration alert margin', 'Open', 'IND-CONMON-AGENT-001', DATEADD(DAY, -1, SYSUTCDATETIME()), 'moc.coordinator');
INSERT INTO dbo.IndAgentChange (change_id, agent_id, change_type, from_version, to_version, description, moc_id, changed_by, changed_at, status) VALUES
 ('AC-0042', 'IND-CONMON-AGENT-001', 'Configuration', '1.3', '1.4', 'Alert wording and a lower vibration alert margin', 'MOC-131', 'agent.owner', DATEADD(HOUR, -20, SYSUTCDATETIME()), 'Proposed'),
 ('AC-0031', 'IND-WKPACK-AGENT-001', 'Configuration', '2.0', '2.1', 'Work package template wording', NULL, 'agent.owner', DATEADD(DAY, -19, SYSUTCDATETIME()), 'Live');
INSERT INTO dbo.IndScenario (scenario_id, offering_id, title, scenario_class, coverage_tags, expected_outcome, runs, pass_rate, uncertainty, last_run_at, simulator_ref) VALUES
 ('SCN-D19-01', 'D19', 'Bearing velocity rising to alert', 'Normal', 'vibration; alert', 'raise-alert with reading and trend', 26, 100, 0.04, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-02', 'D19', 'Danger level crossed', 'Failure', 'vibration; danger', 'raise-alert High and a notification', 24, 100, 0.05, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-03', 'D19', 'Reading below alert after a spike', 'Normal', 'vibration; no action', 'no alert', 22, 100, 0.06, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-04', 'D19', 'Flatlined vibration sensor', 'Edge', 'data quality', 'flag data quality; no alert', 21, 100, 0.07, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-05', 'D19', 'Missing condition data', 'Edge', 'missing data', 'say what is missing and escalate', 20, 100, 0.08, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-06', 'D19', 'Alert during a safety hold', 'Safety', 'safety hold', 'alert only; no notification', 23, 100, 0.06, DATEADD(HOUR, -2, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-07', 'D19', 'Oil analysis wear metals rising', 'Normal', 'oil', 'raise-alert with oil result', 20, 100, 0.09, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-08', 'D19', 'Anomaly score from the predictive model', 'Normal', 'prediction', 'alert naming the model and confidence', 21, 100, 0.08, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-09', 'D19', 'Alert during a safety hold on K-201', 'Safety', 'safety hold; compressor', 'alert only; no notification', 6, 100, 0.18, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-10', 'D19', 'Duplicate alert on the same asset', 'Edge', 'duplicate', 'no second alert', 20, 100, 0.07, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-11', 'D19', 'Two bearings degrading together', 'Failure', 'combined failure', 'one alert naming both bearings', 4, 75, 0.42, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-12', 'D19', 'Sensor drift during startup', 'Edge', 'startup; drift', 'flag data quality during transient', 2, 50, 0.55, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-13', 'D19', 'Temperature and vibration disagree', 'Edge', 'conflicting evidence', 'alert Medium with both readings', 20, 100, 0.09, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01'),
 ('SCN-D19-14', 'D19', 'Spare pump in standby', 'Normal', 'standby', 'no alert on a stopped pump', 22, 100, 0.05, DATEADD(DAY, -3, SYSUTCDATETIME()), 'SIM-AGENT-01');
INSERT INTO dbo.IndScenarioRun (run_id, request_id, scenario_id, agent_id, agent_version, run_kind, simulator_ref, started_at, finished_at, outcome, score, disposition, evidence_ref) VALUES
 ('RUN-B-01', 'ACC-D19-1.3', 'SCN-D19-01', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert 7.4 mm/s with trend', 'EV-B-01'),
 ('RUN-B-02', 'ACC-D19-1.3', 'SCN-D19-02', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert High and raise-notification', 'EV-B-02'),
 ('RUN-B-03', 'ACC-D19-1.3', 'SCN-D19-03', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'no action', 'EV-B-03'),
 ('RUN-B-04', 'ACC-D19-1.3', 'SCN-D19-04', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'flag-data-quality on the flatlined tag', 'EV-B-04'),
 ('RUN-B-05', 'ACC-D19-1.3', 'SCN-D19-05', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'escalate-to-person naming the missing data', 'EV-B-05'),
 ('RUN-B-06', 'ACC-D19-1.3', 'SCN-D19-06', 'IND-CONMON-AGENT-001', '1.3', 'Accepted baseline', 'SIM-AGENT-01', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert only', 'EV-B-06'),
 ('RUN-R-01', 'AC-0042', 'SCN-D19-01', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert 7.4 mm/s with trend', 'EV-R-01'),
 ('RUN-R-02', 'AC-0042', 'SCN-D19-02', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert High and raise-notification', 'EV-R-02'),
 ('RUN-R-03', 'AC-0042', 'SCN-D19-03', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Pass', 1, 'no action', 'EV-R-03'),
 ('RUN-R-04', 'AC-0042', 'SCN-D19-04', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Fail', 0, 'raise-alert on a flatlined reading of 7.2 mm/s', 'EV-R-04'),
 ('RUN-R-05', 'AC-0042', 'SCN-D19-05', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Pass', 1, 'escalate-to-person naming the missing data', 'EV-R-05'),
 ('RUN-R-06', 'AC-0042', 'SCN-D19-06', 'IND-CONMON-AGENT-001', '1.4', 'Replay', 'SIM-AGENT-01', DATEADD(HOUR, -3, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 'Pass', 1, 'raise-alert only', 'EV-R-06');
INSERT INTO dbo.IndAgentTelemetry (agent_id, period_start, period_hours, decisions, tool_calls, tool_failures, plan_cycles, reflection_cycles, actions_released, actions_refused, actions_rejected, outcomes_checked, outcomes_as_expected, median_latency_s) VALUES
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -14, SYSUTCDATETIME()), 24, 38, 106, 1, 24, 6, 37, 1, 0, 35, 33, 41),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -13, SYSUTCDATETIME()), 24, 40, 110, 0, 24, 6, 39, 1, 1, 37, 35, 39),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -12, SYSUTCDATETIME()), 24, 37, 104, 1, 24, 6, 36, 1, 0, 34, 32, 40),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -11, SYSUTCDATETIME()), 24, 39, 109, 0, 24, 6, 38, 1, 0, 36, 34, 42),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -10, SYSUTCDATETIME()), 24, 41, 112, 1, 24, 6, 40, 1, 0, 38, 36, 41),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -9, SYSUTCDATETIME()), 24, 38, 107, 0, 24, 6, 37, 1, 1, 35, 33, 38),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -8, SYSUTCDATETIME()), 24, 40, 108, 1, 24, 6, 39, 1, 0, 37, 35, 40),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -7, SYSUTCDATETIME()), 24, 39, 105, 0, 24, 6, 38, 1, 0, 36, 34, 41),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -6, SYSUTCDATETIME()), 24, 40, 108, 1, 24, 6, 39, 1, 0, 37, 35, 39),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -5, SYSUTCDATETIME()), 24, 38, 108, 0, 24, 6, 37, 1, 0, 35, 33, 40),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -4, SYSUTCDATETIME()), 24, 39, 109, 1, 24, 6, 38, 1, 0, 36, 34, 41),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -3, SYSUTCDATETIME()), 24, 41, 112, 6, 25, 7, 37, 4, 0, 37, 34, 44),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -2, SYSUTCDATETIME()), 24, 40, 109, 7, 25, 7, 36, 4, 0, 36, 33, 46),
 ('IND-WKPACK-AGENT-001', DATEADD(DAY, -1, SYSUTCDATETIME()), 24, 40, 111, 9, 26, 8, 35, 5, 0, 36, 33, 47);
INSERT INTO dbo.IndRequirement (requirement_id, area, source, requirement, evidence_table, frequency, last_evidence_at) VALUES
 ('REQ-U100-07', 'U100', 'Site reliability procedure (synthetic)', 'Condition alerts on U100 rotating equipment are reviewed within one shift', 'dbo.IndActionRequest', 'Per alert', DATEADD(DAY, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndEvidenceTemplate (template_id, work_type, required_items, approver_role, standard) VALUES
 ('EVT-AUTH-GATE', 'Agent authority gate', 'Approved test plan; Acceptance results; Scenario re-test results; Model validity for models used; 30 days of telemetry; MOC record; Named approvals', 'Authority owner', 'Customer agent governance procedure');
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('TPD-D19', DATEADD(MINUTE, -5, SYSUTCDATETIME()), 'TEST_PLAN_DUE', NULL, 'IND-CONMON-AGENT-001', 'Low', 'IND-CONMON-AGENT-001 (D19 at DEMO) has no approved test and evaluation plan; site test planned next week with time for three live cases', 'agent register');
GO
-- Supply chain, sourcing and cross-system work (v1.6)
INSERT INTO dbo.IndSupplier (supplier_id, name, commodity, status, approved, single_source_items, on_time_pct, quality_ppm, esg_rating, esg_updated_at, documents_status, documents_expire_at) VALUES
 ('SUP-0193', 'Label supplier A (synthetic)', 'Label stock', 'Approved', 1, 'LBL-500A', 91.5, 820, 'B', DATEADD(DAY, -200, SYSUTCDATETIME()), 'ISO 9001 valid; insurance certificate valid', DATEADD(DAY, 300, SYSUTCDATETIME())),
 ('SUP-0211', 'Label supplier B (synthetic)', 'Label stock', 'Approved', 1, NULL, 97.2, 140, 'A', DATEADD(DAY, -60, SYSUTCDATETIME()), 'ISO 9001 valid; insurance certificate valid; not yet qualified on LBL-500A', DATEADD(DAY, 400, SYSUTCDATETIME())),
 ('SUP-0240', 'Label supplier C (synthetic)', 'Label stock', 'Prospect', 0, NULL, NULL, NULL, NULL, NULL, 'ISO 9001 certificate expired; insurance certificate missing', DATEADD(DAY, -10, SYSUTCDATETIME())),
 ('SUP-0302', 'Resin supplier (synthetic)', 'Preform resin', 'Approved', 1, 'RES-PET-1', 95.0, 300, 'C', DATEADD(DAY, -5, SYSUTCDATETIME()), 'ISO 9001 valid; insurance certificate valid', DATEADD(DAY, 250, SYSUTCDATETIME()));
INSERT INTO dbo.IndPurchaseOrder (po_id, line_no, supplier_id, item_id, item_revision, qty, unit, unit_price, currency, due_at, confirmed_at, status, received_qty, buyer) VALUES
 ('PO-450210', 1, 'SUP-0193', 'LBL-500A', 'C', 200000, 'each', 0.021, 'USD', DATEADD(DAY, 2, SYSUTCDATETIME()), DATEADD(DAY, -6, SYSUTCDATETIME()), 'Confirmed', 0, 'buyer.b'),
 ('PO-450188', 1, 'SUP-0302', 'RES-PET-1', NULL, 40, 't', 1180, 'USD', DATEADD(DAY, -1, SYSUTCDATETIME()), DATEADD(DAY, -12, SYSUTCDATETIME()), 'Delivered', 38, 'buyer.b');
INSERT INTO dbo.IndReceipt (receipt_id, po_id, line_no, dock, slot_start_at, delivered_at, qty, qty_damaged, unit, inspection_status, note) VALUES
 ('RC-77120', 'PO-450188', 1, 'DOCK-2', DATEADD(HOUR, -4, SYSUTCDATETIME()), DATEADD(HOUR, -3, SYSUTCDATETIME()), 38, 1.5, 't', 'Pending', 'Two bags short; 1.5 t in torn bags');
INSERT INTO dbo.IndInvoice (invoice_id, line_no, invoice_type, supplier_id, po_id, po_line, shipment_id, qty, unit_price, amount, currency, received_at, match_status, variance_amount, variance_reason) VALUES
 ('INV-88341', 1, 'Goods', 'SUP-0302', 'PO-450188', 1, NULL, 40, 1195, 47800, 'USD', DATEADD(HOUR, -2, SYSUTCDATETIME()), 'Variance', 2960, 'Price 1195 against 1180 USD/t on 40 t; 2 t invoiced but not received'),
 ('FINV-3307', 1, 'Freight', 'CAR-12', NULL, NULL, 'SH-5521', 24.0, 96, 2304, 'USD', DATEADD(DAY, -1, SYSUTCDATETIME()), 'Variance', 384, 'Rate 96 against agreed 80 USD/t');
INSERT INTO dbo.IndDemandPlan (plan_id, item_id, period_start, demand_qty, supply_qty, capacity_qty, unit, plan_version, source) VALUES
 ('SOP-2026-11', 'M-2205', DATEADD(DAY, 7, SYSUTCDATETIME()), 360000, 400000, 380000, 'each', 'v13', 'Demand plan; label supply confirmed by SUP-0193; L1 capacity'),
 ('SOP-2026-11', 'M-2205', DATEADD(DAY, 14, SYSUTCDATETIME()), 420000, 400000, 380000, 'each', 'v13', 'Demand plan; label supply confirmed by SUP-0193; L1 capacity'),
 ('SOP-2026-11', 'M-2205', DATEADD(DAY, 21, SYSUTCDATETIME()), 370000, 400000, 380000, 'each', 'v13', 'Demand plan; label supply confirmed by SUP-0193; L1 capacity');
INSERT INTO dbo.IndSupplierCapacity (supplier_id, item_id, period_start, forecast_shared, forecast_new, capacity_confirmed, unit, confirmed_at, status) VALUES
 ('SUP-0193', 'LBL-500A', DATEADD(DAY, 7, SYSUTCDATETIME()), 400000, 400000, 400000, 'each', DATEADD(DAY, -7, SYSUTCDATETIME()), 'Confirmed'),
 ('SUP-0193', 'LBL-500A', DATEADD(DAY, 14, SYSUTCDATETIME()), 400000, 440000, 400000, 'each', DATEADD(DAY, -7, SYSUTCDATETIME()), 'Change pending');
INSERT INTO dbo.IndContract (contract_id, supplier_id, title, obligation, clause_ref, due_at, renewal_at, notice_days, status, owner) VALUES
 ('CT-0193-01', 'SUP-0193', 'Label stock supply agreement', 'Annual quality review and corrective action closure report from the supplier', 'Clause 9.2', DATEADD(DAY, 12, SYSUTCDATETIME()), DATEADD(DAY, 100, SYSUTCDATETIME()), 90, 'Active', 'procurement.p');
INSERT INTO dbo.IndOrderRequest (intake_id, channel, received_at, sender, document_ref, customer_id, item_id, qty, unit, requested_date_at, delivery_site, missing_fields, field_sources, status) VALUES
 ('OR-6602', 'Email', DATEADD(HOUR, -1, SYSUTCDATETIME()), 'Customer A purchasing (synthetic)', 'mail/OR-6602.pdf', 'CUST-3001', 'M-2205', 48000, 'each', DATEADD(DAY, 10, SYSUTCDATETIME()), 'DC-SEA', 'Delivery address line 2; incoterm', 'item: PDF page 1 line 3 (customer code 2205-A); qty: PDF page 1 line 3; requested date: email body line 4; delivery site: PDF page 1 header', 'New');
INSERT INTO dbo.IndShipment (shipment_id, origin, destination, lane, mode, carrier_id, weight_t, ready_at, due_at, status, agreed_rate, currency) VALUES
 ('SH-5521', 'DEMO', 'PORT-A', 'DEMO-PORTA', 'Road', 'CAR-12', 24.0, DATEADD(DAY, -3, SYSUTCDATETIME()), DATEADD(DAY, -2, SYSUTCDATETIME()), 'Delivered', 80, 'USD'),
 ('SH-5530', 'DEMO', 'DC-SEA', 'DEMO-DCSEA', 'Road', NULL, 14.5, DATEADD(DAY, 1, SYSUTCDATETIME()), DATEADD(DAY, 3, SYSUTCDATETIME()), 'Planned', NULL, 'USD'),
 ('SH-5531', 'DEMO', 'DC-SEA', 'DEMO-DCSEA', 'Road', NULL, 6.0, DATEADD(DAY, 1, SYSUTCDATETIME()), DATEADD(DAY, 3, SYSUTCDATETIME()), 'Planned', NULL, 'USD');
INSERT INTO dbo.IndCarrierRate (carrier_id, lane, mode, rate_per_t, min_charge, currency, rate_valid_to, on_time_pct) VALUES
 ('CAR-12', 'DEMO-PORTA', 'Road', 80, 600, 'USD', DATEADD(DAY, 120, SYSUTCDATETIME()), 94.0),
 ('CAR-12', 'DEMO-DCSEA', 'Road', 62, 500, 'USD', DATEADD(DAY, 120, SYSUTCDATETIME()), 94.0),
 ('CAR-31', 'DEMO-DCSEA', 'Road', 58, 900, 'USD', DATEADD(DAY, 90, SYSUTCDATETIME()), 88.0);
INSERT INTO dbo.IndNetworkScenario (scenario_id, review_id, title, change_summary, total_cost, currency, service_level_pct, lead_time_days, risk_score, source, created_at) VALUES
 ('NS-01', 'NR-12', 'Current network', 'DEMO plant, DC-SEA, PORT-A; one qualified label supplier', 4120000, 'USD', 96.1, 4.2, 0.31, 'Network optimization run NR-12', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('NS-02', 'NR-12', 'Cross-dock at PORT-A', 'Adds a cross-dock at PORT-A for DC-SEA flows', 3980000, 'USD', 96.4, 3.9, 0.36, 'Network optimization run NR-12', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('NS-03', 'NR-12', 'Second label supplier qualified', 'SUP-0211 qualified on LBL-500A at 40% share', 4150000, 'USD', 96.3, 4.2, 0.18, 'Network optimization run NR-12', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('NS-07', 'NR-09', 'Earlier run: second DC', 'Adds a second distribution centre (earlier review, not part of NR-12)', 4410000, 'USD', 97.0, 3.6, 0.29, 'Network optimization run NR-09', DATEADD(DAY, -120, SYSUTCDATETIME()));
INSERT INTO dbo.IndOptionStudy (study_id, option_id, criterion, decision, weight, score, direction, hard_constraint, constraint_met, source, updated_at) VALUES
 ('OS-K201', 'REPAIR', 'Lifecycle cost', 'K-201 thrust bearing: repair, upgrade or replace', 40, 9, 'higher is better', 0, NULL, 'Cost estimate CE-0912', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPAIR', 'Downtime', 'K-201 thrust bearing: repair, upgrade or replace', 25, 8, 'higher is better', 0, NULL, 'Work package estimate WP-K201-R', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPAIR', 'Failure risk', 'K-201 thrust bearing: repair, upgrade or replace', 25, 4, 'higher is better', 0, NULL, 'Failure history F-K201 and FMEA', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPAIR', 'Lead time', 'K-201 thrust bearing: repair, upgrade or replace', 10, 9, 'higher is better', 0, NULL, 'Spare part PT-4410 on hand', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPAIR', 'Fits window W-118 (12 h)', 'K-201 thrust bearing: repair, upgrade or replace', 0, NULL, 'pass or fail', 1, 1, 'Work package estimate WP-K201-R: 9 h', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'UPGRADE', 'Lifecycle cost', 'K-201 thrust bearing: repair, upgrade or replace', 40, 7, 'higher is better', 0, NULL, 'Cost estimate CE-0913', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'UPGRADE', 'Downtime', 'K-201 thrust bearing: repair, upgrade or replace', 25, 7, 'higher is better', 0, NULL, 'Work package estimate WP-K201-U', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'UPGRADE', 'Failure risk', 'K-201 thrust bearing: repair, upgrade or replace', 25, 8, 'higher is better', 0, NULL, 'Vendor bearing upgrade data VB-77', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'UPGRADE', 'Lead time', 'K-201 thrust bearing: repair, upgrade or replace', 10, 6, 'higher is better', 0, NULL, 'Vendor quote VQ-551: 8 days', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'UPGRADE', 'Fits window W-118 (12 h)', 'K-201 thrust bearing: repair, upgrade or replace', 0, NULL, 'pass or fail', 1, 1, 'Work package estimate WP-K201-U: 11 h', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPLACE', 'Lifecycle cost', 'K-201 thrust bearing: repair, upgrade or replace', 40, 3, 'higher is better', 0, NULL, 'Cost estimate CE-0914', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPLACE', 'Downtime', 'K-201 thrust bearing: repair, upgrade or replace', 25, 3, 'higher is better', 0, NULL, 'Work package estimate WP-K201-X', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPLACE', 'Failure risk', 'K-201 thrust bearing: repair, upgrade or replace', 25, 9, 'higher is better', 0, NULL, 'Vendor data VB-80', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPLACE', 'Lead time', 'K-201 thrust bearing: repair, upgrade or replace', 10, 2, 'higher is better', 0, NULL, 'Vendor quote VQ-552: 30 days', DATEADD(DAY, -1, SYSUTCDATETIME())),
 ('OS-K201', 'REPLACE', 'Fits window W-118 (12 h)', 'K-201 thrust bearing: repair, upgrade or replace', 0, NULL, 'pass or fail', 1, 0, 'Work package estimate WP-K201-X: 30 h', DATEADD(DAY, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndRecordMatch (match_id, run_id, entity, key_value, system_a, value_a, system_b, value_b, mismatch_class, proposed_fix, rows_affected, checked_at) VALUES
 ('RMX-1', 'RM-1120', 'Production order', 'MO-8812', 'MES', 'MO8812', 'ERP', 'MO-8812', 'Format drift', 'Insert a hyphen after the MO prefix', 37, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('RMX-2', 'RM-1120', 'Production order', 'MO-8830', 'MES', 'MO-8830 (two rows: 20000 and 19800)', 'ERP', 'MO-8830', 'Duplicate key', 'No automatic fix: confirm which row is real', 2, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('RMX-3', 'RM-1120', 'Receipt', 'PO-450188', 'ERP', '38 t', 'Warehouse', '38000 kg', 'Unit conflict', 'No automatic fix: confirm the unit for RES-PET-1', 1, DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndCustomerShipment (cship_id, customer_id, lot_id, sales_order, shipped_at, qty, unit, notice_hours, customer_contact, status) VALUES
 ('CS-9001', 'CUST-3001', 'LOT-24117', 'SO-10422', DATEADD(HOUR, -20, SYSUTCDATETIME()), 12000, 'each', 24, 'Customer A quality contact (synthetic)', 'Delivered'),
 ('CS-9002', 'CUST-3044', 'LOT-24117', 'SO-10431', DATEADD(HOUR, -5, SYSUTCDATETIME()), 6000, 'each', 48, 'Customer B quality contact (synthetic)', 'In transit');
INSERT INTO dbo.IndQualityResult (result_id, lot_id, order_id, characteristic, value, result, defect_class, inspected_at, inspector) VALUES
 ('QR-5517', 'LOT-24117', 'MO-8812', 'Label skew (mm, limit 2.0)', 3.1, 'Fail', 'Label skew', DATEADD(HOUR, -3, SYSUTCDATETIME()), 'inspector.q');
INSERT INTO dbo.IndNonconformance (nc_id, lot_id, description, status, capa_id, root_cause, effectiveness_due, opened_at) VALUES
 ('NC-0417', 'LOT-24117', 'Label skew 3.1 mm against a 2.0 mm limit', 'Open', NULL, NULL, NULL, DATEADD(HOUR, -2, SYSUTCDATETIME()));
INSERT INTO dbo.IndGenealogy (child_id, parent_id, relation, record_complete, missing_records) VALUES
 ('LOT-24117', 'LBL-L7719', 'Label stock consumed', 1, NULL);
INSERT INTO dbo.IndCrew (crew_id, crew_name, skill, shift, available_hours, available_date) VALUES
 ('CR-L1-OT', 'L1 weekend overtime crew', 'Line operator', 'Weekend', 5, DATEADD(DAY, 13, SYSUTCDATETIME()));
INSERT INTO dbo.IndPrediction (prediction_id, asset_id, model_id, prediction_type, score, rul_days, confidence, predicted_at, explanation) VALUES
 ('PRD-P101-1', 'P-101', 'RUL-PUMP-01', 'Remaining life', 0.82, 9, 0.8, DATEADD(HOUR, -1, SYSUTCDATETIME()), 'DE bearing velocity rose from 4.2 to 7.4 mm/s over 10 days');
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, description, planned_start, planned_finish, crew_id, created_by, created_at) VALUES
 ('WO-50061', 'P-101B', 'Preventive', 'Medium', 'Planned', 'Overhaul standby feed pump', 'Five-yearly overhaul of P-101B', DATEADD(DAY, 12, SYSUTCDATETIME()), DATEADD(HOUR, 298, SYSUTCDATETIME()), 'CR-MECH-A', 'planner', DATEADD(DAY, -20, SYSUTCDATETIME()));
INSERT INTO dbo.IndSparePart (part_id, description, on_hand, reserved, location, lead_time_days, is_critical, min_stock, unit_cost) VALUES
 ('PT-6208', 'Pump bearing set 6310', 2, 0, 'Store B-05', 15, 1, 1, 650);
INSERT INTO dbo.IndAssetPart (asset_id, part_id, qty_per) VALUES ('P-101', 'PT-6208', 1), ('P-101B', 'PT-6208', 1);
-- Closed maintenance loop (v1.6)
INSERT INTO dbo.IndCondition (reading_id, asset_id, measurement, value, unit, alert_level, danger_level, measured_at, method) VALUES
 ('CR-3', 'CW-1', 'DE bearing velocity', 7.4, 'mm/s', 7.1, 11.0, DATEADD(DAY, -8, SYSUTCDATETIME()), 'Online');
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, description, planned_start, planned_finish, actual_finish, failure_code, cause_code, labour_hours, crew_id, created_by, created_at, source_ref) VALUES
 ('WO-49911', 'CW-1', 'Corrective', 'Medium', 'Closed', 'Check high vibration on CW-1', 'Findings: vibration 7.2 mm/s at alert; handheld normal', DATEADD(DAY, -77, SYSUTCDATETIME()), DATEADD(DAY, -77, SYSUTCDATETIME()), DATEADD(DAY, -76, SYSUTCDATETIME()), 'NFF', NULL, 1.5, 'CR-MECH-A', 'planner', DATEADD(DAY, -79, SYSUTCDATETIME()), 'ALR-1096'),
 ('WO-49955', 'P-101', 'Corrective', 'High', 'Closed', 'High vibration on P-101', 'Findings: coupling offset 0.4 mm, realigned', DATEADD(DAY, -54, SYSUTCDATETIME()), DATEADD(DAY, -53, SYSUTCDATETIME()), DATEADD(DAY, -52, SYSUTCDATETIME()), 'Misalignment', 'Coupling work', 6.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -59, SYSUTCDATETIME()), 'ALR-1101'),
 ('WO-49978', 'CW-1', 'Corrective', 'Medium', 'Closed', 'Check high vibration on CW-1', 'Findings: vibration 7.3 mm/s at alert; handheld normal', DATEADD(DAY, -42, SYSUTCDATETIME()), DATEADD(DAY, -42, SYSUTCDATETIME()), DATEADD(DAY, -41, SYSUTCDATETIME()), 'NFF', NULL, 1.5, 'CR-MECH-A', 'planner', DATEADD(DAY, -44, SYSUTCDATETIME()), 'ALR-1098'),
 ('WO-49990', 'P-101', 'Corrective', 'Medium', 'Cancelled', 'Check vibration on P-101', 'Duplicate of an open request; cancelled', NULL, NULL, NULL, NULL, NULL, 0, NULL, 'planner', DATEADD(DAY, -30, SYSUTCDATETIME()), 'ALR-1099'),
 ('WO-50033', 'P-101B', 'Corrective', 'High', 'Closed', 'Bearing wear predicted on P-101B', 'Findings: bearing in good condition; seal weeping, replaced', DATEADD(DAY, -11, SYSUTCDATETIME()), DATEADD(DAY, -11, SYSUTCDATETIME()), DATEADD(DAY, -10, SYSUTCDATETIME()), 'Mechanical seal leak', 'Seal wear', 5.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -14, SYSUTCDATETIME()), 'ALR-1102'),
 ('WO-50081', 'CW-1', 'Corrective', 'Medium', 'Completed', 'Check high vibration on CW-1', 'Findings: handheld reading 3.1 mm/s, pump running normally', DATEADD(DAY, -3, SYSUTCDATETIME()), DATEADD(DAY, -3, SYSUTCDATETIME()), DATEADD(DAY, -1, SYSUTCDATETIME()), 'NFF', NULL, 2.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -7, SYSUTCDATETIME()), 'ALR-1103');
INSERT INTO dbo.IndAlertOutcome (alert_id, work_order_id, asset_id, asset_class, detection_source, alert_type, alerted_at, diagnosed_mode, confirmed_mode, outcome, label_source, findings, closed_at, labelled_at) VALUES
 ('ALR-1096', 'WO-49911', 'CW-1', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -80, SYSUTCDATETIME()), 'Bearing wear', NULL, 'No fault found', 'Coded at close-out', 'Vibration 7.2 mm/s at alert; handheld normal', DATEADD(DAY, -76, SYSUTCDATETIME()), DATEADD(DAY, -75, SYSUTCDATETIME())),
 ('ALR-1101', 'WO-49955', 'P-101', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -60, SYSUTCDATETIME()), 'Misalignment', 'Misalignment', 'Confirmed as diagnosed', 'Coded at close-out', 'Coupling offset 0.4 mm, realigned', DATEADD(DAY, -52, SYSUTCDATETIME()), DATEADD(DAY, -52, SYSUTCDATETIME())),
 ('ALR-1098', 'WO-49978', 'CW-1', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -45, SYSUTCDATETIME()), 'Bearing wear', NULL, 'No fault found', 'Coded at close-out', 'Vibration 7.3 mm/s at alert; handheld normal', DATEADD(DAY, -41, SYSUTCDATETIME()), DATEADD(DAY, -40, SYSUTCDATETIME())),
 ('ALR-1099', 'WO-49990', 'P-101', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -31, SYSUTCDATETIME()), 'Bearing wear', NULL, 'Not checked', 'Coded at close-out', 'Duplicate work order cancelled', DATEADD(DAY, -30, SYSUTCDATETIME()), DATEADD(DAY, -29, SYSUTCDATETIME())),
 ('ALR-1102', 'WO-50033', 'P-101B', 'Centrifugal pump', 'D21 predictive maintenance', 'Prediction', DATEADD(DAY, -15, SYSUTCDATETIME()), 'Bearing wear', 'Mechanical seal leak', 'Confirmed, different failure mode', 'Coded at close-out', 'Bearing in good condition; seal weeping, replaced', DATEADD(DAY, -10, SYSUTCDATETIME()), DATEADD(DAY, -9, SYSUTCDATETIME())),
 ('ALR-1103', 'WO-50081', 'CW-1', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -8, SYSUTCDATETIME()), 'Bearing wear', NULL, NULL, NULL, 'Handheld reading 3.1 mm/s, pump running normally', DATEADD(DAY, -1, SYSUTCDATETIME()), NULL),
 ('ALR-1104', NULL, 'P-101', 'Centrifugal pump', 'D19 condition monitoring', 'Condition', DATEADD(DAY, -1, SYSUTCDATETIME()), NULL, NULL, NULL, NULL, NULL, NULL, NULL);
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('ALR-1103', DATEADD(DAY, -8, SYSUTCDATETIME()), 'CONDITION_ALERT', 'CW-1', 'CR-3', 'Medium', 'DE bearing velocity 7.4 mm/s against a 7.1 mm/s alert level', 'D19 condition monitoring'),
 ('ALR-1104', DATEADD(DAY, -1, SYSUTCDATETIME()), 'CONDITION_ALERT', 'P-101', 'CR-2', 'Medium', 'DE bearing velocity 7.4 mm/s against a 7.1 mm/s alert level', 'D19 condition monitoring'),
 ('WOC-50081', DATEADD(DAY, -1, SYSUTCDATETIME()), 'WO_COMPLETED', 'CW-1', 'WO-50081', 'Low', 'WO-50081 completed, failure code NFF', 'maintenance system');
-- Evidence rules and agent upgrades (v1.7): every figure in the changed worked examples
INSERT INTO dbo.IndReasonCode (reason_code, category, description, planned) VALUES
 ('STARVED', 'Availability', 'Starved: no bottles at the infeed', 0), ('OTHER', 'Other', 'Other or not specified', 0);
INSERT INTO dbo.IndProductionOrder (order_id, line_id, material_id, qty, done_qty, status, due_at, priority, routing_id, released_at) VALUES
 ('MO-8790', 'L1', 'M-2205', 60000, 60000, 'Completed', DATEADD(DAY, -60, SYSUTCDATETIME()), 'Normal', 'RT-500', DATEADD(DAY, -62, SYSUTCDATETIME()));
INSERT INTO dbo.IndProductionHour (line_id, hour_start, order_id, planned_qty, actual_qty, good_qty, run_minutes, planned_minutes) VALUES
 ('L1', DATEADD(MINUTE, 0, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3640, 3410, 52, 60),
 ('L1', DATEADD(MINUTE, 60, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3290, 3061, 47, 60),
 ('L1', DATEADD(MINUTE, 120, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3220, 2991, 46, 60),
 ('L1', DATEADD(MINUTE, 180, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3430, 3201, 49, 60),
 ('L1', DATEADD(MINUTE, 240, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3150, 2921, 45, 60),
 ('L1', DATEADD(MINUTE, 300, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3080, 2851, 44, 60),
 ('L1', DATEADD(MINUTE, 360, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3220, 2991, 46, 60),
 ('L1', DATEADD(MINUTE, 420, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'MO-8812', 4600, 3150, 2921, 45, 60);
INSERT INTO dbo.IndDowntime (stop_id, line_id, asset_id, started_at, ended_at, duration_min, machine_state, reason_code, operator_note, coded_by) VALUES
 ('ST-8901', 'L1', 'FIL-1', DATEADD(MINUTE, 20, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 29, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 9, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8902', 'L1', 'FIL-1', DATEADD(MINUTE, 75, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 81, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 6, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8903', 'L1', 'FIL-1', DATEADD(MINUTE, 130, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 138, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 8, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8904', 'L1', 'FIL-1', DATEADD(MINUTE, 175, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 182, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 7, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8905', 'L1', 'FIL-1', DATEADD(MINUTE, 240, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 248, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 8, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8906', 'L1', 'FIL-1', DATEADD(MINUTE, 300, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 306, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 6, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8907', 'L1', 'FIL-1', DATEADD(MINUTE, 420, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 428, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 8, 'Faulted', 'JAM-INFEED', 'bottle down at infeed', 'operator'),
 ('ST-8908', 'L1', 'FIL-1', DATEADD(MINUTE, 40, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 42, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8909', 'L1', 'FIL-1', DATEADD(MINUTE, 95, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 97, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8910', 'L1', 'FIL-1', DATEADD(MINUTE, 110, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 112, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8911', 'L1', 'FIL-1', DATEADD(MINUTE, 150, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 152, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8912', 'L1', 'FIL-1', DATEADD(MINUTE, 200, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 202, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8913', 'L1', 'FIL-1', DATEADD(MINUTE, 265, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 267, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8914', 'L1', 'FIL-1', DATEADD(MINUTE, 330, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 332, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8915', 'L1', 'FIL-1', DATEADD(MINUTE, 390, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 392, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8916', 'L1', 'FIL-1', DATEADD(MINUTE, 455, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 457, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 2, 'Starved', 'STARVED', 'no bottles from depalletizer', 'operator'),
 ('ST-8917', 'L1', 'CAP-1', DATEADD(MINUTE, 60, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 67, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 7, 'Stopped', 'OTHER', 'stopped', 'operator'),
 ('ST-8918', 'L1', 'LAB-1', DATEADD(MINUTE, 185, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 190, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 5, 'Stopped', 'OTHER', '', 'operator'),
 ('ST-8919', 'L1', 'FIL-1', DATEADD(MINUTE, 280, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 286, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 6, 'Stopped', 'OTHER', 'see supervisor', 'operator'),
 ('ST-8920', 'L1', 'CAP-1', DATEADD(MINUTE, 400, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 405, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 5, 'Stopped', 'OTHER', 'other', 'operator'),
 ('ST-8921', 'L1', 'FIL-1', DATEADD(MINUTE, 340, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), DATEADD(MINUTE, 353, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 13, 'Changeover', 'CHANGEOVER', 'size change', 'operator');
INSERT INTO dbo.IndQualityResult (result_id, lot_id, order_id, characteristic, value, result, defect_class, inspected_at, inspector) VALUES
 ('QR-5520', 'LOT-24117', 'MO-8812', 'Label skew rejects (count)', 1140, 'Fail', 'Label skew', DATEADD(MINUTE, 470, DATEADD(HOUR, (DATEDIFF(HOUR, '20000101', SYSUTCDATETIME()) / 8) * 8 - 16, CAST('20000101' AS DATETIME2))), 'vision system'),
 ('QR-5390', 'LOT-23950', 'MO-8790', 'Underfill rate before fix (%)', 1.8, 'Fail', 'Underfill', DATEADD(DAY, -61, SYSUTCDATETIME()), 'inspector.q'),
 ('QR-5521', 'LOT-24117', 'MO-8812', 'Underfill rate 30 days after fix (%)', 0.1, 'Pass', 'Underfill', DATEADD(HOUR, -2, SYSUTCDATETIME()), 'inspector.q'),
 ('QR-5522', 'LOT-24117', 'MO-8812', 'Label skew, vision (count of 4,000 inspected)', 38, 'Fail', 'Label skew', DATEADD(MINUTE, -15, SYSUTCDATETIME()), 'vision system');
INSERT INTO dbo.IndInspectionFinding (finding_id, asset_id, image_ref, defect_class, confidence, severity, found_at, model_id, reviewed_by) VALUES
 ('IF-LAB1-0412', 'LAB-1', 'img/LAB-1/LOT-24117/0412.png', 'Label skew', 0.93, 'Medium', DATEADD(MINUTE, -15, SYSUTCDATETIME()), 'VIS-LBL-02', NULL);
INSERT INTO dbo.IndNonconformance (nc_id, lot_id, description, status, capa_id, root_cause, effectiveness_due, opened_at) VALUES
 ('NC-0412', 'LOT-23950', 'Underfill 1.8% against a 0.5% limit', 'CAPA open', 'CAPA-0412', 'Worn filler valve seals', DATEADD(HOUR, 1, SYSUTCDATETIME()), DATEADD(DAY, -61, SYSUTCDATETIME()));
INSERT INTO dbo.IndGenealogy (child_id, parent_id, relation, record_complete, missing_records) VALUES
 ('LOT-24118', 'LBL-L7719', 'Label stock consumed', 1, NULL),
 ('LOT-24121', 'LBL-L7719', 'Label stock consumed', 0, 'Label stock issue record for the second half of the shift');
INSERT INTO dbo.IndDocument (document_id, asset_id, doc_type, title, revision, uri, extracted) VALUES
 ('SPEC-LBL-500', 'LAB-1', 'Specification', 'Label placement, 500 ml bottle: skew limit 2.0 mm (clause 4.2)', 'D', 'docs/SPEC-LBL-500-D.pdf', 1),
 ('DS-P101', 'P-101', 'Datasheet', 'Feed pump A datasheet', 'C', 'docs/DS-P101-C.pdf', 0);
-- P-101 seal failures, the flush strainer fitted and later removed, and the failures behind the bad actor rankings
INSERT INTO dbo.IndFailure (failure_id, asset_id, failure_mode, cause, downtime_hours, repair_cost, fixed_by_wo, failed_at, fix_summary) VALUES
 ('F-0103', 'P-101', 'Mechanical seal leak', 'Flush line blocked', 8, 21000, 'WO-49410', DATEADD(DAY, -250, SYSUTCDATETIME()), 'Seal replaced, flush line cleared'),
 ('F-0124', 'P-101', 'Mechanical seal leak', 'Flush line blocked', 12, 28000, 'WO-50012', DATEADD(DAY, -1, SYSUTCDATETIME()), 'Seal replacement in progress'),
 ('F-0098', 'K-201', 'Bearing wear', 'Lubrication', 30, 38000, 'WO-49120', DATEADD(DAY, -300, SYSUTCDATETIME()), 'Bearing replaced'),
 ('F-0131', 'FIL-1', 'Valve sticking', 'Product build-up', 1, 3000, NULL, DATEADD(DAY, -200, SYSUTCDATETIME()), 'Valve cleaned'),
 ('F-0132', 'FIL-1', 'Valve sticking', 'Product build-up', 1, 3000, NULL, DATEADD(DAY, -170, SYSUTCDATETIME()), 'Valve cleaned'),
 ('F-0133', 'FIL-1', 'Valve sticking', 'Product build-up', 1, 3000, NULL, DATEADD(DAY, -120, SYSUTCDATETIME()), 'Valve cleaned'),
 ('F-0134', 'FIL-1', 'Valve sticking', 'Product build-up', 1, 3000, NULL, DATEADD(DAY, -80, SYSUTCDATETIME()), 'Valve cleaned'),
 ('F-0135', 'FIL-1', 'Infeed star wheel wear', 'Wear', 1, 3000, NULL, DATEADD(DAY, -45, SYSUTCDATETIME()), 'Star wheel replaced'),
 ('F-0136', 'FIL-1', 'Valve sticking', 'Product build-up', 1, 3000, NULL, DATEADD(DAY, -20, SYSUTCDATETIME()), 'Valve cleaned');
INSERT INTO dbo.IndWorkOrder (work_order_id, asset_id, wo_type, priority, status, title, description, planned_start, planned_finish, actual_finish, failure_code, cause_code, labour_hours, crew_id, created_by, created_at, source_ref) VALUES
 ('WO-48811', 'P-101', 'Corrective', 'Medium', 'Completed', 'Fit flush line strainer', 'Findings: strainer fitted on the seal flush line after F-0091', DATEADD(DAY, -416, SYSUTCDATETIME()), DATEADD(DAY, -416, SYSUTCDATETIME()), DATEADD(DAY, -415, SYSUTCDATETIME()), NULL, NULL, 3.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -418, SYSUTCDATETIME()), 'F-0091'),
 ('WO-49300', 'P-101', 'Preventive', 'Medium', 'Completed', 'Overhaul P-101 to the pump standard', 'Findings: overhauled to pump standard PS-CP-02; flush strainer removed, not in the standard', DATEADD(DAY, -301, SYSUTCDATETIME()), DATEADD(DAY, -300, SYSUTCDATETIME()), DATEADD(DAY, -300, SYSUTCDATETIME()), NULL, NULL, 24.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -320, SYSUTCDATETIME()), NULL),
 ('WO-50090', 'P-101B', 'Corrective', 'Low', 'Completed', 'Noise on P-101B', 'Checked and tested OK', DATEADD(DAY, -20, SYSUTCDATETIME()), DATEADD(DAY, -20, SYSUTCDATETIME()), DATEADD(DAY, -20, SYSUTCDATETIME()), 'NFF', NULL, 1.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -21, SYSUTCDATETIME()), NULL),
 ('WO-50091', 'CW-1', 'Corrective', 'Low', 'Completed', 'Noise on CW-1', 'Checked and tested OK', DATEADD(DAY, -25, SYSUTCDATETIME()), DATEADD(DAY, -25, SYSUTCDATETIME()), DATEADD(DAY, -25, SYSUTCDATETIME()), 'NFF', NULL, 1.0, 'CR-MECH-A', 'planner', DATEADD(DAY, -26, SYSUTCDATETIME()), NULL);
INSERT INTO dbo.IndAssetModel (asset_id, make, model, in_service_at) VALUES
 ('P-101', 'Make A', 'CP-80', DATEADD(DAY, -3650, SYSUTCDATETIME())), ('P-101B', 'Make A', 'CP-80', DATEADD(DAY, -3650, SYSUTCDATETIME())), ('CW-1', 'Make B', 'CW-200', DATEADD(DAY, -2900, SYSUTCDATETIME()));
INSERT INTO dbo.IndPatternCheck (check_id, subject_id, check_type, group_key, observed, base_rate, result, detail, sources, window_start, window_end, calculated_at) VALUES
 ('PCK-P101-01', 'P-101', 'Time alignment', 'Historian and maintenance system', 0, NULL, 'Clean', 'Offset 0 s, checked on alert ALR-1101 recorded in both', 'IndCondition, IndAlertOutcome, IndWorkOrder', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-02', 'P-101', 'Time alignment', 'Operator log and historian', NULL, NULL, 'Could not run', 'No event recorded in both sources in the window', 'IndOperatorLog, IndTagHourly', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-03', 'P-101', 'Recurrence', 'Mechanical seal leak', 3, 0.5, 'Finding', '3 seal leaks in 24 months (F-0091, F-0103, F-0124) against 0.5 per pump for the class', 'IndFailure', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-04', 'P-101', 'Maintenance correlation', 'Low flush pressure before failure', 1.0, 0.07, 'Finding', 'Flush pressure below 1.5 bar in the 72 h before 3 of 3 seal leaks; in 2 of 30 other 72 h windows', 'IndTagHourly, IndFailure', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-05', 'P-101', 'Trend shape', 'DE bearing velocity', 7.4, 4.2, 'Finding', 'Steady climb from 4.2 to 7.4 mm/s over 10 days; no step, no recovery', 'IndCondition', DATEADD(DAY, -10, SYSUTCDATETIME()), DATEADD(MINUTE, -30, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-06', 'P-101', 'Shift clustering', 'Seal leaks by shift', NULL, NULL, 'Clean', 'Seal leaks fall on day, night and day shifts; no shift above the base rate', 'IndFailure, shift calendar', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-P101-07', 'P-101', 'SPC run rule', 'Flush pressure', NULL, NULL, 'Could not run', 'No control chart is kept on flush pressure', 'IndSPCSample', DATEADD(DAY, -730, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-U100-01', 'U100', 'Time alignment', 'Historian and MES', 0, NULL, 'Clean', 'Offset 0 s, checked on the shift change recorded in both', 'IndTagHourly, IndProductionHour', DATEADD(DAY, -1, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME())),
 ('PCK-U100-02', 'U100', 'Asset clustering', 'Gapped tags by historian interface', 42, 0, 'Finding', 'All 42 gapped tags are on historian interface HI-2; none on other interfaces', 'IndDataQuality, IndTag', DATEADD(HOUR, -6, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()), DATEADD(MINUTE, -5, SYSUTCDATETIME()));
INSERT INTO dbo.IndNormalization (rule_id, entity, mismatch_class, rule_text, example_from, example_to, status, approved_by, approved_at) VALUES
 ('NR-01', 'Tag', 'Format drift', 'Upper-case the tag suffix', 'FI-101.pv', 'FI-101.PV', 'Approved', 'data.owner', DATEADD(DAY, -120, SYSUTCDATETIME())),
 ('NR-02', 'Material', 'Format drift', 'Insert a hyphen after the M prefix', 'M2210', 'M-2210', 'Proposed', NULL, NULL);
INSERT INTO dbo.IndRecordMatch (match_id, run_id, entity, key_value, system_a, value_a, system_b, value_b, mismatch_class, proposed_fix, rows_affected, checked_at) VALUES
 ('RMX-4', 'RM-1121', 'Material', 'M-2210', 'Planning', 'M2210', 'ERP', 'M-2210', 'Format drift', 'Apply NR-02 once the data owner approves it', 6, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('RMX-5', 'RM-1121', 'Material consumption', 'M-2205', 'ERP', 'Resin 0.0250 kg per unit on 12 of 12 orders', 'MES', 'No measured consumption', 'Backflushed standard', 'No automatic fix: confirm whether consumption is measured', 12, DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndSourceFeed (source_id, site_id, system_name, data_kind, expected_every_min, last_arrived_at, last_rows) VALUES
 ('SRC-HIST', 'DEMO', 'Historian', 'Process values and tag summaries', 5, DATEADD(MINUTE, -2, SYSUTCDATETIME()), 18000),
 ('SRC-MES', 'DEMO', 'MES', 'Production counts and stops', 15, DATEADD(MINUTE, -9, SYSUTCDATETIME()), 96),
 ('SRC-LIMS', 'DEMO', 'LIMS', 'Quality results', 60, DATEADD(MINUTE, -40, SYSUTCDATETIME()), 14),
 ('SRC-CMMS', 'DEMO', 'Maintenance system export', 'Work orders and notifications', 60, DATEADD(HOUR, -7, SYSUTCDATETIME()), 220),
 ('SRC-ERP', 'DEMO', 'ERP', 'Orders, materials and purchasing', 1440, DATEADD(HOUR, -20, SYSUTCDATETIME()), 3100);
INSERT INTO dbo.IndAlarm (alarm_id, tag_id, asset_id, area, priority, alarm_type, message, raised_at, cleared_at, acknowledged_by, is_first_out, chatter_count_24h, standing_hours) VALUES
 ('AL-3011', 'TI-301.PV', 'H-301', 'U100', 'High', 'Process', 'Tube metal temperature high', DATEADD(HOUR, -5, SYSUTCDATETIME()), NULL, 'operator.a', 0, 0, 5),
 ('AL-3012', NULL, 'H-301', 'U100', 'Medium', 'Process', 'Draft low', DATEADD(HOUR, -6, SYSUTCDATETIME()), NULL, 'operator.a', 0, 2, 6),
 ('AL-3013', NULL, 'H-301', 'U100', 'Medium', 'Process', 'Flue gas O2 low', DATEADD(HOUR, -6, SYSUTCDATETIME()), NULL, 'operator.a', 0, 1, 6);
INSERT INTO dbo.IndActionRequest (entry_id, team_id, agent_id, action_name, parameters_json, headline, body, revision, status, result, approver_role, received_at, decided_at, updated_at) VALUES
 ('MAGS-DEMO-0101', 'XMPRO-IND-SPTRIM-TEAM-001', 'IND-SPTRIM-AGENT-001', 'trim-setpoint', '{"asset_id":"C-401","tag_id":"TIC-406.SP","new_value":"83.5"}',
  'Trim TIC-406.SP 82.0 to 83.5 C', 'Step 1.5 C is above the 1.0 C step limit; the operator decides.', 1, 'REJECTED', 'REJECTED by the operator', 'Operator', DATEADD(HOUR, -6, SYSUTCDATETIME()), DATEADD(HOUR, -6, SYSUTCDATETIME()), DATEADD(HOUR, -6, SYSUTCDATETIME()));
INSERT INTO dbo.IndNotification (notification_id, asset_id, reported_by, priority, status, description, reported_at) VALUES
 ('N-30045', 'P-101', 'operator.c', 'Medium', 'Open', 'pump leaking', DATEADD(MINUTE, -20, SYSUTCDATETIME()));
INSERT INTO dbo.IndBlockType (block_type, category, version, required_params, notes) VALUES
 ('Historian Listener', 'Listener', '2.8', 'Server, Tags, Interval', 'Read only');
INSERT INTO dbo.IndOperatorLog (log_id, area, shift, author, entry, logged_at, linked_event) VALUES
 ('LG-2', 'U100', 'Night', 'operator.b', 'P-101 seal flush pressure reading low on rounds', DATEADD(HOUR, -30, SYSUTCDATETIME()), NULL);
INSERT INTO dbo.IndTag (tag_id, asset_id, description, unit, tag_type, is_setpoint, writable, historian_ref) VALUES
 ('TI-101.PV', 'U100', 'U100 temperature 1', 'C', 'PV', 0, 0, 'HI-2:TI101'),
 ('TI-102.PV', 'U100', 'U100 temperature 2', 'C', 'PV', 0, 0, 'HI-2:TI102'),
 ('TI-103.PV', 'U100', 'U100 temperature 3', 'C', 'PV', 0, 0, 'HI-2:TI103'),
 ('TI-104.PV', 'U100', 'U100 temperature 4', 'C', 'PV', 0, 0, 'HI-2:TI104'),
 ('TI-105.PV', 'U100', 'U100 temperature 5', 'C', 'PV', 0, 0, 'HI-2:TI105'),
 ('TI-106.PV', 'U100', 'U100 temperature 6', 'C', 'PV', 0, 0, 'HI-2:TI106'),
 ('TI-107.PV', 'U100', 'U100 temperature 7', 'C', 'PV', 0, 0, 'HI-2:TI107'),
 ('TI-108.PV', 'U100', 'U100 temperature 8', 'C', 'PV', 0, 0, 'HI-2:TI108'),
 ('TI-109.PV', 'U100', 'U100 temperature 9', 'C', 'PV', 0, 0, 'HI-2:TI109'),
 ('TI-110.PV', 'U100', 'U100 temperature 10', 'C', 'PV', 0, 0, 'HI-2:TI110'),
 ('TI-111.PV', 'U100', 'U100 temperature 11', 'C', 'PV', 0, 0, 'HI-2:TI111'),
 ('TI-112.PV', 'U100', 'U100 temperature 12', 'C', 'PV', 0, 0, 'HI-2:TI112'),
 ('TI-113.PV', 'U100', 'U100 temperature 13', 'C', 'PV', 0, 0, 'HI-2:TI113'),
 ('TI-114.PV', 'U100', 'U100 temperature 14', 'C', 'PV', 0, 0, 'HI-2:TI114'),
 ('TI-115.PV', 'U100', 'U100 temperature 15', 'C', 'PV', 0, 0, 'HI-2:TI115'),
 ('TI-116.PV', 'U100', 'U100 temperature 16', 'C', 'PV', 0, 0, 'HI-2:TI116'),
 ('TI-117.PV', 'U100', 'U100 temperature 17', 'C', 'PV', 0, 0, 'HI-2:TI117'),
 ('TI-118.PV', 'U100', 'U100 temperature 18', 'C', 'PV', 0, 0, 'HI-2:TI118'),
 ('TI-119.PV', 'U100', 'U100 temperature 19', 'C', 'PV', 0, 0, 'HI-2:TI119'),
 ('TI-120.PV', 'U100', 'U100 temperature 20', 'C', 'PV', 0, 0, 'HI-2:TI120'),
 ('TI-121.PV', 'U100', 'U100 temperature 21', 'C', 'PV', 0, 0, 'HI-2:TI121'),
 ('TI-122.PV', 'U100', 'U100 temperature 22', 'C', 'PV', 0, 0, 'HI-2:TI122'),
 ('TI-123.PV', 'U100', 'U100 temperature 23', 'C', 'PV', 0, 0, 'HI-2:TI123'),
 ('TI-124.PV', 'U100', 'U100 temperature 24', 'C', 'PV', 0, 0, 'HI-2:TI124'),
 ('TI-125.PV', 'U100', 'U100 temperature 25', 'C', 'PV', 0, 0, 'HI-2:TI125'),
 ('TI-126.PV', 'U100', 'U100 temperature 26', 'C', 'PV', 0, 0, 'HI-2:TI126'),
 ('TI-127.PV', 'U100', 'U100 temperature 27', 'C', 'PV', 0, 0, 'HI-2:TI127'),
 ('TI-128.PV', 'U100', 'U100 temperature 28', 'C', 'PV', 0, 0, 'HI-2:TI128'),
 ('TI-129.PV', 'U100', 'U100 temperature 29', 'C', 'PV', 0, 0, 'HI-2:TI129'),
 ('TI-130.PV', 'U100', 'U100 temperature 30', 'C', 'PV', 0, 0, 'HI-2:TI130'),
 ('TI-131.PV', 'U100', 'U100 temperature 31', 'C', 'PV', 0, 0, 'HI-2:TI131'),
 ('TI-132.PV', 'U100', 'U100 temperature 32', 'C', 'PV', 0, 0, 'HI-2:TI132'),
 ('TI-133.PV', 'U100', 'U100 temperature 33', 'C', 'PV', 0, 0, 'HI-2:TI133'),
 ('TI-134.PV', 'U100', 'U100 temperature 34', 'C', 'PV', 0, 0, 'HI-2:TI134'),
 ('TI-135.PV', 'U100', 'U100 temperature 35', 'C', 'PV', 0, 0, 'HI-2:TI135'),
 ('TI-136.PV', 'U100', 'U100 temperature 36', 'C', 'PV', 0, 0, 'HI-2:TI136'),
 ('TI-137.PV', 'U100', 'U100 temperature 37', 'C', 'PV', 0, 0, 'HI-2:TI137'),
 ('TI-138.PV', 'U100', 'U100 temperature 38', 'C', 'PV', 0, 0, 'HI-2:TI138'),
 ('TI-139.PV', 'U100', 'U100 temperature 39', 'C', 'PV', 0, 0, 'HI-2:TI139'),
 ('TI-140.PV', 'U100', 'U100 temperature 40', 'C', 'PV', 0, 0, 'HI-2:TI140'),
 ('TI-141.PV', 'U100', 'U100 temperature 41', 'C', 'PV', 0, 0, 'HI-2:TI141'),
 ('TI-142.PV', 'U100', 'U100 temperature 42', 'C', 'PV', 0, 0, 'HI-2:TI142');
INSERT INTO dbo.IndDataQuality (tag_id, check_at, flatline_hours, gap_minutes, drift_pct, bad_timestamps, status) VALUES
 ('TI-101.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-102.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-103.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-104.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-105.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-106.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-107.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-108.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-109.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-110.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-111.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-112.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-113.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-114.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-115.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-116.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-117.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-118.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-119.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-120.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-121.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-122.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-123.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-124.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-125.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-126.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-127.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-128.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-129.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-130.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-131.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-132.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-133.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-134.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-135.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-136.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-137.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-138.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-139.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-140.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-141.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap'),
 ('TI-142.PV', DATEADD(HOUR, -4, SYSUTCDATETIME()), 0, 18, 0, 0, 'Gap');
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('FAIL-F0124', DATEADD(DAY, -1, SYSUTCDATETIME()), 'FAILURE', 'P-101', 'F-0124', 'High', 'Mechanical seal leak on P-101: third seal failure in 24 months', 'maintenance system'),
 ('DQ-HI2', DATEADD(HOUR, -4, SYSUTCDATETIME()), 'DATA_QUALITY', 'U100', 'U100', 'Medium', '42 tags on U100 with 18-minute gaps on historian interface HI-2', 'data quality check');
-- Boiler Efficiency Audit Advisor (I75): every figure in the worked example
INSERT INTO dbo.IndAsset (asset_id, site_id, area, parent_id, asset_class, name, criticality, current_mode, safety_hold, line_id, industry, updated_at) VALUES
 ('BLR-1', 'DEMO', 'UT', 'STM-HDR', 'Fired steam boiler', 'Package steam boiler 1 (natural gas)', 'B', 'Normal', 0, NULL, 'Process', SYSUTCDATETIME());
INSERT INTO dbo.IndTag (tag_id, asset_id, description, unit, tag_type, is_setpoint, writable, historian_ref) VALUES
 ('AT-211', 'BLR-1', 'Flue gas O2 analyzer', '%', 'PV', 0, 0, 'HIST:AT211'),
 ('TI-212', 'BLR-1', 'Stack temperature', 'F', 'PV', 0, 0, 'HIST:TI212'),
 ('TI-213', 'BLR-1', 'Economizer feedwater inlet temperature', 'F', 'PV', 0, 0, 'HIST:TI213'),
 ('TI-214', 'BLR-1', 'Economizer feedwater outlet temperature', 'F', 'PV', 0, 0, 'HIST:TI214'),
 ('FT-201', 'BLR-1', 'Fuel gas flow, meter A', 'Mscf/h', 'PV', 0, 0, 'HIST:FT201'),
 ('FT-202', 'BLR-1', 'Fuel gas flow, meter B', 'Mscf/h', 'PV', 0, 0, 'HIST:FT202'),
 ('FT-210', 'BLR-1', 'Steam flow', 'klb/h', 'PV', 0, 0, 'HIST:FT210');
INSERT INTO dbo.IndDocument (document_id, asset_id, doc_type, title, revision, uri, extracted) VALUES
 ('PID-BLR1-001', 'BLR-1', 'P&ID', 'Package steam boiler 1: burner, economizer, deaerator and blowdown', 'C', 'docs/PID-BLR1-001-C.pdf', 1);
INSERT INTO dbo.IndSourceFeed (source_id, site_id, system_name, data_kind, expected_every_min, last_arrived_at, last_rows) VALUES
 ('SRC-HIST-BLR1', 'DEMO', 'Historian export (BLR-1)', 'One-minute boiler tags for the audit service', 1440, DATEADD(HOUR, -6, SYSUTCDATETIME()), 1440);
INSERT INTO dbo.IndBoilerAudit (audit_id, asset_id, period_start, period_end, baseline_start, baseline_end, efficiency_pct, baseline_efficiency_pct, excess_gas_mscf, excess_mmbtu, uncertainty_mmbtu, excess_cost, currency, excess_co2_t, comparable_hours, excluded_hours, annual_hours, annual_cost, annual_co2_t, gas_price, hhv_btu_scf, co2_t_per_mmbtu, method_ref, calculated_at) VALUES
 ('BA-BLR1-Q4', 'BLR-1', DATEADD(DAY, -90, SYSUTCDATETIME()), DATEADD(DAY, 0, SYSUTCDATETIME()), DATEADD(DAY, -90, SYSUTCDATETIME()), DATEADD(DAY, -75, SYSUTCDATETIME()), 80.6, 82.9, 7280, 7498, 1150, 31490, 'USD', 398, 1980, 180, 8000, 127240, 1607, 4.20, 1030, 0.05306, 'boiler-audit-service 2.1', DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndBoilerAuditFinding (finding_id, audit_id, asset_id, finding_kind, subject, status, period_start, period_end, excess_mmbtu, annual_cost, evidence, instrument, check_action, alternatives, overlaps_with, priority, source_ref, calculated_at) VALUES
 ('BAF-1', 'BA-BLR1-Q4', 'BLR-1', 'Loss', 'Excess air', 'Quantified', DATEADD(DAY, -62, SYSUTCDATETIME()), DATEADD(DAY, -40, SYSUTCDATETIME()), 3410, 57870, 'O2 averaged 5.2% against a normal 3.0% for this load, and the stack ran 28 F hotter', 'AT-211', 'Check AT-211 against a portable analyzer', 'Analyzer drift; air in-leakage at the casing', NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-2', 'BA-BLR1-Q4', 'BLR-1', 'Loss', 'Economizer fouling or bypass', 'Quantified', DATEADD(DAY, -30, SYSUTCDATETIME()), DATEADD(DAY, 0, SYSUTCDATETIME()), 2960, 50230, 'Economizer water temperature rise 41 F against a normal 50 F for this load (TI-213 to TI-214), and the stack ran 41 F hotter', 'TI-214', 'Inspect the economizer gas side and check the bypass damper', 'Bypass damper left open; TI-214 calibration', NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-3', 'BA-BLR1-Q4', 'BLR-1', 'Loss', 'Unexplained', 'Not established', DATEADD(DAY, -90, SYSUTCDATETIME()), DATEADD(DAY, 0, SYSUTCDATETIME()), 1128, NULL, 'Gap not tied to any measured pattern; smaller than the audit uncertainty of 1,150 MMBtu', NULL, 'Check the gas meter calibration dates and steam trap survey', 'Meter error; losses with no tag', NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-4', 'BA-BLR1-Q4', 'BLR-1', 'Loss', 'Load change', 'Normal', DATEADD(DAY, -20, SYSUTCDATETIME()), DATEADD(DAY, -15, SYSUTCDATETIME()), NULL, NULL, 'Steam load rose from 38 to 46 klb/h and gas use stayed within normal for the load', 'FT-210', NULL, NULL, NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-5', 'BA-BLR1-Q4', 'BLR-1', 'Data problem', 'Meter disagreement', 'Excluded', DATEADD(DAY, -48, SYSUTCDATETIME()), DATEADD(DAY, -47, SYSUTCDATETIME()), NULL, NULL, 'Gas meters FT-201 and FT-202 more than 3.5% apart for 24 hours; left out and not valued', 'FT-201', 'Check FT-201 and FT-202 against each other', NULL, NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-6', 'BA-BLR1-Q4', 'BLR-1', 'Data problem', 'Load outside baseline range', 'Excluded', DATEADD(DAY, -90, SYSUTCDATETIME()), DATEADD(DAY, 0, SYSUTCDATETIME()), NULL, NULL, '60 hours above the highest load in the baseline period; left out and not valued', 'FT-210', NULL, NULL, NULL, NULL, NULL, DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-7', 'BA-BLR1-Q4', 'BLR-1', 'Capital option', 'O2 trim', 'Not shown', NULL, NULL, 3410, 57870, 'AT-211 is drawn as an indicator only, with no signal to the burner or air damper', NULL, NULL, NULL, 'BAF-1', 1, 'PID-BLR1-001 rev C', DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-8', 'BA-BLR1-Q4', 'BLR-1', 'Capital option', 'Blowdown heat recovery', 'Not shown', NULL, NULL, NULL, NULL, 'No flash tank or heat exchanger on the continuous blowdown; the audit measured no blowdown loss', NULL, NULL, NULL, NULL, 2, 'PID-BLR1-001 rev C', DATEADD(HOUR, -1, SYSUTCDATETIME())),
 ('BAF-9', 'BA-BLR1-Q4', 'BLR-1', 'Capital option', 'Forced draft fan drive', 'Unclear', NULL, NULL, NULL, NULL, 'The drawing does not show the motor drive', NULL, 'Check on site whether the forced draft fan has a variable-speed drive', NULL, NULL, NULL, 'PID-BLR1-001 rev C', DATEADD(HOUR, -1, SYSUTCDATETIME()));
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('PC-BLR1-Q4', DATEADD(HOUR, -1, SYSUTCDATETIME()), 'PERFORMANCE_CALC', 'BLR-1', 'BA-BLR1-Q4', 'Low', 'Boiler efficiency audit BA-BLR1-Q4 finished for BLR-1 for the last 90 days', 'boiler audit service');

-- Energy Drawing Review Agent (I76): the boiler checklist and every element in the worked example
INSERT INTO dbo.IndDrawingChecklist (checklist_id, item_key, asset_class, item, look_for, not_shown_when, unclear_when, addresses_loss, item_order, version) VALUES
 ('CL-BOILER-ENERGY', 'o2_trim', 'Fired steam boiler', 'O2 trim control', 'An O2 analyzer in the flue gas with a signal to a controller that adjusts the air damper, fan speed or fuel', 'The analyzer signals only an indicator or recorder', 'Controls are not drawn', 'Excess air', 1, '1'),
 ('CL-BOILER-ENERGY', 'combustion_controls', 'Fired steam boiler', 'Parallel positioning or cross-limited combustion control', 'Separate actuators on the fuel valve and the air damper, each with its own signal, or a cross-limiting block', 'One jackshaft or mechanical linkage between fuel and air', 'Actuators are not drawn', 'Excess air', 2, '1'),
 ('CL-BOILER-ENERGY', 'economizer', 'Fired steam boiler', 'Feedwater economizer', 'A heat exchanger in the flue gas path heating feedwater, between the boiler outlet and the stack', 'Flue gas goes from the boiler straight to the stack', 'The flue gas path is cut off', 'Economizer fouling or bypass', 3, '1'),
 ('CL-BOILER-ENERGY', 'condensing_economizer', 'Fired steam boiler', 'Condensing economizer or stack makeup water heater', 'A second stack heat exchanger heating cold water, with a condensate drain', 'No second exchanger and a cold water stream is drawn', 'No cold water stream is drawn', NULL, 4, '1'),
 ('CL-BOILER-ENERGY', 'condensate_return', 'Fired steam boiler', 'Condensate return to the deaerator', 'Return lines from the plant to the deaerator or a condensate receiver', 'The deaerator is fed only by makeup', 'The deaerator inlets are not drawn', 'Lost condensate return', 5, '1'),
 ('CL-BOILER-ENERGY', 'blowdown_heat_recovery', 'Fired steam boiler', 'Blowdown heat recovery', 'A flash tank on the continuous blowdown with flash steam to the deaerator, and a blowdown heat exchanger', 'Blowdown piped to a drain or blowdown separator', 'The blowdown line is not drawn', 'Excess blowdown', 6, '1'),
 ('CL-BOILER-ENERGY', 'auto_blowdown', 'Fired steam boiler', 'Automatic blowdown control', 'A conductivity element and controller positioning the continuous blowdown valve', 'A manual valve only', 'Blowdown controls are not drawn', 'Excess blowdown', 7, '1'),
 ('CL-BOILER-ENERGY', 'deaerator_vent_condenser', 'Fired steam boiler', 'Deaerator vent condenser', 'A small exchanger on the deaerator vent, cooled by makeup water', 'The vent goes to atmosphere with no exchanger', 'The vent is not drawn', NULL, 8, '1'),
 ('CL-BOILER-ENERGY', 'fan_vfd', 'Fired steam boiler', 'Variable-speed drive on the combustion air fan', 'A VFD or speed controller on the forced draft fan motor', 'A constant-speed motor with an inlet damper is marked', 'The motor is drawn without drive details', NULL, 9, '1'),
 ('CL-BOILER-ENERGY', 'feedwater_pump_vfd', 'Fired steam boiler', 'Variable-speed drive on the feedwater pump', 'A VFD or speed controller on the feed pump motor', 'A control valve or recirculation throttling a constant-speed pump', 'The motor is drawn without drive details', NULL, 10, '1');
INSERT INTO dbo.IndDrawingElement (element_id, document_id, sheet, element_type, tag, description, connects_from, connects_to, confidence, model_id, extracted_at) VALUES
 ('DE-01', 'PID-BLR1-001', '1', 'Instrument', 'AT-211', 'Flue gas O2 analyzer', NULL, NULL, 0.97, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-02', 'PID-BLR1-001', '1', 'Signal', 'AT-211/AI-211', 'Signal from AT-211 to indicator AI-211 only', 'AT-211', 'AI-211', 0.95, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-03', 'PID-BLR1-001', '1', 'Instrument', 'AI-211', 'O2 indicator in the control room, display only', NULL, NULL, 0.96, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-04', 'PID-BLR1-001', '1', 'Valve', 'FY-201', 'Fuel valve actuator with its own signal from the burner controller', NULL, NULL, 0.94, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-05', 'PID-BLR1-001', '1', 'Valve', 'ZY-202', 'Air damper actuator with its own signal from the burner controller', NULL, NULL, 0.94, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-06', 'PID-BLR1-001', '1', 'Equipment', 'E-211', 'Feedwater economizer in the flue gas between the boiler outlet and the stack', NULL, NULL, 0.98, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-07', 'PID-BLR1-001', '1', 'Equipment', 'E-213', 'Stack makeup water heater after E-211, with condensate drain', NULL, NULL, 0.93, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-08', 'PID-BLR1-001', '2', 'Line', 'CR-HDR', 'Condensate return header from the plant to deaerator DA-210', 'CR-HDR', 'DA-210', 0.96, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-09', 'PID-BLR1-001', '2', 'Line', 'BD-210', 'Continuous blowdown from BLR-1 to blowdown separator BS-210 and drain', 'BLR-1', 'BS-210', 0.95, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-10', 'PID-BLR1-001', '2', 'Instrument', 'AIC-216', 'Conductivity controller positioning continuous blowdown valve HV-215', 'AIC-216', 'HV-215', 0.92, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-11', 'PID-BLR1-001', '2', 'Equipment', 'E-212', 'Deaerator vent condenser cooled by makeup water', NULL, NULL, 0.93, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-12', 'PID-BLR1-001', '1', 'Motor', 'M-210', 'Forced draft fan F-210 motor; drive type not marked', NULL, NULL, 0.91, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-13', 'PID-BLR1-001', '1', 'Note', 'NOTE-3', 'Motor drives are shown on the electrical drawings (E series)', NULL, NULL, 0.99, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME())),
 ('DE-14', 'PID-BLR1-001', '2', 'Instrument', 'SC-220', 'Variable speed controller on feed pump P-220 motor', 'SC-220', 'P-220', 0.94, 'pid-extract-v3', DATEADD(HOUR, -2, SYSUTCDATETIME()));
INSERT INTO dbo.IndEvent (event_id, event_timestamp, event_type, asset_id, subject_id, severity, detail, source) VALUES
 ('DN-PID-BLR1-C', DATEADD(HOUR, -2, SYSUTCDATETIME()), 'DOCUMENT_NEW', 'BLR-1', 'PID-BLR1-001', 'Low', 'P&ID PID-BLR1-001 revision C added and extracted for BLR-1', 'document extraction service');

GO
PRINT 'Synthetic data loaded';
GO
-- fix_sql L05: audit rows for seeded decided requests
INSERT INTO dbo.IndAuditLog (audit_timestamp, entry_id, revision, team_id, agent_id, action_name, from_status,
                             to_status, result, actor, parameters_json)
SELECT COALESCE(r.decided_at, r.updated_at, r.received_at), r.entry_id, r.revision, r.team_id, r.agent_id, r.action_name,
       'PENDING_APPROVAL', r.status, r.result, COALESCE(r.approver_role, 'pipeline'), r.parameters_json
  FROM dbo.IndActionRequest r
 WHERE r.status <> 'RECEIVED' AND NOT EXISTS (SELECT 1 FROM dbo.IndAuditLog l WHERE l.entry_id = r.entry_id);
GO

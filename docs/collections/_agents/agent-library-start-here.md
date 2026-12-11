---
layout: project-top
date: 2026-11-10
title: "Agent Library - start here"
description: "<strong>Agent Library - start here</strong>"
extract: "The SI Agent Library: MAGS assistant agents and teams for industrial operations, supply chain and IT support, each importable into AI Designer with its data streams."
weight: 1
thumbnail: "/assets/images/agents/ai-designer-team.png"
image: "/assets/images/agents/ai-designer-team.png"
categories: ["Overview", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password:
toc: true
toc_label: "Table of Contents"
---

## What the library is

The SI Agent Library holds 147 MAGS offerings (135 agents and 12 teams) for industrial operations, supply chain and IT support, plus verification and validation agents. Each one is a package you can import into AI Designer (Teams, Import) together with the Data Streams it reads from and the SQL scripts behind them.

Every offering is a Starter package: template files and a synthetic worked example are included, and customer configuration and validation are required. Nothing has been imported into a customer environment or run against live systems. An XMPro environment (Data Streams, MAGS and the library foundation) is required.

## What is in each package

Each package has its team file for the AI Designer import (`team.json`), its Data Streams as `.xuc` files and its SQL. The shared foundation (tables, tool streams, action pipeline) sits next to the packages in each domain. The [import guide]({{ '/agents/import-guide/' | relative_url }}) takes a package from an empty database to an agent answering in chat.

## Roles and authority

Every agent is classed as a creator (produces something a person reviews before use) or an operator (takes part in a running decision within its authority), and states its highest authority stage.

| Highest authority | Offerings |
|---|---|
| Advisory | 64 |
| Approval | 45 |
| Bounded | 36 |
| Read only | 2 |

## Browse by domain

### Industrial (131)

- [Plant Operations Assistant]({{ '/agents/a1-plant-operations-assistant/' | relative_url }})
- [Shift Handover and Operations Reporting Agent]({{ '/agents/a2-shift-handover-and-operations-reporting-agent/' | relative_url }})
- [OEE Loss Agent]({{ '/agents/b7-oee-loss-agent/' | relative_url }})
- [Downtime Classification Agent]({{ '/agents/b8-downtime-classification-agent/' | relative_url }})
- [SPC Monitoring Agent]({{ '/agents/f40-spc-monitoring-agent/' | relative_url }})
- [Energy Performance Agent]({{ '/agents/i62-energy-performance-agent/' | relative_url }})
- [Condition Monitoring Agent]({{ '/agents/d19-condition-monitoring-agent/' | relative_url }})
- [Alert Triage Agent]({{ '/agents/d20-alert-triage-agent/' | relative_url }})
- [Predictive Maintenance Agent]({{ '/agents/d21-predictive-maintenance-agent/' | relative_url }})
- [Fault Diagnosis Agent]({{ '/agents/d22-fault-diagnosis-agent/' | relative_url }})
- [Maintenance Request Screening Agent]({{ '/agents/e32-maintenance-request-screening-agent/' | relative_url }})
- [Work Package Agent]({{ '/agents/e33-work-package-agent/' | relative_url }})
- [Maintenance Scheduler Agent]({{ '/agents/e34-maintenance-scheduler-agent/' | relative_url }})
- [Spare Parts Agent]({{ '/agents/e35-spare-parts-agent/' | relative_url }})
- [Maintenance Workflow Team]({{ '/agents/t1-maintenance-workflow-team/' | relative_url }})
- [Production Order Progress Agent]({{ '/agents/b14-production-order-progress-agent/' | relative_url }})
- [Production Performance Agent]({{ '/agents/b9-production-performance-agent/' | relative_url }})
- [Production Dispatcher Agent]({{ '/agents/c15-production-dispatcher-agent/' | relative_url }})
- [Schedule Feasibility Agent]({{ '/agents/c16-schedule-feasibility-agent/' | relative_url }})
- [Shift and Crew Planning Agent]({{ '/agents/c17-shift-and-crew-planning-agent/' | relative_url }})
- [Maintenance Window Negotiation Agent]({{ '/agents/c18-maintenance-window-negotiation-agent/' | relative_url }})
- [Alarm and Root Cause Analyst]({{ '/agents/r2-alarm-and-root-cause-analyst/' | relative_url }})
- [Production Control Tower]({{ '/agents/t2-production-control-tower/' | relative_url }})
- [Causal Failure Agent]({{ '/agents/d25-causal-failure-agent/' | relative_url }})
- [Process Optimization Advisor]({{ '/agents/g51-process-optimization-advisor/' | relative_url }})
- [Overwatch Agent]({{ '/agents/s1-overwatch-agent/' | relative_url }})
- [What-if Scenario Agent]({{ '/agents/s2-what-if-scenario-agent/' | relative_url }})
- [Contingency Agent]({{ '/agents/s4-contingency-agent/' | relative_url }})
- [Reconciliation Agent]({{ '/agents/s5-reconciliation-agent/' | relative_url }})
- [Operator Rounds Agent]({{ '/agents/a3-operator-rounds-agent/' | relative_url }})
- [SOP Guidance Agent]({{ '/agents/a4-sop-guidance-agent/' | relative_url }})
- [Knowledge Capture Agent]({{ '/agents/a5-knowledge-capture-agent/' | relative_url }})
- [Document Extraction Agent]({{ '/agents/a6-document-extraction-agent/' | relative_url }})
- [Vibration Analysis Agent]({{ '/agents/d23-vibration-analysis-agent/' | relative_url }})
- [Root Cause Analysis Agent]({{ '/agents/d24-root-cause-analysis-agent/' | relative_url }})
- [Asset Risk and Criticality Agent]({{ '/agents/d26-asset-risk-and-criticality-agent/' | relative_url }})
- [Failure Mode (FMEA) Agent]({{ '/agents/d27-failure-mode-fmea-agent/' | relative_url }})
- [Bad Actor Agent]({{ '/agents/d28-bad-actor-agent/' | relative_url }})
- [Fleet Health Agent]({{ '/agents/d29-fleet-health-agent/' | relative_url }})
- [Sensor Health Agent]({{ '/agents/d30-sensor-health-agent/' | relative_url }})
- [Inspection Image Agent]({{ '/agents/d31-inspection-image-agent/' | relative_url }})
- [Work Order Close-out Agent]({{ '/agents/e36-work-order-close-out-agent/' | relative_url }})
- [Maintenance Strategy Agent]({{ '/agents/e37-maintenance-strategy-agent/' | relative_url }})
- [Turnaround Agent]({{ '/agents/e39-turnaround-agent/' | relative_url }})
- [Asset Context Agent]({{ '/agents/k71-asset-context-agent/' | relative_url }})
- [Data Quality Agent]({{ '/agents/k72-data-quality-agent/' | relative_url }})
- [Data Stream Builder Agent]({{ '/agents/k73-data-stream-builder-agent/' | relative_url }})
- [Production Master Data Agent]({{ '/agents/k74-production-master-data-agent/' | relative_url }})
- [Operator Action Mining Agent]({{ '/agents/r12-operator-action-mining-agent/' | relative_url }})
- [Field Coordination Agent]({{ '/agents/r9-field-coordination-agent/' | relative_url }})
- [Micro-stop and Speed Loss Agent]({{ '/agents/b10-micro-stop-and-speed-loss-agent/' | relative_url }})
- [Bottleneck Agent]({{ '/agents/b11-bottleneck-agent/' | relative_url }})
- [Changeover Agent]({{ '/agents/b12-changeover-agent/' | relative_url }})
- [Yield and Scrap Agent]({{ '/agents/b13-yield-and-scrap-agent/' | relative_url }})
- [Nonconformance and CAPA Agent]({{ '/agents/f42-nonconformance-and-capa-agent/' | relative_url }})
- [Inspection Readiness Agent]({{ '/agents/f43-inspection-readiness-agent/' | relative_url }})
- [Visual Inspection Agent]({{ '/agents/f44-visual-inspection-agent/' | relative_url }})
- [Quality Report Agent]({{ '/agents/f45-quality-report-agent/' | relative_url }})
- [Golden Batch Agent]({{ '/agents/f46-golden-batch-agent/' | relative_url }})
- [Batch Record Review Agent]({{ '/agents/f47-batch-record-review-agent/' | relative_url }})
- [Deviation Investigation Agent]({{ '/agents/f48-deviation-investigation-agent/' | relative_url }})
- [Traceability Agent]({{ '/agents/f49-traceability-agent/' | relative_url }})
- [Warranty and Field Failure Agent]({{ '/agents/f50-warranty-and-field-failure-agent/' | relative_url }})
- [Quality Team]({{ '/agents/t4-quality-team/' | relative_url }})
- [Peak Demand Agent]({{ '/agents/i63-peak-demand-agent/' | relative_url }})
- [Utilities Agent]({{ '/agents/i64-utilities-agent/' | relative_url }})
- [Emissions and Flaring Agent]({{ '/agents/i65-emissions-and-flaring-agent/' | relative_url }})
- [Boiler Efficiency Audit Advisor]({{ '/agents/i75-boiler-efficiency-audit-advisor/' | relative_url }})
- [Energy Drawing Review Agent]({{ '/agents/i76-energy-drawing-review-agent/' | relative_url }})
- [Permit to Work Agent]({{ '/agents/j66-permit-to-work-agent/' | relative_url }})
- [Management of Change Agent]({{ '/agents/j67-management-of-change-agent/' | relative_url }})
- [Workplace Safety Agent]({{ '/agents/j68-workplace-safety-agent/' | relative_url }})
- [HAZOP Assistant]({{ '/agents/j69-hazop-assistant/' | relative_url }})
- [Compliance Agent]({{ '/agents/j70-compliance-agent/' | relative_url }})
- [Energy Team]({{ '/agents/t5-energy-team/' | relative_url }})
- [Process Anomaly Agent]({{ '/agents/g52-process-anomaly-agent/' | relative_url }})
- [Operating Window Agent]({{ '/agents/g53-operating-window-agent/' | relative_url }})
- [Setpoint Trim Agent]({{ '/agents/g54-setpoint-trim-agent/' | relative_url }})
- [Control Loop Performance Agent]({{ '/agents/g55-control-loop-performance-agent/' | relative_url }})
- [Advanced Control Health Agent]({{ '/agents/g56-advanced-control-health-agent/' | relative_url }})
- [Soft Sensor and Lab Agent]({{ '/agents/g57-soft-sensor-and-lab-agent/' | relative_url }})
- [Early Warning Agent]({{ '/agents/h59-early-warning-agent/' | relative_url }})
- [Alarm Rationalization Agent]({{ '/agents/h60-alarm-rationalization-agent/' | relative_url }})
- [Operator Log Agent]({{ '/agents/h61-operator-log-agent/' | relative_url }})
- [Real-Time Safety Monitor]({{ '/agents/r1-real-time-safety-monitor/' | relative_url }})
- [Procedure Executor]({{ '/agents/r3-procedure-executor/' | relative_url }})
- [Safety Authority and Compliance Supervisor]({{ '/agents/r4-safety-authority-and-compliance-supervisor/' | relative_url }})
- [Control Room Coordinator (tactical tier)]({{ '/agents/r5-control-room-coordinator-tactical-tier/' | relative_url }})
- [Limit Management Agent]({{ '/agents/r7-limit-management-agent/' | relative_url }})
- [Transient Operations Agent]({{ '/agents/r8-transient-operations-agent/' | relative_url }})
- [Guardian Agent]({{ '/agents/s3-guardian-agent/' | relative_url }})
- [Autonomous Control Room Team]({{ '/agents/t3-autonomous-control-room-team/' | relative_url }})
- [Plant Control Tower]({{ '/agents/t6-plant-control-tower/' | relative_url }})
- [Fired Heater Agent]({{ '/agents/v01-fired-heater-agent/' | relative_url }})
- [Well Production Agent]({{ '/agents/v02-well-production-agent/' | relative_url }})
- [Pipeline Integrity Agent]({{ '/agents/v03-pipeline-integrity-agent/' | relative_url }})
- [Turbine Performance Agent]({{ '/agents/v05-turbine-performance-agent/' | relative_url }})
- [Renewable Forecast Agent]({{ '/agents/v06-renewable-forecast-agent/' | relative_url }})
- [Outage Preparation Agent]({{ '/agents/v07-outage-preparation-agent/' | relative_url }})
- [Feeder Load Agent]({{ '/agents/v08-feeder-load-agent/' | relative_url }})
- [Treatment Quality Agent]({{ '/agents/v10-treatment-quality-agent/' | relative_url }})
- [Leak and Non-revenue Water Agent]({{ '/agents/v11-leak-and-non-revenue-water-agent/' | relative_url }})
- [Mill Throughput Agent]({{ '/agents/v12-mill-throughput-agent/' | relative_url }})
- [Haul Fleet Agent]({{ '/agents/v13-haul-fleet-agent/' | relative_url }})
- [Job Completion Report Agent]({{ '/agents/w01-job-completion-report-agent/' | relative_url }})
- [Evidence Package Agent]({{ '/agents/w02-evidence-package-agent/' | relative_url }})
- [Gauge and Label Reading Agent]({{ '/agents/w03-gauge-and-label-reading-agent/' | relative_url }})
- [Digital Twin Validity Agent]({{ '/agents/vv01-digital-twin-validity-agent/' | relative_url }})
- [Agent Change Re-test Agent]({{ '/agents/vv02-agent-change-re-test-agent/' | relative_url }})
- [Test Scenario Selection Agent]({{ '/agents/vv03-test-scenario-selection-agent/' | relative_url }})
- [Test Plan Agent]({{ '/agents/vv04-test-plan-agent/' | relative_url }})
- [Agent Performance Monitor]({{ '/agents/vv05-agent-performance-monitor/' | relative_url }})
- [Repair Outcome Learning Agent]({{ '/agents/e40-repair-outcome-learning-agent/' | relative_url }})
- [Options Trade Study Advisor]({{ '/agents/q01-options-trade-study-advisor/' | relative_url }})
- [Cross-System Record Reconciliation Agent]({{ '/agents/q02-cross-system-record-reconciliation-agent/' | relative_url }})
- [Alternate Source Request Agent]({{ '/agents/q03-alternate-source-request-agent/' | relative_url }})
- [Customer Escape Notification Agent]({{ '/agents/q04-customer-escape-notification-agent/' | relative_url }})
- [Continuous Planning Team]({{ '/agents/sc16-continuous-planning-team/' | relative_url }})
- [Supplier Capacity Collaboration Agent]({{ '/agents/sc17-supplier-capacity-collaboration-agent/' | relative_url }})
- [Inbound Receiving Agent]({{ '/agents/sc18-inbound-receiving-agent/' | relative_url }})
- [Invoice and Order Discrepancy Agent]({{ '/agents/sc19-invoice-and-order-discrepancy-agent/' | relative_url }})
- [Order and Request Intake Agent]({{ '/agents/sc20-order-and-request-intake-agent/' | relative_url }})
- [Network Design Advisor]({{ '/agents/sc21-network-design-advisor/' | relative_url }})
- [Contract Obligation Agent]({{ '/agents/sc22-contract-obligation-agent/' | relative_url }})
- [Supplier Onboarding Agent]({{ '/agents/sc23-supplier-onboarding-agent/' | relative_url }})
- [Transport Planning Advisor]({{ '/agents/sc24-transport-planning-advisor/' | relative_url }})
- [Freight Audit Agent]({{ '/agents/sc25-freight-audit-agent/' | relative_url }})
- [Supplier Sustainability Advisor]({{ '/agents/sc26-supplier-sustainability-advisor/' | relative_url }})
- [Closed-Loop Maintenance Team]({{ '/agents/t10-closed-loop-maintenance-team/' | relative_url }})
- [Parallel Asset Maintenance Coordination Team]({{ '/agents/t7-parallel-asset-maintenance-coordination-team/' | relative_url }})
- [Supplier Quality Escape Team]({{ '/agents/t8-supplier-quality-escape-team/' | relative_url }})

### Supply Chain (15)

- [Supply Chain Assistant]({{ '/agents/01-supply-chain-assistant/' | relative_url }})
- [Supplier Follow-up Agent]({{ '/agents/02-supplier-follow-up-agent/' | relative_url }})
- [Replenishment Agent]({{ '/agents/03-replenishment-agent/' | relative_url }})
- [Order Status and Returns Agent]({{ '/agents/04-order-status-and-returns-agent/' | relative_url }})
- [Quality Hold Agent]({{ '/agents/05-quality-hold-agent/' | relative_url }})
- [Master Data Check Agent]({{ '/agents/06-master-data-check-agent/' | relative_url }})
- [Procurement Agent]({{ '/agents/07-procurement-agent/' | relative_url }})
- [Order Fulfillment Coordinator]({{ '/agents/08-order-fulfillment-coordinator/' | relative_url }})
- [Supplier Risk Monitor]({{ '/agents/09-supplier-risk-monitor/' | relative_url }})
- [Demand and Planning Agent]({{ '/agents/10-demand-and-planning-agent/' | relative_url }})
- [Supply Disruption Causal Agent]({{ '/agents/11-supply-disruption-causal-agent/' | relative_url }})
- [Causal Inventory Agent]({{ '/agents/12-causal-inventory-agent/' | relative_url }})
- [Procurement Negotiation Team]({{ '/agents/13-procurement-negotiation-team/' | relative_url }})
- [Supply Chain Control Tower]({{ '/agents/14-supply-chain-control-tower-team/' | relative_url }})
- [Distribution Inventory Planning Agent]({{ '/agents/15-distribution-inventory-planning-agent/' | relative_url }})

### IT Support (1)

- [IT Support Agent]({{ '/agents/it-support-agent/' | relative_url }})

## Next

Start with the [import guide]({{ '/agents/import-guide/' | relative_url }}). The [Simulator]({{ '/agents/simulator/' | relative_url }}) page shows how to play a scenario against an agent.

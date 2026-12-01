---
layout: project-top
date: 2026-11-10
title: "Closed-Loop Maintenance Team"
description: "<strong>Closed-Loop Maintenance Team</strong>"
extract: "Takes a condition alert through to a verified repair: planned, scheduled and resourced work, a complete close-out, and the outcome recorded against the alert and returned to its source."
weight: 1210
thumbnail: "/assets/images/agents/cards/t10-closed-loop-maintenance-team.png"
image: "/assets/images/agents/cards/t10-closed-loop-maintenance-team.png"
categories: ["Industrial", "Teams", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/T10_Closed_Loop_Maintenance_Team/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/T10_Closed_Loop_Maintenance_Team/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/T10_Closed_Loop_Maintenance_Team/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/T10_Closed_Loop_Maintenance_Team/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Takes a condition alert through to a verified repair: planned, scheduled and resourced work, a complete close-out, and the outcome recorded against the alert and returned to its source.

| Item | Value |
|---|---|
| Catalog ID | T10 |
| Domain | Industrial |
| Area | Teams |
| Kind | team |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Condition Data Lookup
- Tag Trend Summary
- Prediction Lookup
- Asset Lookup
- Failure Mode Lookup
- Work Order Lookup
- Data Quality Lookup
- Alert Outcome Lookup
- Event Lookup
- Failure History Lookup
- Notification Lookup
- Lesson Lookup
- SOP Lookup
- Safety State Lookup
- Sibling Repair Notes Lookup
- Pattern Check Lookup
- Downtime Lookup
- Spare Part Lookup
- Document Lookup
- Permit Lookup
- Schedule Lookup
- Crew Lookup
- Production Order Lookup
- Procedure Run Lookup
- Field Task Lookup
- Rounds Lookup
- Image Reading Lookup
- Model Validity Lookup
- Action Status Lookup
- Raise Alert
- Raise Notification
- Escalate To Person
- Record Recommendation
- Propose Work Package
- Propose Schedule
- Propose Maintenance Window
- Reserve Part
- Request Part Reorder
- Return Work Order
- Publish Report
- Record Alert Outcome
- Propose Alert Rule Change
- Request Model Retraining
- Record Team Response

## How to import

The [import guide]({{ '/agents/import-guide/' | relative_url }}) has every step in full, tested on XMPro 5.1 with MAGS Agent 2.5. In short:

1. In Data Stream Designer, create the SQL and MQTT variables the streams use (the guide lists them).
2. Run the scripts in `00_Industrial_Foundation/sql` in a database named `Masterdata`, in file order (tables, demo data, SOPs, Submit Action).
3. Import the shared Data Streams and then this package's (the `.xuc` files, using the import password on this page) and publish them.
4. In AI Designer, Teams, Import, choose `team.json`, then Overwrite All, Import and Save.
5. Add a MAGS agent stream for each agent: the MAGS Agent block with the team ID, agent ID, client ID and name set to this team's agent.
6. Ask the agent a question in chat. The agents ship on OpenAI gpt-5.4; [changing the model]({{ '/agents/changing-the-model/' | relative_url }}) is a per-agent setting.

Status: Starter package. Template files and a synthetic worked example are supplied. Customer configuration and validation are required.

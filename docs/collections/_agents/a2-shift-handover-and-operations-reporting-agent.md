---
layout: project-top
date: 2026-11-10
title: "Shift Handover and Operations Reporting Agent"
description: "<strong>Shift Handover and Operations Reporting Agent</strong>"
extract: "Drafts the shift handover and the daily operations report from logs, alarms, open work, production and deviations."
weight: 110
thumbnail: "/assets/images/agents/cards/a2-shift-handover-and-operations-reporting-agent.png"
image: "/assets/images/agents/cards/a2-shift-handover-and-operations-reporting-agent.png"
categories: ["Industrial", "Production", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/A2_Shift_Handover_and_Operations_Reporting_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/A2_Shift_Handover_and_Operations_Reporting_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/A2_Shift_Handover_and_Operations_Reporting_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/A2_Shift_Handover_and_Operations_Reporting_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Drafts the shift handover and the daily operations report from logs, alarms, open work, production and deviations.

Used by: Shift supervisors and the incoming shift; operations managers for the daily report.

Trigger: Thirty minutes before the end of each shift (SHIFT_END), and at the end of the production day (DAY_END); a downtime handoff from Fault Diagnosis (DIAGNOSIS_HANDOFF) is carried into the next report.

Output: A handover with what changed, what is open, what to watch and who decided what, published to the shift log: the provisional label in an unattended run, then safety, then data age and gaps, then figures, then actions.

| Item | Value |
|---|---|
| Catalog ID | A2 |
| Domain | Industrial |
| Area | Production |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |
| Included variants | Operations Reporting Agent |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Production Lookup
- Downtime Lookup
- Alarm Lookup
- Operator Log Lookup
- Work Order Lookup
- Event Lookup
- Action Status Lookup
- Tag Value Lookup
- Safety State Lookup
- Source Freshness Lookup
- Downtime Ranking Lookup
- Publish Report
- Escalate To Person

## How to import

The [import guide]({{ '/agents/import-guide/' | relative_url }}) has every step in full, tested on XMPro 5.1 with MAGS Agent 2.5. In short:

1. In Data Stream Designer, create the SQL and MQTT variables the streams use (the guide lists them).
2. Run the scripts in `00_Industrial_Foundation/sql` in a database named `Masterdata`, in file order (tables, demo data, SOPs, Submit Action).
3. Import the shared Data Streams and then this package's (the `.xuc` files, using the import password on this page) and publish them.
4. In AI Designer, Teams, Import, choose `team.json`, then Overwrite All, Import and Save.
5. Add a MAGS agent stream for each agent: the MAGS Agent block with the team ID, agent ID, client ID and name set to this team's agent.
6. Ask the agent a question in chat. The agents ship on OpenAI gpt-5.4; [changing the model]({{ '/agents/changing-the-model/' | relative_url }}) is a per-agent setting.

Status: Starter package. Template files and a synthetic worked example are supplied. Customer configuration and validation are required.

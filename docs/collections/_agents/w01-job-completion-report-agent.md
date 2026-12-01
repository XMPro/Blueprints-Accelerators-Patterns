---
layout: project-top
date: 2026-11-10
title: "Job Completion Report Agent"
description: "<strong>Job Completion Report Agent</strong>"
extract: "Writes a completion report for each finished job: work done, readings taken, findings, parts used and next steps, from the work order, procedure run and field tasks."
weight: 1010
thumbnail: "/assets/images/agents/cards/w01-job-completion-report-agent.png"
image: "/assets/images/agents/cards/w01-job-completion-report-agent.png"
categories: ["Industrial", "Maintenance", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W01_Job_Completion_Report_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W01_Job_Completion_Report_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W01_Job_Completion_Report_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/W01_Job_Completion_Report_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Writes a completion report for each finished job: work done, readings taken, findings, parts used and next steps, from the work order, procedure run and field tasks.

Used by: Maintenance supervisors, planners and the asset owner.

Trigger: A work order is completed (WO_COMPLETED) or a procedure run finishes (PROCEDURE_STEP).

Output: A job completion report published to the maintenance record, with every reading and finding traced to its source; gaps sent back to the technician.

| Item | Value |
|---|---|
| Catalog ID | W01 |
| Domain | Industrial |
| Area | Maintenance |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Work Order Lookup
- Procedure Run Lookup
- Field Task Lookup
- Rounds Lookup
- Spare Part Lookup
- Image Reading Lookup
- Asset Lookup
- Publish Report
- Return Work Order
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

---
layout: project-top
date: 2026-11-10
title: "Cross-System Record Reconciliation Agent"
description: "<strong>Cross-System Record Reconciliation Agent</strong>"
extract: "Reviews records that do not match between two systems (ERP, MES, CMMS, warehouse), sorts each mismatch into its class, proposes a correction rule where one is safe, and sends the rest to the data owner as questions."
weight: 1210
thumbnail: "/assets/images/agents/cards/q02-cross-system-record-reconciliation-agent.png"
image: "/assets/images/agents/cards/q02-cross-system-record-reconciliation-agent.png"
categories: ["Industrial", "Knowledge and data", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q02_Cross_System_Record_Reconciliation_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q02_Cross_System_Record_Reconciliation_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q02_Cross_System_Record_Reconciliation_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/Q02_Cross_System_Record_Reconciliation_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Reviews records that do not match between two systems (ERP, MES, CMMS, warehouse), sorts each mismatch into its class, proposes a correction rule where one is safe, and sends the rest to the data owner as questions.

Used by: Data owners, planners and reporting analysts.

Trigger: A reconciliation run finds records that do not match (RECORD_MISMATCH).

Output: A correction rule for the data owner to approve, with the rows it changes, and the mismatches with no automatic fix escalated with their evidence.

| Item | Value |
|---|---|
| Catalog ID | Q02 |
| Domain | Industrial |
| Area | Knowledge and data |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Record Match Lookup
- Production Order Lookup
- Purchase Order Lookup
- Production Master Data Lookup
- Approved Normalization Lookup
- Propose Record Correction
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

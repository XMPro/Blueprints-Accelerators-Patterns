---
layout: project-top
date: 2026-11-10
title: "Evidence Package Agent"
description: "<strong>Evidence Package Agent</strong>"
extract: "Assembles the evidence package for regulated work (procedure steps, readings, inspections, approvals, deviations and records) and submits it for sign-off."
weight: 1010
thumbnail: "/assets/images/agents/cards/w02-evidence-package-agent.png"
image: "/assets/images/agents/cards/w02-evidence-package-agent.png"
categories: ["Industrial", "Quality and batch", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W02_Evidence_Package_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W02_Evidence_Package_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W02_Evidence_Package_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/W02_Evidence_Package_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Assembles the evidence package for regulated work (procedure steps, readings, inspections, approvals, deviations and records) and submits it for sign-off.

Used by: Quality assurance, area authorities and auditors.

Trigger: Regulated work completes (WO_COMPLETED, BATCH_COMPLETE) or an evidence request arrives (EVIDENCE_REQUEST).

Output: An evidence package with every required item present or listed as missing, submitted to the named approver.

| Item | Value |
|---|---|
| Catalog ID | W02 |
| Domain | Industrial |
| Area | Quality and batch |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |
| Included variants | V&V Evidence Agent |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Evidence Package Lookup
- Procedure Run Lookup
- Quality Lookup
- Batch Lookup
- Work Order Lookup
- Action Status Lookup
- Requirement Lookup
- Genealogy Lookup
- Submit Evidence Package
- Record Compliance Gap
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

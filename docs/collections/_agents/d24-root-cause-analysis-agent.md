---
layout: project-top
date: 2026-11-10
title: "Root Cause Analysis Agent"
description: "<strong>Root Cause Analysis Agent</strong>"
extract: "Runs a guided root cause analysis with ranked causal chains and the supporting and contrary evidence for each link."
weight: 510
thumbnail: "/assets/images/agents/cards/d24-root-cause-analysis-agent.png"
image: "/assets/images/agents/cards/d24-root-cause-analysis-agent.png"
categories: ["Industrial", "Reliability", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/D24_Root_Cause_Analysis_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/D24_Root_Cause_Analysis_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/D24_Root_Cause_Analysis_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/D24_Root_Cause_Analysis_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Runs a guided root cause analysis with ranked causal chains and the supporting and contrary evidence for each link.

Used by: Reliability engineers and investigation teams.

Trigger: A failure meets the RCA trigger (FAILURE) or a person asks.

Output: Ranked candidate causal chains, each link with its supporting and contrary evidence, a check to confirm and a check to rule out each chain, the computed pattern checks, whether earlier fixes held, and corrective actions that each name the link they break, published as an investigation report.

| Item | Value |
|---|---|
| Catalog ID | D24 |
| Domain | Industrial |
| Area | Reliability |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Failure History Lookup
- Event Lookup
- Tag Trend Summary
- Work Order Lookup
- Operator Log Lookup
- Lesson Lookup
- Document Lookup
- Pattern Check Lookup
- Source Freshness Lookup
- Publish Report
- Record Lesson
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

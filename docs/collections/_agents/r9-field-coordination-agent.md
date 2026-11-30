---
layout: project-top
date: 2026-11-10
title: "Field Coordination Agent"
description: "<strong>Field Coordination Agent</strong>"
extract: "Turns control room needs into field operator tasks, tracks completion and records findings."
weight: 510
thumbnail: "/assets/images/agents/cards/r9-field-coordination-agent.png"
image: "/assets/images/agents/cards/r9-field-coordination-agent.png"
categories: ["Industrial", "Control room", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/R9_Field_Coordination_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/R9_Field_Coordination_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/R9_Field_Coordination_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/R9_Field_Coordination_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Turns control room needs into field operator tasks, tracks completion and records findings.

Used by: Control room operators and field operators.

Trigger: The control room needs a field check (ALERT_RAISED) or a task finding arrives.

Output: Field tasks with due times; findings passed back to the control room.

| Item | Value |
|---|---|
| Catalog ID | R9 |
| Domain | Industrial |
| Area | Control room |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Field Task Lookup
- Asset Lookup
- Alarm Lookup
- Permit Lookup
- Create Field Task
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

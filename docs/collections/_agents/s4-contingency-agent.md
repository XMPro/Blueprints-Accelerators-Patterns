---
layout: project-top
date: 2026-11-10
title: "Contingency Agent"
description: "<strong>Contingency Agent</strong>"
extract: "Runs the pack's contingency scenarios (pump trip, line trip, machine trip) in advance and keeps response plans current."
weight: 410
thumbnail: "/assets/images/agents/cards/s4-contingency-agent.png"
image: "/assets/images/agents/cards/s4-contingency-agent.png"
categories: ["Industrial", "Simulation (FRS)", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/S4_Contingency_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/S4_Contingency_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/S4_Contingency_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/S4_Contingency_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Runs the pack's contingency scenarios (pump trip, line trip, machine trip) in advance and keeps response plans current.

Used by: Control room and operations planning.

Trigger: A scheduled contingency run is due (FRS_DUE) or a mode change alters the plant (MODE_CHANGE).

Output: For each contingency: the simulated effect, the time available and the first response, published for the control room.

| Item | Value |
|---|---|
| Catalog ID | S4 |
| Domain | Industrial |
| Area | Simulation (FRS) |
| Kind | advisor |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- FRS Result Lookup
- Asset Lookup
- Procedure Lookup
- Safety State Lookup
- Tag Value Lookup
- Request Frs Run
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

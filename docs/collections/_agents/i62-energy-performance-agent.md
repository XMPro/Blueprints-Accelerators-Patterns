---
layout: project-top
date: 2026-11-10
title: "Energy Performance Agent"
description: "<strong>Energy Performance Agent</strong>"
extract: "Tracks energy per unit of product against baseline, finds deviations and waste, and explains them."
weight: 110
thumbnail: "/assets/images/agents/cards/i62-energy-performance-agent.png"
image: "/assets/images/agents/cards/i62-energy-performance-agent.png"
categories: ["Industrial", "Energy and utilities", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I62_Energy_Performance_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I62_Energy_Performance_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I62_Energy_Performance_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/I62_Energy_Performance_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Tracks energy per unit of product against baseline, finds deviations and waste, and explains them.

Used by: Energy managers and area engineers.

Trigger: Energy per unit deviates from baseline (ENERGY_DEVIATION).

Output: An energy alert with the deviation, its likely cause and the cost per day if it continues.

| Item | Value |
|---|---|
| Catalog ID | I62 |
| Domain | Industrial |
| Area | Energy and utilities |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Advisory |
| Included variants | Heat Rate Agent, Pump Energy Agent |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Energy Lookup
- Energy Meter Lookup
- Production Lookup
- Tag Value Lookup
- Asset Lookup
- Performance Calculation Lookup
- Raise Alert
- Record Recommendation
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

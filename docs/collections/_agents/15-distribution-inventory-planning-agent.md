---
layout: project-top
date: 2026-11-10
title: "Distribution Inventory Planning Agent"
description: "<strong>Distribution Inventory Planning Agent</strong>"
extract: "Works with the short-term inventory optimizer for a depot network (tanks and cylinders): explains each depot's plan to its manager, handles exceptions the plan does not cover, learns from manager overrides, and sends plan adjustments to SAP within tolerance."
weight: 1010
thumbnail: "/assets/images/agents/cards/15-distribution-inventory-planning-agent.png"
image: "/assets/images/agents/cards/15-distribution-inventory-planning-agent.png"
categories: ["Supply Chain", "Supply chain", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/15_Distribution_Inventory_Planning_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/15_Distribution_Inventory_Planning_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/00_Shared_Data_Streams/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/00_Shared_Data_Streams/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/supply-chain/15_Distribution_Inventory_Planning_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Works with the short-term inventory optimizer for a depot network (tanks and cylinders): explains each depot's plan to its manager, handles exceptions the plan does not cover, learns from manager overrides, and sends plan adjustments to SAP within tolerance.

| Item | Value |
|---|---|
| Catalog ID | SC15 |
| Domain | Supply Chain |
| Area | Supply chain |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Depot Plan Lookup
- Depot Status Lookup
- Plan Override History Lookup
- Sales Order Lookup
- Supply Chain SOP Lookup
- Send Depot Plan Briefing
- Propose Plan Adjustment
- Flag Override Pattern
- Supply Chain Escalate To Person

## How to import

The [import guide]({{ '/agents/import-guide/' | relative_url }}) has every step in full, tested on XMPro 5.1 with MAGS Agent 2.5. In short:

1. In Data Stream Designer, create the SQL and MQTT variables the streams use (the guide lists them).
2. Run the scripts in `00_Shared_Data_Streams/sql` in a database named `Masterdata`, in file order (tables, demo data, SOPs, Submit Action).
3. Import the shared Data Streams and then this package's (the `.xuc` files, using the import password on this page) and publish them.
4. In AI Designer, Teams, Import, choose `team.json`, then Overwrite All, Import and Save.
5. Add a MAGS agent stream for each agent: the MAGS Agent block with the team ID, agent ID, client ID and name set to this team's agent.
6. Ask the agent a question in chat. The agents ship on OpenAI gpt-5.4; [changing the model]({{ '/agents/changing-the-model/' | relative_url }}) is a per-agent setting.

Status: Starter package. Template files and a synthetic worked example are supplied. Customer configuration and validation are required.

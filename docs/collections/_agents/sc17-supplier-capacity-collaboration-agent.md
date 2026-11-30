---
layout: project-top
date: 2026-11-10
title: "Supplier Capacity Collaboration Agent"
description: "<strong>Supplier Capacity Collaboration Agent</strong>"
extract: "Shares updated forecasts with key suppliers and records their capacity confirmations, so supply gaps are known while there is still time to act."
weight: 1210
thumbnail: "/assets/images/agents/cards/sc17-supplier-capacity-collaboration-agent.png"
image: "/assets/images/agents/cards/sc17-supplier-capacity-collaboration-agent.png"
categories: ["Industrial", "Supply chain", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC17_Supplier_Capacity_Collaboration_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC17_Supplier_Capacity_Collaboration_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC17_Supplier_Capacity_Collaboration_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/SC17_Supplier_Capacity_Collaboration_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Shares updated forecasts with key suppliers and records their capacity confirmations, so supply gaps are known while there is still time to act.

Used by: Planners and buyers.

Trigger: A planning cycle changes the forecast (PLAN_CYCLE) or a supplier answers or misses a confirmation (SUPPLIER_CAPACITY).

Output: The forecast shared with the supplier when the change is inside the limit, otherwise sent to the planner; each supplier answer recorded against the period.

| Item | Value |
|---|---|
| Catalog ID | SC17 |
| Domain | Industrial |
| Area | Supply chain |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Supplier Capacity Lookup
- Supplier Lookup
- Demand and Supply Plan Lookup
- Purchase Order Lookup
- Share Forecast With Supplier
- Record Capacity Confirmation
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

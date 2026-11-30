---
layout: project-top
date: 2026-11-10
title: "OEE Loss Agent"
description: "<strong>OEE Loss Agent</strong>"
extract: "Calculates availability, performance and quality losses by line and shift, ranks the top losses and raises improvement actions."
weight: 110
thumbnail: "/assets/images/agents/cards/b7-oee-loss-agent.png"
image: "/assets/images/agents/cards/b7-oee-loss-agent.png"
categories: ["Industrial", "Production", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/B7_OEE_Loss_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/B7_OEE_Loss_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/B7_OEE_Loss_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/B7_OEE_Loss_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Calculates availability, performance and quality losses by line and shift, ranks the top losses and raises improvement actions.

Used by: Production managers and continuous improvement leads.

Trigger: Each shift's OEE figures (OEE_SHIFT), including the scheduled run after each shift.

Output: The largest losses for the shift ranked by minutes and by number of stops, each with its source, and a recommendation on the largest; in the scheduled run, one provisional OEE loss report per line and shift.

| Item | Value |
|---|---|
| Catalog ID | B7 |
| Domain | Industrial |
| Area | Production |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- OEE Lookup
- Downtime Lookup
- Production Lookup
- Quality Lookup
- Production Order Lookup
- Downtime Ranking Lookup
- Source Freshness Lookup
- Action Status Lookup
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

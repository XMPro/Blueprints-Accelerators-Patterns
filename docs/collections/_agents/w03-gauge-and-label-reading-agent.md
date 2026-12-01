---
layout: project-top
date: 2026-11-10
title: "Gauge and Label Reading Agent"
description: "<strong>Gauge and Label Reading Agent</strong>"
extract: "Reads gauge values, nameplates, labels, serial and part numbers from photos and records them against the right round, inspection or work order."
weight: 1010
thumbnail: "/assets/images/agents/cards/w03-gauge-and-label-reading-agent.png"
image: "/assets/images/agents/cards/w03-gauge-and-label-reading-agent.png"
categories: ["Industrial", "Knowledge and data", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W03_Gauge_and_Label_Reading_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W03_Gauge_and_Label_Reading_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/W03_Gauge_and_Label_Reading_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/W03_Gauge_and_Label_Reading_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Reads gauge values, nameplates, labels, serial and part numbers from photos and records them against the right round, inspection or work order.

Used by: Field operators, inspectors and technicians.

Trigger: A vision model reads a photo (IMAGE_READING).

Output: The reading recorded where it belongs when confidence is at or above the threshold; otherwise sent to the person who took the photo to confirm.

| Item | Value |
|---|---|
| Catalog ID | W03 |
| Domain | Industrial |
| Area | Knowledge and data |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Image Reading Lookup
- Rounds Lookup
- Asset Lookup
- Tag Value Lookup
- Operating Limit Lookup
- Record Reading
- Raise Alert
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

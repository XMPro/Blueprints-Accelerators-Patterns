---
layout: project-top
date: 2026-11-10
title: "IT Support Agent"
description: "<strong>IT Support Agent</strong>"
extract: "A single MAGS agent that works IT service desk tickets by following the SOP for each fault, read through an SOP MCP service that returns the correct steps in the order they must be done."
weight: 2010
thumbnail: "/assets/images/agents/cards/it-support-agent.png"
image: "/assets/images/agents/cards/it-support-agent.png"
categories: ["IT Support", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/it-support/IT_Support_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/it-support/IT_Support_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "SQL"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/it-support/IT_Support_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/it-support/IT_Support_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

A single MAGS agent that works IT service desk tickets by following the SOP for each fault, read through an SOP MCP service that returns the correct steps in the order they must be done.

| Item | Value |
|---|---|
| Catalog ID | IT01 |
| Domain | IT Support |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Ticket Lookup
- IT SOP Lookup
- Equipment Lookup
- Ticket History Lookup
- Send Reporter Message
- Create Work Order
- Update Ticket Status
- Close Ticket
- Escalate To Technician

## How to import

The [import guide]({{ '/agents/import-guide/' | relative_url }}) has every step in full, tested on XMPro 5.1 with MAGS Agent 2.5. In short:

1. In Data Stream Designer, create the SQL and MQTT variables the streams use (the guide lists them).
2. Run the scripts in this package's `sql` folder in a database named `Masterdata`, in file order.
3. Import the shared Data Streams and then this package's (the `.xuc` files, using the import password on this page) and publish them.
4. In AI Designer, Teams, Import, choose `team.json`, then Overwrite All, Import and Save.
5. Add a MAGS agent stream for each agent: the MAGS Agent block with the team ID, agent ID, client ID and name set to this team's agent.
6. Ask the agent a question in chat. The agents ship on OpenAI gpt-5.4; [changing the model]({{ '/agents/changing-the-model/' | relative_url }}) is a per-agent setting.

Status: Starter package. Template files and a synthetic worked example are supplied. Customer configuration and validation are required.

---
layout: project-top
date: 2026-11-10
title: "Procurement Negotiation Team"
description: "<strong>Procurement Negotiation Team</strong>"
extract: "Three agents that buy through negotiation: the Buyer Agent sets limits from quotes, contracts and budget, the Negotiator runs the negotiation algorithm inside those limits, and the Supplier Follow-up Agent confirms the resulting POs."
weight: 1010
thumbnail: "/assets/images/agents/cards/13-procurement-negotiation-team.png"
image: "/assets/images/agents/cards/13-procurement-negotiation-team.png"
categories: ["Supply Chain", "Supply chain", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/13_Procurement_Negotiation_Team/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/13_Procurement_Negotiation_Team/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/00_Shared_Data_Streams/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/supply-chain/00_Shared_Data_Streams/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/supply-chain/13_Procurement_Negotiation_Team/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Three agents that buy through negotiation: the Buyer Agent sets limits from quotes, contracts and budget, the Negotiator runs the negotiation algorithm inside those limits, and the Supplier Follow-up Agent confirms the resulting POs.

| Item | Value |
|---|---|
| Catalog ID | SC13 |
| Domain | Supply Chain |
| Area | Supply chain |
| Kind | team |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Bounded |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Quote and Contract Lookup
- Budget Lookup
- Supply Chain Supplier Lookup
- Supply Chain SOP Lookup
- Negotiation Engine
- Supply Chain Purchase Order Lookup
- Supplier Message Lookup
- Start Negotiation
- Create Purchase Order Draft
- Supply Chain Escalate To Person
- Send Counter Offer
- Accept Offer
- End Negotiation
- Send Supplier Message
- Record Supplier Response

## How to import

The [import guide]({{ '/agents/import-guide/' | relative_url }}) has every step in full, tested on XMPro 5.1 with MAGS Agent 2.5. In short:

1. In Data Stream Designer, create the SQL and MQTT variables the streams use (the guide lists them).
2. Run the scripts in `00_Shared_Data_Streams/sql` in a database named `Masterdata`, in file order (tables, demo data, SOPs, Submit Action).
3. Import the shared Data Streams and then this package's (the `.xuc` files, using the import password on this page) and publish them.
4. In AI Designer, Teams, Import, choose `team.json`, then Overwrite All, Import and Save.
5. Add a MAGS agent stream for each agent: the MAGS Agent block with the team ID, agent ID, client ID and name set to this team's agent.
6. Ask the agent a question in chat. The agents ship on OpenAI gpt-5.4; [changing the model]({{ '/agents/changing-the-model/' | relative_url }}) is a per-agent setting.

Status: Starter package. Template files and a synthetic worked example are supplied. Customer configuration and validation are required.

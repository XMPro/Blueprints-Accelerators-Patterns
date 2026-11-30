---
layout: project-top
date: 2026-11-10
title: "Supplier Sustainability Advisor"
description: "<strong>Supplier Sustainability Advisor</strong>"
extract: "Reviews supplier sustainability and compliance ratings for a category when they change and recommends what to ask or change before the next order."
weight: 1210
thumbnail: "/assets/images/agents/cards/sc26-supplier-sustainability-advisor.png"
image: "/assets/images/agents/cards/sc26-supplier-sustainability-advisor.png"
categories: ["Industrial", "Supply chain", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC26_Supplier_Sustainability_Advisor/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC26_Supplier_Sustainability_Advisor/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/SC26_Supplier_Sustainability_Advisor/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/SC26_Supplier_Sustainability_Advisor/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Reviews supplier sustainability and compliance ratings for a category when they change and recommends what to ask or change before the next order.

Used by: Category managers and sustainability leads.

Trigger: A supplier sustainability or compliance rating changes (SUPPLIER_RATING).

Output: A supplier sustainability analysis for the category and a recommendation.

| Item | Value |
|---|---|
| Catalog ID | SC26 |
| Domain | Industrial |
| Area | Supply chain |
| Kind | advisor |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Supplier Lookup
- Purchase Order Lookup
- Publish Analysis
- Record Recommendation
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

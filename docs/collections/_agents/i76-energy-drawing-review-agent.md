---
layout: project-top
date: 2026-11-10
title: "Energy Drawing Review Agent"
description: "<strong>Energy Drawing Review Agent</strong>"
extract: "Checks an asset's P&IDs against its energy equipment checklist and proposes, item by item, whether the drawings show each item, with the tags and sheet behind it, for an energy engineer to approve. The approved review is the basis of the boiler audit's capital options."
weight: 710
thumbnail: "/assets/images/agents/cards/i76-energy-drawing-review-agent.png"
image: "/assets/images/agents/cards/i76-energy-drawing-review-agent.png"
categories: ["Industrial", "Energy and utilities", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I76_Energy_Drawing_Review_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I76_Energy_Drawing_Review_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/I76_Energy_Drawing_Review_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Checks an asset's P&IDs against its energy equipment checklist and proposes, item by item, whether the drawings show each item, with the tags and sheet behind it, for an energy engineer to approve. The approved review is the basis of the boiler audit's capital options.

Used by: Energy engineers and utilities engineers.

Trigger: A drawing of an asset with an energy checklist is added or revised (DOCUMENT_NEW), or someone asks for its review.

Output: A proposed drawing review: each checklist item Shown, Not shown or Unclear with its evidence, what would settle each Unclear item, and the items the drawing does not cover.

| Item | Value |
|---|---|
| Catalog ID | I76 |
| Domain | Industrial |
| Area | Energy and utilities |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Document Lookup
- Asset Lookup
- Drawing Checklist Lookup
- Drawing Element Lookup
- Propose Drawing Review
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

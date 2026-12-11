---
layout: project-top
date: 2026-11-10
title: "Boiler Efficiency Audit Advisor"
description: "<strong>Boiler Efficiency Audit Advisor</strong>"
extract: "Explains a finished efficiency audit of a fired steam boiler: how much extra fuel it burned against its own normal operation at the same load, which measured pattern explains each part and what it cost, which checks the site should make first, and which energy-saving equipment its drawings do not show."
weight: 710
thumbnail: "/assets/images/agents/cards/i75-boiler-efficiency-audit-advisor.png"
image: "/assets/images/agents/cards/i75-boiler-efficiency-audit-advisor.png"
categories: ["Industrial", "Energy and utilities", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I75_Boiler_Efficiency_Audit_Advisor/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/I75_Boiler_Efficiency_Audit_Advisor/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/I75_Boiler_Efficiency_Audit_Advisor/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Explains a finished efficiency audit of a fired steam boiler: how much extra fuel it burned against its own normal operation at the same load, which measured pattern explains each part and what it cost, which checks the site should make first, and which energy-saving equipment its drawings do not show.

Used by: Energy managers, utilities engineers and boiler house supervisors.

Trigger: A boiler efficiency audit finished for a period (PERFORMANCE_CALC), or someone asks about one.

Output: An energy audit report: excess fuel cost per year first, then each loss with its dates, the readings behind it, the site instrument to check and its annual cost, the data problems left out, and the capital options to consider in priority order; one recommendation per check.

| Item | Value |
|---|---|
| Catalog ID | I75 |
| Domain | Industrial |
| Area | Energy and utilities |
| Kind | advisor |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Boiler Audit Lookup
- Boiler Audit Finding Lookup
- Asset Lookup
- Tag Value Lookup
- Document Lookup
- Source Freshness Lookup
- Publish Report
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

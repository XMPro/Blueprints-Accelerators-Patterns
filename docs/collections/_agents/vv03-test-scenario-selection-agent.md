---
layout: project-top
date: 2026-11-10
title: "Test Scenario Selection Agent"
description: "<strong>Test Scenario Selection Agent</strong>"
extract: "Reviews the scenario space for an agent or a twin, using simulator results, coverage and uncertainty, and proposes the few cases most worth testing live, in the factory or with the customer, for the test lead to approve."
weight: 1110
thumbnail: "/assets/images/agents/cards/vv03-test-scenario-selection-agent.png"
image: "/assets/images/agents/cards/vv03-test-scenario-selection-agent.png"
categories: ["Industrial", "Verification and validation", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV03_Test_Scenario_Selection_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV03_Test_Scenario_Selection_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV03_Test_Scenario_Selection_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/VV03_Test_Scenario_Selection_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Reviews the scenario space for an agent or a twin, using simulator results, coverage and uncertainty, and proposes the few cases most worth testing live, in the factory or with the customer, for the test lead to approve.

Used by: Test engineers and test leads.

Trigger: A test campaign is planned (TEST_PLAN_DUE) or simulator results change the picture (SCENARIO_RESULT).

Output: A proposed test set, ranked, with the reason for each case: a coverage gap, high uncertainty or a safety consequence.

| Item | Value |
|---|---|
| Catalog ID | VV03 |
| Domain | Industrial |
| Area | Verification and validation |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Scenario Lookup
- Scenario Run Lookup
- Agent Deployment Lookup
- Failure Mode Lookup
- Requirement Lookup
- Propose Test Set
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

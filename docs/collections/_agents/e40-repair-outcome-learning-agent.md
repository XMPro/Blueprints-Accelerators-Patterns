---
layout: project-top
date: 2026-11-10
title: "Repair Outcome Learning Agent"
description: "<strong>Repair Outcome Learning Agent</strong>"
extract: "Labels the outcome of each alert that led to work once its close-out is complete, measures alert precision and diagnosis agreement, and returns the results to the agents and models that raised and diagnosed the alert."
weight: 1210
thumbnail: "/assets/images/agents/cards/e40-repair-outcome-learning-agent.png"
image: "/assets/images/agents/cards/e40-repair-outcome-learning-agent.png"
categories: ["Industrial", "Maintenance", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/E40_Repair_Outcome_Learning_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/E40_Repair_Outcome_Learning_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/E40_Repair_Outcome_Learning_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/E40_Repair_Outcome_Learning_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Labels the outcome of each alert that led to work once its close-out is complete, measures alert precision and diagnosis agreement, and returns the results to the agents and models that raised and diagnosed the alert.

Used by: Reliability engineers, maintenance planners, condition monitoring analysts and model owners.

Trigger: A work order that came from an alert is completed (WO_COMPLETED), or the weekly outcome review for an asset class is due (OUTCOME_REVIEW).

Output: An outcome label per alert returned to the source, precision and no-fault-found rates per asset class, failure mode and detection source, and proposals to change alert rules or retrain a model, for approval.

| Item | Value |
|---|---|
| Catalog ID | E40 |
| Domain | Industrial |
| Area | Maintenance |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Alert Outcome Lookup
- Work Order Lookup
- Condition Data Lookup
- Event Lookup
- Prediction Lookup
- Failure Mode Lookup
- Model Validity Lookup
- Asset Lookup
- Record Alert Outcome
- Publish Report
- Propose Alert Rule Change
- Request Model Retraining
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

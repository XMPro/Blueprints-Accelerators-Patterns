---
layout: project-top
date: 2026-11-10
title: "Agent Change Re-test Agent"
description: "<strong>Agent Change Re-test Agent</strong>"
extract: "When an agent's model, prompt, configuration or tools change, asks the simulator integration to rerun the agent's accepted scenarios, compares the new results with the last accepted results and flags regressions before the change goes live."
weight: 1110
thumbnail: "/assets/images/agents/cards/vv02-agent-change-re-test-agent.png"
image: "/assets/images/agents/cards/vv02-agent-change-re-test-agent.png"
categories: ["Industrial", "Verification and validation", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV02_Agent_Change_Re_test_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV02_Agent_Change_Re_test_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/VV02_Agent_Change_Re_test_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/VV02_Agent_Change_Re_test_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

When an agent's model, prompt, configuration or tools change, asks the simulator integration to rerun the agent's accepted scenarios, compares the new results with the last accepted results and flags regressions before the change goes live.

Used by: Agent owners and the MOC coordinator.

Trigger: An agent change is proposed or made (AGENT_CHANGE) or the replay runs finish (SCENARIO_RESULT).

Output: A replay request for the changed version, then a re-test result per change (no regression, regression found, inconclusive) with a scenario-by-scenario comparison.

| Item | Value |
|---|---|
| Catalog ID | VV02 |
| Domain | Industrial |
| Area | Verification and validation |
| Kind | agent |
| Role | Operator (takes part in a running decision within its authority) |
| Highest authority | Advisory |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Agent Change Lookup
- Agent Deployment Lookup
- Scenario Lookup
- Scenario Run Lookup
- MOC Lookup
- Action Status Lookup
- Request Scenario Replay
- Record Retest Result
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

---
layout: project-top
date: 2026-11-10
title: "Customer Escape Notification Agent"
description: "<strong>Customer Escape Notification Agent</strong>"
extract: "Finds which customers received or may receive suspect product and drafts each customer's notification against its contractual notice window, with the condition found, the quantity and the containment."
weight: 1210
thumbnail: "/assets/images/agents/cards/q04-customer-escape-notification-agent.png"
image: "/assets/images/agents/cards/q04-customer-escape-notification-agent.png"
categories: ["Industrial", "Quality and batch", "MAGS Assistant"]
contributor: "XMPro"
role: "Agent"
import_password: Dem0nstr@t1on
how_to_import: /agents/import-guide/
toc: false

files:
  - title: "Team (AI Designer import)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q04_Customer_Escape_Notification_Agent/team.json"
    image: "/assets/images/icons/AI.png"
  - title: "Data Streams"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q04_Customer_Escape_Notification_Agent/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Shared Data Streams (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/datastreams/"
    image: "/assets/images/icons/DS.png"
  - title: "Foundation SQL (once per domain)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/00_Industrial_Foundation/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Package SQL (scope)"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/industrial/Q04_Customer_Escape_Notification_Agent/sql/"
    image: "/assets/images/icons/sql.webp"
  - title: "Simulator scenarios"
    link: "https://github.com/XMPro/Blueprints-Accelerators-Patterns/blob/master/agents/simulator/packs/industrial/Q04_Customer_Escape_Notification_Agent/"
    image: "/assets/images/icons/JSON.png"
---

## What it does

Finds which customers received or may receive suspect product and drafts each customer's notification against its contractual notice window, with the condition found, the quantity and the containment.

Used by: Quality managers and customer quality contacts.

Trigger: Suspect product is found at, in transit to, or possibly shipped to a customer (ESCAPE_FOUND), or a nonconformance is opened on a shipped lot (NC_OPENED).

Output: One draft notification per customer shipment, marked confirmed, in transit or possibly shipped, with the time left in its notice window, for the quality manager to approve and send.

| Item | Value |
|---|---|
| Catalog ID | Q04 |
| Domain | Industrial |
| Area | Quality and batch |
| Kind | agent |
| Role | Creator (produces something a person reviews before use) |
| Highest authority | Approval |

## Tools it uses

Served by Data Streams: lookups, and the actions it submits when you ask for them in chat:

- Customer Shipment Lookup
- Quality Lookup
- Genealogy Lookup
- Event Lookup
- Nonconformance History Lookup
- Draft Customer Notification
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

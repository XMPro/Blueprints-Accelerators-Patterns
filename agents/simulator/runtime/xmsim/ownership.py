"""Field ownership contract (design 2.2, SIM-04).

Ownership is recorded per field and lifecycle stage. The contract is produced from the foundation DDL
for every table the 126 offerings touch: each table gets an owner class, columns that another writer
owns are listed as exceptions, and writes are checked against it at run time. A write by the wrong
owner is a harness fault (it makes the run's world invalid), never a silent correction.

Writers
  fixture            fixture bootstrap, before agents start
  observation        observation layer: new readings, tag values, movements, inbound tickets
  external           simulated external system: status of records the pipeline caused to exist
  service            declared service adapter results (predictions, data quality, FRS stub, engines)
  pipeline           the package's own SQL procedures and triggers (system under test)
  intake             the package's action intake stream (51 / 15) inserting MAGS action messages
  approver           scripted approver: input fields of a pending card only
  receipt            executor publishing receipts through the existing receipt stream (53 / 17)
  housekeeping       the housekeeping tick (54 / 23)
  agent_artifact     agent outputs written from an eligible released action
  it_streams         IT package streams 06 to 11 (the IT pipeline)
  results_publisher  IndScenarioRun rows and IndScenario summary fields
  agent_register     IndAgentDeployment, IndAgentChange
  telemetry_writer   IndAgentTelemetry
"""
from __future__ import annotations

import csv
import io
import re
from dataclasses import dataclass, field

WRITERS = ("fixture", "observation", "external", "service", "pipeline", "intake", "approver", "receipt",
           "housekeeping", "agent_artifact", "it_streams", "results_publisher", "agent_register", "telemetry_writer")

# Tables written by the pipelines' own procedures (status, audit, outbox, cards, cases)
PIPELINE_TABLES = {
    "IndActionRequest", "IndAuditLog", "IndActionEvent", "IndApproval", "IndResponseCase",
    "SCActionRequest", "SCAuditLog", "SCActionEvent", "SCApproval", "SCResponseCase",
}
# Business tables whose rows exist only after an executed effect; status is then advanced by the external system
EFFECT_TABLES_SC = {"SCRequisition", "SCNegotiation", "SCNegotiationOffer"}
# Policy inputs fixed for the scenario by the fixture bootstrap (test-policy overrides recorded per run)
POLICY_TABLES = {"IndLimit", "IndSetting", "IndActionParam", "IndTeamScope", "IndTeamAgent", "IndActionPermission",
                 "IndApprover", "IndOperatingLimit", "SCLimit", "SCSetting", "SCTeamScope", "SCTeamAgent",
                 "SCActionPermission", "SCApprover"}
SERVICE_TABLES = {"IndPrediction", "IndDataQuality", "IndFRSRun", "IndPerformanceCalc", "IndImageReading",
                  "IndModelCheck", "IndModel", "IndDocument", "IndWarranty", "IndMOC", "IndRequirement",
                  "SCCausalRun", "SCCausalCause", "SCNegotiationRecommendation", "SCPlanRun", "SCPlanLine",
                  "SCPlanException", "SCMasterDataIssue", "SCRiskSignal"}
OBSERVATION_TABLES = {"IndCondition", "IndTagValue", "IndTagHourly", "IndAlarm", "IndProductionHour", "IndDowntime",
                      "IndSPCSample", "IndEnergyHour", "IndEmission", "IndLabResult", "IndSafetyState", "IndRound",
                      "IndOperatorLog", "IndLoopAssessment", "IndEvent", "IndFailure", "IndNotification",
                      "IndSafetyObservation", "IndBatchPhase", "IndFieldTask",
                      "SCInventory", "SCDemandHistory", "SCPurchaseOrder", "SCSupplierMessage", "SCSalesOrder",
                      "SCSalesOrderLine", "SCCustomerMessage", "SCFreightQuote", "SCQuote", "SCInspectionResult",
                      "SCDepotStatus", "SCPlanOverride", "SCBudget", "SCSupplierItem"}
RESULTS_TABLES = {"IndScenarioRun", "IndScenario"}
REGISTER_TABLES = {"IndAgentDeployment", "IndAgentChange"}


@dataclass
class Rule:
    table: str
    column: str          # '*' for the whole row
    op: str              # insert | update
    stage: str           # bootstrap | run | any
    writers: tuple
    note: str = ""


@dataclass
class OwnershipViolation:
    writer: str
    table: str
    columns: tuple
    op: str
    stage: str
    reason: str


@dataclass
class Contract:
    rules: list = field(default_factory=list)
    violations: list = field(default_factory=list)

    def _match(self, table, column, op, stage):
        hits = [r for r in self.rules if r.table == table and r.op == op and r.stage in (stage, "any")
                and (r.column == column or r.column == "*")]
        specific = [r for r in hits if r.column == column]
        return specific or hits

    def check(self, writer: str, table: str, columns, op: str, stage: str) -> OwnershipViolation | None:
        if writer not in WRITERS:
            v = OwnershipViolation(writer, table, tuple(columns), op, stage, "unknown writer")
            self.violations.append(v)
            return v
        for col in columns:
            rules = self._match(table, col, op, stage)
            if not rules:
                v = OwnershipViolation(writer, table, tuple(columns), op, stage, f"no owner rule for {table}.{col} ({op}, {stage})")
                self.violations.append(v)
                return v
            if not any(writer in r.writers for r in rules):
                owners = sorted({w for r in rules for w in r.writers})
                v = OwnershipViolation(writer, table, tuple(columns), op, stage,
                                       f"{table}.{col} {op} during {stage} is owned by {', '.join(owners)}")
                self.violations.append(v)
                return v
        return None

    def to_csv(self) -> str:
        buf = io.StringIO()
        w = csv.writer(buf)
        w.writerow(["table", "column", "operation", "stage", "owners", "note"])
        for r in sorted(self.rules, key=lambda r: (r.table, r.column != "*", r.column, r.op, r.stage)):
            w.writerow([r.table, r.column, r.op, r.stage, " | ".join(r.writers), r.note])
        return buf.getvalue()


def build_contract(schema: dict) -> Contract:
    """Contract for every table in the three foundation DDLs (a superset of the tables the offerings touch)."""
    c = Contract()
    R = c.rules.append

    def table_rule(t, ins_run, upd_run, note=""):
        R(Rule(t, "*", "insert", "bootstrap", ("fixture",), "starting records"))
        R(Rule(t, "*", "update", "bootstrap", ("fixture",), "starting records"))
        if ins_run:
            R(Rule(t, "*", "insert", "run", tuple(ins_run), note))
        if upd_run:
            R(Rule(t, "*", "update", "run", tuple(upd_run), note))

    for t in schema:
        if t in PIPELINE_TABLES:
            table_rule(t, ("pipeline",), ("pipeline",), "pipeline only: status, revision, approval state, audit, outbox")
        elif t in POLICY_TABLES:
            table_rule(t, (), (), "policy input fixed for the scenario; test-policy overrides recorded per run")
        elif t in SERVICE_TABLES:
            table_rule(t, ("service",), ("service",), "declared service adapter result; never the output under test")
        elif t in OBSERVATION_TABLES:
            table_rule(t, ("observation",), ("observation",), "new observations as inserts so package triggers fire")
        elif t in RESULTS_TABLES:
            table_rule(t, ("results_publisher",), ("results_publisher",), "results publisher (controller)")
        elif t == "IndAgentTelemetry":
            table_rule(t, ("telemetry_writer",), (), "optional simulated telemetry")
        elif t in REGISTER_TABLES:
            table_rule(t, ("agent_register",), ("agent_register",), "agent register (fixture or customer register)")
        elif t in ("IndActionInbox", "SCActionInbox"):
            table_rule(t, ("intake",), ("pipeline",), "intake stream inserts MAGS action messages; the procedures set state")
        elif t in ("IndActionReceipt", "SCActionReceipt"):
            table_rule(t, ("receipt",), ("pipeline",), "executor publishes receipts through the receipt stream")
        elif t in ("IndHousekeepingTick", "SCHousekeepingTick"):
            table_rule(t, ("housekeeping",), (), "housekeeping tick")
        elif t in EFFECT_TABLES_SC:
            table_rule(t, ("external",), ("external",), "created only from a released action, then advanced by the external system")
        elif t.startswith("IT"):
            if t in ("ITUser", "ITEquipment"):
                table_rule(t, (), (), "master data")
            elif t in ("ITWorkOrder", "ITTechnicianCard", "ITAuditLog"):
                table_rule(t, ("it_streams",), ("it_streams", "external"), "IT package streams create; external system advances")
            else:
                table_rule(t, ("observation", "it_streams"), ("observation", "it_streams"), "inbound tickets and replies; IT streams write the agent's messages and status")
        else:
            # master and context data: fixed at bootstrap; observation or external during the run
            table_rule(t, ("observation", "external"), ("observation", "external"), "context data")

    # Column exceptions (more specific rules win)
    def col(t, cname, op, stage, writers, note):
        if t in schema and (cname == "*" or cname in schema[t].columns):
            R(Rule(t, cname, op, stage, tuple(writers), note))

    col("IndAsset", "safety_hold", "update", "run", ("pipeline",), "changed only by an action (place-safety-hold, request-hold-release)")
    col("IndAsset", "updated_at", "update", "run", ("pipeline", "observation", "external"), "touched by every writer")
    for cname in ("current_mode",):
        col("IndAsset", cname, "update", "run", ("observation",), "mode changes come from the world")
    for cname in ("below_rop_since", "stockout_since"):
        col("SCInventory", cname, "update", "run", ("pipeline",), "set by trg_SCInventory_Crossing")
    col("SCDepotStatus", "low_supply_since", "update", "run", ("pipeline",), "set by trg_SCDepotStatus_Low")
    for cname in ("decision", "changed_parameters_json", "decision_note", "decided_by", "decided_at"):
        col("IndApproval", cname, "update", "run", ("approver", "pipeline"), "approver writes card inputs; the procedure clears them on error")
        col("SCApproval", cname, "update", "run", ("approver", "pipeline"), "approver writes card inputs; the procedure clears them on error")
    for cname in ("decision", "decision_note", "decided_by", "decided_at"):
        col("ITTechnicianCard", cname, "update", "run", ("approver",), "technician decision")
    col("ITTechnicianCard", "state", "update", "run", ("it_streams", "approver"), "card addressed")
    for cname in ("wo_status", "completed_notes", "updated_at"):
        col("ITWorkOrder", cname, "update", "run", ("external",), "service desk tool advances the order")
    for cname in ("ticket_status", "resolution_summary", "closed_at", "updated_at", "sop_id"):
        col("ITTicket", cname, "update", "run", ("it_streams",), "Stream 08 sets status")
    col("ITTicket", "waiting_since", "update", "run", ("pipeline",), "trg_ITTicket_WaitingSince")
    col("IndEvent", "*", "insert", "run", ("observation", "pipeline", "results_publisher", "agent_register",
                                            "telemetry_writer", "service"), "collector streams, package triggers, pipeline effects")
    col("IndWorkOrder", "*", "insert", "run", ("external",), "created by the maintenance system only after a released notification or work request")
    col("IndNotification", "*", "insert", "run", ("observation", "external"), "inbound requests (observation) or created from a released raise-notification (external)")
    col("IndFieldTask", "*", "insert", "run", ("external",), "field task created from a released create-field-task")
    col("IndFieldTask", "*", "update", "run", ("external", "observation"), "field task progress")
    for t in ("SCRequisition",):
        col(t, "*", "insert", "run", ("external",), "requisition created only from a released replenishment request")
    return c


def touched_tables(lib, offering_map: dict | None = None) -> set:
    """Tables the 126 offerings touch: tool tables, input tables in the review map, pipeline and results tables."""
    out = set(PIPELINE_TABLES | POLICY_TABLES | RESULTS_TABLES | REGISTER_TABLES | {"IndAgentTelemetry", "IndActionInbox",
              "SCActionInbox", "IndActionReceipt", "SCActionReceipt", "IndEvent", "IndAsset"})
    for t in lib.ind_schema.TOOLS:
        out.add(t["table"])
    if offering_map:
        for o in offering_map.values():
            out.update(o.get("input_tables", []))
    out.update(t for t in lib.schema if t.startswith("SC") or t.startswith("IT"))
    return {t for t in out if t in lib.schema}

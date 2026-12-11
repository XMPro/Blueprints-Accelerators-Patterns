"""Turn one boiler audit run into the rows of dbo.IndBoilerAudit and dbo.IndBoilerAuditFinding.

The column meanings and statuses are the data contract in the library's foundation document
BOILER_AUDIT_CONTRACT.md, read by the Boiler Efficiency Audit Advisor (I75). Nothing here calculates
an audit figure: every number is copied from the audit's own outputs (run record, findings and
interval results). Figures the audit withheld (no price, factor or operating hours) stay empty."""
from __future__ import annotations

import datetime as dt
import json
import math
from typing import Any

import pandas as pd

# Column widths from the foundation DDL: N = NVARCHAR(100), S = NVARCHAR(30), T = NVARCHAR(400).
AUDIT_COLUMNS = {
    "audit_id": "N", "asset_id": "N", "period_start": "DT", "period_end": "DT", "baseline_start": "DT",
    "baseline_end": "DT", "efficiency_pct": "D", "baseline_efficiency_pct": "D", "excess_gas_mscf": "D",
    "excess_mmbtu": "D", "uncertainty_mmbtu": "D", "excess_cost": "D", "currency": "S", "excess_co2_t": "D",
    "comparable_hours": "D", "excluded_hours": "D", "annual_hours": "D", "annual_cost": "D", "annual_co2_t": "D",
    "gas_price": "D", "hhv_btu_scf": "D", "co2_t_per_mmbtu": "D", "method_ref": "N", "calculated_at": "DT",
}
FINDING_COLUMNS = {
    "finding_id": "N", "audit_id": "N", "asset_id": "N", "finding_kind": "S", "subject": "T", "status": "S",
    "period_start": "DT", "period_end": "DT", "excess_mmbtu": "D", "annual_cost": "D", "evidence": "T",
    "instrument": "N", "check_action": "T", "alternatives": "T", "overlaps_with": "N", "priority": "I",
    "source_ref": "N", "calculated_at": "DT",
}
EVENT_COLUMNS = {
    "event_id": "N", "event_timestamp": "DT", "event_type": "S", "asset_id": "N", "subject_id": "N",
    "severity": "S", "detail": "M", "source": "N",
}
WIDTH = {"N": 100, "S": 30, "T": 400}

# Audit finding codes to the contract's kinds and subjects.
LOSS = {"excess_air": "Excess air", "economizer": "Economizer fouling or bypass", "condensate": "Lost condensate return",
        "blowdown": "Excess blowdown", "combined": "Combined", "performance_lead": "Performance change",
        "normal_load": "Load change"}
DATA = {"unsupported_load": "Load outside baseline range", "meter_bias": "Meter disagreement"}
STATUS = {"quantified": "Quantified", "lead": "Lead", "normal": "Normal", "excluded": "Excluded"}
# The audit tag whose site instrument a check names, per finding code.
KEY_TAG = {"excess_air": "dry_o2_pct", "economizer": "econ_water_out_f", "condensate": "condensate_klb_h",
           "blowdown": "blowdown_klb_h", "combined": "dry_o2_pct", "performance_lead": "gas_scfh",
           "normal_load": "steam_klb_h", "unsupported_load": "steam_klb_h", "meter_bias": "reference_gas_scfh"}
UNEXPLAINED_CHECK = ("Check gas meter calibration, steam traps and insulation, and the losses the mapped tags "
                     "cannot see (radiation, carryover, unmetered users).")


def _num(x: Any) -> float | None:
    """A finite number, or None. Empty strings, NaN and None are missing, never zero."""
    if x is None or (isinstance(x, str) and not x.strip()):
        return None
    try:
        v = float(x)
    except (TypeError, ValueError):
        return None
    return v if math.isfinite(v) else None


def _time(x: Any) -> dt.datetime | None:
    if x is None or (isinstance(x, float) and math.isnan(x)) or (isinstance(x, str) and not x.strip()):
        return None
    t = pd.Timestamp(x)
    if t.tzinfo is not None:
        t = t.tz_convert("UTC").tz_localize(None)
    return t.to_pydatetime().replace(microsecond=0)


def _text(x: Any, width: int = WIDTH["T"]) -> str | None:
    """Plain text cut to the column width; long text ends in '...' so a cut is visible."""
    if x is None or (isinstance(x, float) and math.isnan(x)):
        return None
    s = " ".join(str(x).split())
    if not s:
        return None
    return s if len(s) <= width else s[: width - 3].rstrip() + "..."


def _instrument(code: str, tag_map: dict) -> str | None:
    tag = KEY_TAG.get(code)
    if not tag:
        return None
    spec = tag_map.get(tag)
    if isinstance(spec, dict) and spec.get("source"):
        return _text(spec["source"], WIDTH["N"])
    return tag   # a historian column already named like the audit tag


def _baseline(intervals: pd.DataFrame) -> tuple[dt.datetime | None, dt.datetime | None, float | None]:
    """Start, end and HHV efficiency of the baseline (healthy) period, from the audit's interval results."""
    if intervals is None or "baseline" not in intervals or not len(intervals):
        return None, None, None
    base = intervals[intervals["baseline"].fillna(False).astype(bool)]
    if not len(base):
        return None, None, None
    ok = base[base["efficiency_hhv_pct"].notna() & base["duration_h"].gt(0)]
    eff = None
    if len(ok):
        fuel = float((ok["observed_fuel_mmbtu_h"] * ok["duration_h"]).sum())
        heat = float((ok["steam_useful_mmbtu_h"] * ok["duration_h"]).sum())
        eff = 100 * heat / fuel if fuel > 0 else None
    return _time(base["timestamp"].min()), _time(base["timestamp"].max()), eff


def build(record: dict, findings: pd.DataFrame, intervals: pd.DataFrame, *, asset_id: str, audit_id: str,
          calculated_at: dt.datetime, method_ref: str) -> dict:
    """Rows for one audit: {'audit': {...}, 'findings': [...], 'event': {...}}."""
    s = record["summary"]
    cfg = record.get("configuration", {})
    tag_map = cfg.get("tag_map", {}) or {}
    b_start, b_end, b_eff = _baseline(intervals)
    span, comparable = _num(s.get("audit_span_hours")), _num(s.get("comparable_hours"))
    gas = _num(s.get("excess_gas_scf"))
    ef = _num(s.get("co2_kg_per_mmbtu"))
    uncertainty = _num(s.get("uncertainty_fuel_mmbtu"))
    audit = dict(
        audit_id=audit_id, asset_id=asset_id,
        period_start=_time(s.get("first_timestamp")), period_end=_time(s.get("last_timestamp")),
        baseline_start=b_start, baseline_end=b_end,
        efficiency_pct=_num(s.get("efficiency_hhv_pct")), baseline_efficiency_pct=b_eff,
        excess_gas_mscf=gas / 1000 if gas is not None else None, excess_mmbtu=_num(s.get("excess_fuel_mmbtu")),
        uncertainty_mmbtu=uncertainty, excess_cost=_num(s.get("cost")),
        currency=_text(record.get("currency") or cfg.get("currency"), WIDTH["S"]) if _num(s.get("cost")) is not None else None,
        excess_co2_t=_num(s.get("co2_t")), comparable_hours=comparable,
        excluded_hours=(span - comparable) if span is not None and comparable is not None else None,
        annual_hours=_num(s.get("annual_hours")), annual_cost=_num(s.get("annual_cost")), annual_co2_t=_num(s.get("annual_co2_t")),
        gas_price=_num(s.get("price_per_mmbtu")), hhv_btu_scf=_num(s.get("hhv_btu_scf")),
        co2_t_per_mmbtu=ef / 1000 if ef is not None else None,
        method_ref=_text(method_ref, WIDTH["N"]), calculated_at=calculated_at)

    rows: list[dict] = []

    def add(**kw):
        rows.append(dict({c: None for c in FINDING_COLUMNS}, finding_id=f"{audit_id}-F{len(rows) + 1:02d}",
                         audit_id=audit_id, asset_id=asset_id, calculated_at=calculated_at, **kw))

    loss_of: dict[str, list[tuple[float, str]]] = {}   # finding code -> (size, finding ID) of its quantified losses
    for f in findings.to_dict("records") if findings is not None else []:
        code = f.get("code")
        if code in LOSS:
            kind, subject = "Loss", LOSS[code]
        elif code in DATA:
            kind, subject = "Data problem", DATA[code]
        else:
            kind, subject = "Loss", str(code).replace("_", " ").capitalize()
        add(finding_kind=kind, subject=subject, status=STATUS.get(f.get("status"), "Lead"),
            period_start=_time(f.get("start")), period_end=_time(f.get("end")),
            excess_mmbtu=_num(f.get("fuel_mmbtu")), annual_cost=_num(f.get("annual_cost")),
            evidence=_text(f.get("root_cause") or f.get("evidence")), instrument=_instrument(code, tag_map),
            check_action=_text(f.get("action") or f.get("next_check")), alternatives=_text(f.get("alternative")))
        if rows[-1]["status"] == "Quantified" and rows[-1]["excess_mmbtu"] is not None:
            loss_of.setdefault(code, []).append((rows[-1]["excess_mmbtu"], rows[-1]["finding_id"]))

    # The part of the gap no measured pattern explains. Below the uncertainty it is not established.
    unexplained = _num(s.get("unexplained_fuel_mmbtu"))
    if unexplained is not None and unexplained > 0:
        below = uncertainty is not None and unexplained <= uncertainty
        note = f"{unexplained:,.0f} MMBtu of the gap is not tied to any measured pattern"
        if below:
            note += f"; smaller than the audit uncertainty of {uncertainty:,.0f} MMBtu"
        add(finding_kind="Loss", subject="Unexplained", status="Not established" if below else "Lead",
            period_start=audit["period_start"], period_end=audit["period_end"], excess_mmbtu=unexplained,
            evidence=_text(note), check_action=UNEXPLAINED_CHECK, alternatives="Meter error; losses with no tag")

    # Losses that run at the same time are never added; mark each with the first one it overlaps.
    losses = [r for r in rows if r["finding_kind"] == "Loss" and r["status"] in ("Quantified", "Lead")
              and r["subject"] != "Unexplained" and r["period_start"] and r["period_end"]]
    for i, a in enumerate(losses):
        for b in losses[:i] + losses[i + 1:]:
            if a["period_start"] < b["period_end"] and b["period_start"] < a["period_end"]:
                a["overlaps_with"] = b["finding_id"]
                break

    cap = record.get("capital_improvements") or {}
    source = _text(cap.get("source"), WIDTH["N"])
    for item in cap.get("recommend", []):
        sup = item.get("audit_support") or {}
        text = " ".join(x for x in (item.get("evidence"), item.get("why")) if x)
        if sup.get("findings"):
            text += " Addresses the measured " + ", ".join(sup["findings"]) + " loss."
        # The loss this option addresses: the same money, so it points at it and is never added to the losses.
        carried = sorted((x for c in sup.get("codes", []) for x in loss_of.get(c, [])), reverse=True)
        add(finding_kind="Capital option", subject=_text(item.get("title") or item.get("key")), status="Not shown",
            excess_mmbtu=_num(sup.get("fuel_mmbtu")), annual_cost=_num(sup.get("annual_cost")),
            evidence=_text(text), priority=int(item["priority"]) if item.get("priority") is not None else None,
            overlaps_with=carried[0][1] if carried else None, source_ref=source)
    for item in cap.get("unclear", []):
        title = item.get("title") or item.get("key")
        add(finding_kind="Capital option", subject=_text(title), status="Unclear", evidence=_text(item.get("evidence")),
            check_action=_text(f"Check on site whether this is fitted: {title}"), source_ref=source)

    start, end = audit["period_start"], audit["period_end"]
    event = dict(event_id=_text(f"PC-{audit_id}", WIDTH["N"]), event_timestamp=calculated_at, event_type="PERFORMANCE_CALC",
                 asset_id=asset_id, subject_id=audit_id, severity="Low",
                 detail=f"Boiler efficiency audit {audit_id} finished for {asset_id} for {start:%Y-%m-%d} to {end:%Y-%m-%d}"
                 if start and end else f"Boiler efficiency audit {audit_id} finished for {asset_id}",
                 source="boiler audit service")
    out = {"audit": audit, "findings": rows, "event": event}
    check(out)
    return out


def check(rows: dict) -> None:
    """Refuse rows that would not load: an ID longer than its column, or a missing key."""
    for name, cols, items in (("IndBoilerAudit", AUDIT_COLUMNS, [rows["audit"]]),
                              ("IndBoilerAuditFinding", FINDING_COLUMNS, rows["findings"]),
                              ("IndEvent", EVENT_COLUMNS, [rows["event"]])):
        for r in items:
            for c, t in cols.items():
                v = r.get(c)
                if isinstance(v, str) and t in WIDTH and len(v) > WIDTH[t]:
                    raise ValueError(f"{name}.{c} is {len(v)} characters; the column holds {WIDTH[t]}: {v[:60]}")
    for key in ("audit_id", "asset_id"):
        if not rows["audit"].get(key):
            raise ValueError(f"IndBoilerAudit.{key} is required")


def to_json(rows: dict) -> str:
    return json.dumps(rows, indent=1, default=lambda v: v.isoformat() if isinstance(v, dt.datetime) else str(v)) + "\n"

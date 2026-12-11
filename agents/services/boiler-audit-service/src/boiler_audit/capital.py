"""Capital improvements suggested by a P&ID review, linked to the audit's own findings.

Claude reviews the drawings and records each checklist item as present, not_shown or
unclear in the configuration's ``pid_review``. This module validates that review and
turns it into a short, ranked list. It never invents a savings percentage: the only
quantities shown are losses this audit measured in the historian data.
"""
from __future__ import annotations

import json
from typing import Any

import pandas as pd

STATUSES = ("present", "not_shown", "unclear")

# key: (title, why it saves energy, related audit finding codes)
# Listed in default priority order: fuel savings before electricity, broad before niche.
# Items tied to a loss this audit measured are ranked above all of these.
CATALOG: dict[str, tuple[str, str, tuple[str, ...]]] = {
    "o2_trim": (
        "O₂ trim control",
        "Trims the air-fuel ratio from the flue gas O₂ reading, so excess air stays low across the firing range.",
        ("excess_air", "combined"),
    ),
    "economizer": (
        "Feedwater economizer",
        "Recovers flue gas heat into the feedwater, lowering stack temperature and gas use.",
        ("economizer", "combined"),
    ),
    "condensate_return": (
        "Condensate return to the deaerator",
        "Returns hot, treated water, cutting makeup water, chemicals and deaerator steam.",
        ("condensate",),
    ),
    "blowdown_heat_recovery": (
        "Blowdown heat recovery (flash tank and heat exchanger)",
        "Recovers flash steam and heat from continuous blowdown to preheat makeup water.",
        ("blowdown",),
    ),
    "combustion_controls": (
        "Parallel positioning or cross-limited combustion control",
        "Separate fuel and air actuators hold a tighter air-fuel ratio than a single mechanical linkage.",
        ("excess_air", "combined"),
    ),
    "auto_blowdown": (
        "Automatic blowdown control on conductivity",
        "Blows down only as much as water chemistry needs, instead of a fixed manual valve setting.",
        ("blowdown",),
    ),
    "condensing_economizer": (
        "Condensing economizer or makeup water heater on the stack",
        "Recovers further sensible and latent heat from the flue gas into a cold water stream such as makeup.",
        (),
    ),
    "deaerator_vent_condenser": (
        "Deaerator vent condenser",
        "Recovers heat from the steam vented with non-condensable gases, preheating makeup water.",
        (),
    ),
    "fan_vfd": (
        "Variable-speed drive on the combustion air fan",
        "Cuts fan electricity at part load; often paired with O₂ trim for better air control.",
        (),
    ),
    "feedwater_pump_vfd": (
        "Variable-speed drive on the feedwater pump",
        "Cuts pump electricity compared with throttling or recirculation at part load.",
        (),
    ),
}

LABELS = {"excess_air": "excess air", "economizer": "economizer", "condensate": "condensate",
          "blowdown": "blowdown", "combined": "combined excess air and economizer"}


def validate(review: Any) -> dict | None:
    """Return the review unchanged if it is well formed; raise ValueError otherwise."""
    if review is None:
        return None
    if not isinstance(review, dict):
        raise ValueError("pid_review must be an object.")
    items = review.get("items", {})
    if not isinstance(items, dict):
        raise ValueError("pid_review.items must be an object keyed by checklist item.")
    for key, entry in items.items():
        if key not in CATALOG:
            raise ValueError(f"Unknown pid_review item {key!r}. Valid items: {', '.join(CATALOG)}.")
        if not isinstance(entry, dict) or entry.get("status") not in STATUSES:
            raise ValueError(f"pid_review item {key!r} needs a status of {', '.join(STATUSES)}.")
    extra = review.get("additional", [])
    if not isinstance(extra, list) or not all(
            isinstance(e, dict) and isinstance(e.get("title"), str) and e["title"].strip() for e in extra):
        raise ValueError("pid_review.additional must be a list of objects with a title.")
    return review


def _support(codes: tuple[str, ...], findings: pd.DataFrame) -> dict | None:
    if findings is None or findings.empty or not codes or not {"code", "status"}.issubset(findings):
        return None
    rows = findings[findings["code"].isin(codes) & findings["status"].isin(["quantified", "lead"])]
    if rows.empty:
        return None
    quantified = rows[rows["status"] == "quantified"]

    def total(column):
        if not len(quantified) or column not in quantified:
            return None
        value = pd.to_numeric(quantified[column], errors="coerce").sum(min_count=1)
        return None if pd.isna(value) else float(value)

    lead_row = rows.sort_values("annual_cost" if "annual_cost" in rows else "code", ascending=False,
                                na_position="last").iloc[0]
    try:
        readings = json.loads(lead_row.get("readings")) if isinstance(lead_row.get("readings"), str) else {}
    except ValueError:
        readings = {}
    return {
        "readings": readings,
        "start": str(lead_row.get("start")) if lead_row.get("start") is not None else None,
        "end": str(lead_row.get("end")) if lead_row.get("end") is not None else None,
        "findings": sorted({LABELS.get(c, c) for c in rows["code"]}),
        "codes": sorted(set(rows["code"])),
        "count": int(len(rows)),
        "fuel_mmbtu": total("fuel_mmbtu"),
        "cost": total("cost"),
        "annual_fuel_mmbtu": total("annual_fuel_mmbtu"),
        "annual_cost": total("annual_cost"),
    }


def recommendations(review: dict | None, findings: pd.DataFrame) -> dict:
    """Ranked capital improvements plus the items the drawings already show or leave unclear."""
    if not review:
        return {"reviewed": False, "source": None, "recommend": [], "unclear": [], "present": []}
    items = review.get("items", {})
    recommend, unclear, present = [], [], []
    for key, (title, why, codes) in CATALOG.items():
        entry = items.get(key)
        if entry is None:
            continue
        note = entry.get("evidence") or entry.get("note")
        if entry["status"] == "present":
            present.append({"key": key, "title": title, "evidence": note})
        elif entry["status"] == "unclear":
            unclear.append({"key": key, "title": title, "evidence": note})
        else:
            recommend.append({"key": key, "title": title, "why": why, "evidence": note,
                              "audit_support": _support(codes, findings)})
    for e in review.get("additional", []):
        recommend.append({"key": "additional", "title": e["title"].strip(), "why": e.get("why"),
                          "evidence": e.get("evidence"), "audit_support": None})
    # Priority: items tied to a measured loss, largest annual cost (else energy) first; then items
    # tied only to an unquantified lead; then the catalog's default order; then additional items.
    order = {id(r): i for i, r in enumerate(recommend)}

    def rank(r):
        support = r["audit_support"]
        if support is None:
            return (2, 0, order[id(r)])
        size = next((support[k] for k in ("annual_cost", "cost", "annual_fuel_mmbtu", "fuel_mmbtu")
                     if support.get(k) is not None), None)
        return (0, -size, order[id(r)]) if size is not None else (1, 0, order[id(r)])

    recommend.sort(key=rank)
    for priority, r in enumerate(recommend, 1):
        r["priority"] = priority
    return {"reviewed": True, "source": review.get("source"), "recommend": recommend,
            "unclear": unclear, "present": present}


def grounded_reason(key: str, support: dict | None, window: str) -> str | None:
    """One sentence tying an upgrade to the readings of the loss it addresses, or None."""
    if not support:
        return None
    r = support.get("readings") or {}

    def pair(name):
        v = r.get(name) or {}
        a, n = v.get("actual"), v.get("normal")
        return (a, n) if isinstance(a, (int, float)) and isinstance(n, (int, float)) else None

    o2, bd, mk, econ = pair("dry_o2_pct"), pair("blowdown_fraction"), pair("makeup_fraction"), pair("econ_recovery_mmbtu_h")
    if key in ("o2_trim", "combustion_controls") and o2:
        return f"Would hold O₂ near the normal {o2[1]:.1f}% instead of the {o2[0]:.1f}% seen {window}."
    if key == "auto_blowdown" and bd:
        return f"Would hold blowdown near the normal {100*bd[1]:.1f}% of steam flow instead of the {100*bd[0]:.1f}% seen {window}."
    if key == "blowdown_heat_recovery" and bd:
        return f"Blowdown ran at {100*bd[0]:.1f}% of steam flow {window}; recovery returns part of that heat to the makeup water."
    if key == "condensate_return" and mk:
        return f"Makeup reached {100*mk[0]:.1f}% of deaerator inflow {window}, against a normal {100*mk[1]:.1f}%."
    if key == "economizer" and econ:
        return f"Economizer recovery fell to {econ[0]:.2f} MMBtu/h {window}, against a normal {econ[1]:.2f}."
    return None

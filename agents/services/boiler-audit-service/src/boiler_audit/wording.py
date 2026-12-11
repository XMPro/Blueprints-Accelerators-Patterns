"""Plain, data-grounded root cause and action text for each finding.

Every sentence cites the readings that define the finding: the actual median over the
episode and what the healthy model expects at the same load. Site tag names come from
the configuration's tag map, so actions point at real instruments. Only the one or two
readings that matter are quoted.
"""
from __future__ import annotations

import math
from typing import Any


def _ok(*values: Any) -> bool:
    return all(v is not None and isinstance(v, (int, float)) and math.isfinite(v) for v in values)


def _pair(r: dict, key: str) -> tuple[float, float] | None:
    v = r.get(key) or {}
    a, n = v.get("actual"), v.get("normal")
    return (a, n) if _ok(a, n) else None


def _pct(x: float) -> str:
    return f"{100 * x:.1f}%"


def tag(tags: dict, key: str, fallback: str) -> str:
    """The site's name for a measurement, or a plain description when unmapped."""
    entry = (tags or {}).get(key)
    source = entry.get("source") if isinstance(entry, dict) else None
    return f"{source}" if source else fallback


def _stack_clause(r: dict) -> str:
    s = _pair(r, "stack_f")
    if not s:
        return ""
    diff = s[0] - s[1]
    if abs(diff) < 1:
        return ""
    return f", and the stack ran {abs(diff):.0f} °F {'hotter' if diff > 0 else 'cooler'} than normal"


def describe(code: str, r: dict, tags: dict, window: str) -> tuple[str, str]:
    """Return (root cause, action) for one finding. r maps reading -> {actual, normal}."""
    o2 = _pair(r, "dry_o2_pct")
    econ = _pair(r, "econ_recovery_mmbtu_h")
    makeup = _pair(r, "makeup_fraction")
    da = _pair(r, "deaerator_fraction")
    bd = _pair(r, "blowdown_fraction")
    gas = _pair(r, "gas_scfh")
    o2_tag = tag(tags, "dry_o2_pct", "the flue gas O₂ analyzer")
    gas_tag = tag(tags, "gas_scfh", "the boiler gas meter")

    if code == "excess_air" and o2:
        root = (f"O₂ averaged {o2[0]:.1f}% against a normal {o2[1]:.1f}% for this load{_stack_clause(r)}. "
                "The extra air is carrying heat up the stack.")
        action = (f"Check {o2_tag} against a portable analyzer. If it reads true, have a qualified burner "
                  "technician retune the air-fuel ratio.")
        return root, action
    if code == "economizer" and econ:
        root = (f"The economizer recovered {econ[0]:.2f} MMBtu/h against a normal {econ[1]:.2f} for this load"
                f"{_stack_clause(r)}. Less flue gas heat reached the feedwater.")
        out_tag = tag(tags, "econ_water_out_f", "the economizer water outlet temperature")
        action = (f"Check the economizer bypass damper and {out_tag}. If recovery is still low, "
                  "inspect and clean the tubes.")
        return root, action
    if code == "condensate" and makeup:
        root = f"Makeup was {_pct(makeup[0])} of deaerator inflow against a normal {_pct(makeup[1])}"
        if da:
            root += f", and deaerator steam rose to {_pct(da[0])} of boiler steam from {_pct(da[1])}"
        root += ". Cold makeup replaced hot condensate."
        cond_tag = tag(tags, "condensate_klb_h", "condensate return flow")
        action = f"Trace which return dropped {window}: compare {cond_tag} with the plant's operating log."
        return root, action
    if code == "blowdown" and bd:
        root = (f"Blowdown was {_pct(bd[0])} of steam flow against a normal {_pct(bd[1])} for this load. "
                "Hot boiler water was sent to drain.")
        bd_tag = tag(tags, "blowdown_klb_h", "the blowdown flow meter")
        action = (f"Ask water treatment whether conductivity needed it {window}. If not, reset the blowdown "
                  f"rate and check {bd_tag}.")
        return root, action
    if code == "combined" and (o2 or econ):
        parts = []
        if o2:
            parts.append(f"O₂ averaged {o2[0]:.1f}% against a normal {o2[1]:.1f}%")
        if econ:
            parts.append(f"the economizer recovered {econ[0]:.2f} MMBtu/h against a normal {econ[1]:.2f}")
        stack = _stack_clause(r)
        if stack:
            parts.append(stack.removeprefix(", and "))
        root = (", ".join(parts[:-1]) + ", and " + parts[-1]) if len(parts) > 2 else " and ".join(parts)
        root = root[0].upper() + root[1:] + ". The losses overlapped, so they are valued once."
        action = (f"Check {o2_tag} and the economizer bypass first. Confirm each cause before "
                  "scheduling burner or economizer work.")
        return root, action
    if code == "unexplained" and gas and gas[1] > 0:
        root = (f"Gas use ran {100 * (gas[0] / gas[1] - 1):.1f}% above normal for the load "
                "while O₂, stack, economizer, condensate and blowdown readings stayed normal.")
        steam_tag = tag(tags, "steam_klb_h", "the steam flow meter")
        action = f"Check the calibration of {gas_tag} and {steam_tag}, and the operating log {window}."
        return root, action
    if code == "meter_bias":
        ref = (r.get("reference_gas_scfh") or {}).get("actual")
        actual = (r.get("gas_scfh") or {}).get("actual")
        if _ok(ref, actual) and ref > 0:
            diff = 100 * (actual / ref - 1)
            ref_tag = tag(tags, "reference_gas_scfh", "the check meter")
            root = f"{gas_tag} read {abs(diff):.1f}% {'higher' if diff > 0 else 'lower'} than {ref_tag}."
            root = root[0].upper() + root[1:]
            return root, "Reconcile the two meters and their standard-volume basis before counting any savings."
        return (f"Gas use rose with no change in firing rate, O₂, stack or heat recovery, which points to {gas_tag}.",
                f"Verify {gas_tag} calibration before counting any savings.")
    load = r.get("load_klb_h") or {}
    if code == "normal_load" and _ok(load.get("actual"), load.get("normal")):
        return (f"Steam load averaged {load['actual']:.1f} klb/h against {load['normal']:.1f} klb/h in the healthy "
                "period, and gas use stayed normal for that load.",
                "No action needed. This is a load change, not a loss.")
    if code == "unsupported_load" and _ok(load.get("actual"), load.get("low"), load.get("high")) \
            and load["low"] <= load["actual"] <= load["high"]:
        return (f"Steam load averaged {load['actual']:.1f} klb/h, inside the healthy range, but steam pressure or "
                "ambient temperature was outside what the healthy period covered, so gas use here could not be judged.",
                "Add a healthy period with these conditions to the configuration before valuing it.")
    if code == "unsupported_load" and _ok(load.get("actual"), load.get("low"), load.get("high")):
        return (f"Steam load averaged {load['actual']:.1f} klb/h, outside the {load['low']:.1f}–{load['high']:.1f} klb/h "
                "the healthy period covered, so gas use here could not be judged.",
                "Add a healthy period at this load to the configuration before valuing it.")
    # A lead: quote the readings that moved, at most two.
    labels = {"dry_o2_pct": ("O₂", "{:.1f}%"), "econ_recovery_mmbtu_h": ("economizer recovery", "{:.2f} MMBtu/h"),
              "makeup_fraction": ("makeup share", None), "blowdown_fraction": ("blowdown share", None)}
    moved = []
    for key, (label, form) in labels.items():
        p = _pair(r, key)
        if p:
            show = (lambda v: _pct(v)) if form is None else (lambda v, f=form: f.format(v))
            moved.append(f"{label} {show(p[0])} against a normal {show(p[1])}")
    if moved:
        root = "; ".join(moved[:2]) + ". No fuel impact could be established."
        return root[0].upper() + root[1:], "Check those instruments and the operating log before making changes."
    return ("The available readings do not establish a cause.",
            "Review the flagged period with operations before making changes.")

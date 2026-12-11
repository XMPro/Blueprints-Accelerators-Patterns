"""Offline HTML report and portable CSV/Parquet outputs."""
from __future__ import annotations

import html
import json
import math
from pathlib import Path
from typing import Any

import pandas as pd

from .capital import grounded_reason

LABELS = {
    "excess_air": "Excess air / stack loss",
    "economizer": "Reduced economizer heat recovery",
    "condensate": "Reduced hot condensate return",
    "blowdown": "Increased blowdown",
    "meter_bias": "Possible gas-meter bias",
    "normal_load": "Normal load change",
    "combined": "Overlapping opportunities",
    "unsupported_load": "Outside healthy baseline coverage",
}
COLORS = ("#226e9e", "#a55016", "#25774f", "#6e4594")


def fmt(value: Any, places: int = 1) -> str:
    try:
        num = float(value)
        if math.isfinite(num):
            return f"{num:,.{places}f}"
    except (TypeError, ValueError):
        pass
    return "Not estimated"


def esc(value: Any) -> str:
    if value is None or (isinstance(value, float) and not math.isfinite(value)):
        return "Not reported"
    if isinstance(value, (list, tuple)):
        value = "; ".join(str(piece) for piece in value)
    return html.escape(str(value), quote=True)


def _chart(data: pd.DataFrame, xkey: str, series: list[tuple[str, str]], title: str,
           xlabel: str, ylabel: str, number: int, *, scatter: bool = False) -> str:
    if xkey not in data:
        return ""
    series = [(key, name) for key, name in series if key in data]
    if not series:
        return ""
    working = data[[xkey] + [key for key, _ in series]].copy()
    if xkey == "timestamp":
        times = pd.to_datetime(working[xkey], utc=True, errors="coerce")
        working[xkey] = (times - times.min()).dt.total_seconds() / 3600
        origin = times.min()
        xlabel = xlabel + (f" since {origin:%Y-%m-%d %H:%M UTC}" if pd.notna(origin) else "")
    else:
        working[xkey] = pd.to_numeric(working[xkey], errors="coerce")
    # Limit report size; drop bins with excluded gaps instead of drawing across them.
    if len(working) > 1200:
        block = math.ceil(len(working) / 1200)
        groups = working.groupby(pd.RangeIndex(len(working)) // block)
        means = groups.mean(numeric_only=True)
        counts = groups.count()
        working = means.where(counts.eq(groups.size(), axis=0))
    width, height = 800, 258
    l, t, w, h = 85, 18, 682, 180
    x = pd.to_numeric(working[xkey], errors="coerce")
    ys = [pd.to_numeric(working[key], errors="coerce") for key, _ in series]
    all_y = pd.concat(ys).replace([float("inf"), -float("inf")], None).dropna().astype(float)
    finite_x = [v for v in x if math.isfinite(v)]
    if all_y.empty or not finite_x:
        return ""
    xmin, xmax = min(finite_x), max(finite_x)
    ymin, ymax = float(all_y.min()), float(all_y.max())
    dx, dy = xmax-xmin or 1, ymax-ymin or 1
    pieces = [f'<section><h3>{esc(title)}</h3><div class="legend">']
    for i, (_, label) in enumerate(series):
        pieces.append(f'<label><input type="checkbox" checked data-series="c{number}-{i}"><i aria-hidden="true" style="background:{COLORS[i % len(COLORS)]}"></i> {esc(label)}</label>')
    pieces.append(f'</div><svg viewBox="0 0 {width} {height}" role="img" aria-label="{esc(title)}">')
    for f in (0, .25, .5, .75, 1):
        yy = t + h*(1-f)
        xx = l+w*f
        pieces += [
            f'<path d="M{l},{yy} h{w}" stroke="#d7dee6" fill="none"/>',
            f'<text x="{l-8}" y="{yy+4}" text-anchor="end">{fmt(ymin+dy*f, 1)}</text>',
            f'<text x="{xx}" y="{t+h+23}" text-anchor="middle">{fmt(xmin+dx*f, 1)}</text>',
        ]
    pieces.append(f'<text x="{l+w/2}" y="{height-8}" text-anchor="middle">{esc(xlabel)}</text>')
    pieces.append(f'<text x="14" y="{t+h/2}" text-anchor="middle" transform="rotate(-90 14 {t+h/2})">{esc(ylabel)}</text>')
    for i, ((_, label), vals) in enumerate(zip(series, ys)):
        color = COLORS[i % len(COLORS)]
        pieces.append(f'<g id="c{number}-{i}" stroke="{color}" fill="{color}">')
        commands, new = [], True
        for a, b in zip(x, vals):
            if not (math.isfinite(a) and math.isfinite(b)):
                new = True
                continue
            px, py = l+w*(a-xmin)/dx, t+h*(1-(b-ymin)/dy)
            if scatter:
                pieces.append(f'<circle cx="{px:.2f}" cy="{py:.2f}" r="2" opacity=".55"><title>{esc(label)}: {fmt(b)} at {fmt(a)}</title></circle>')
            else:
                commands.append(f'{"M" if new else "L"}{px:.2f},{py:.2f}')
            new = False
        if not scatter:
            pieces.append(f'<path d="{" ".join(commands)}" fill="none" stroke-width="1.7"/>')
        pieces.append("</g>")
    pieces.append("</svg><p class='quiet'>Chart may show interval averages for readability. See interval results for the source resolution.</p></section>")
    return "".join(pieces)


# Plain-language summaries of the same hypotheses assessed by the audit.
MANAGER_GUIDANCE = {
    "excess_air": (
        "Too much air may be carrying useful heat up the stack.",
        "Check the O₂ analyzer and rule out air leaks. If excess air is confirmed, have a qualified burner technician tune the burner.",
    ),
    "economizer": (
        "The economizer transferred less heat into feedwater. Bypass or fouling could explain it.",
        "Check bypass position and temperature readings first. If recovery is still low, inspect and clean the economizer as needed.",
    ),
    "condensate": (
        "Less hot condensate returned, so colder makeup water took more steam to heat.",
        "Find where hot condensate stopped returning. Repair the fault or restore the return once water quality is verified.",
    ),
    "blowdown": (
        "More hot boiler water was discharged than during healthy operation. The reason for the increase is unconfirmed.",
        "Ask water treatment to check whether the extra blowdown was needed. If not, correct the meter or control issue within approved chemistry limits.",
    ),
    "meter_bias": (
        "Fuel measurements are suspect. The reported change may not be real.",
        "Have instrumentation reconcile the fuel readings and verify calibration before counting any savings.",
    ),
    "unexplained": (
        "Gas use rose at similar steam load, but the available readings do not identify why.",
        "Check the gas and steam meters and review operating logs for changes during this window.",
    ),
    "performance_lead": (
        "A loss-related reading changed, but the cause and fuel impact are not established.",
        "Verify the instruments and check the operating log before making changes.",
    ),
}


def _date_window(start: Any, end: Any, *, time: bool = True) -> str:
    a = pd.to_datetime(start, utc=True, errors="coerce")
    b = pd.to_datetime(end, utc=True, errors="coerce")
    if pd.isna(a) or pd.isna(b):
        return "Window not available"

    def label(dt, *, year: bool = False):
        return f"{dt:%b} {dt.day}" + (f", {dt.year}" if year else "")

    if a.date() == b.date():
        return (f"{label(a, year=True)}, {a:%H:%M} to {b:%H:%M} UTC"
                if time else label(a, year=True))
    return (f"{label(a, year=a.year != b.year)} to {label(b, year=True)}")


def _manager_issue(row: pd.Series, currency: str | None, detail_id: int) -> str:
    code = row.get("code")
    name = LABELS.get(code, "Other issue")
    root, action = MANAGER_GUIDANCE.get(code, (
        "The available readings do not establish a root cause.",
        "Review the flagged period with operations before making changes.",
    ))
    grounded = isinstance(row.get("root_cause"), str) and isinstance(row.get("action"), str)
    if grounded:
        root, action = row["root_cause"], row["action"]
    if code == "combined":
        evidence = row.get("evidence")
        both = isinstance(evidence, str) and "excess_air" in evidence and "economizer" in evidence
        if both:
            name = "Excess air and poor economizer recovery"
        if both and not grounded:
            root = "Two losses likely overlapped: extra air carried heat up the stack while the economizer recovered less heat."
            action = "Check the O₂ reading and economizer bypass first. Confirm each cause before scheduling burner or economizer work."
        elif not both:
            name = "Multiple losses at the same time"
        if not both and not grounded:
            root = "Several loss indicators changed together. Their separate fuel impacts are not established."
            action = "Check the affected systems together and confirm the individual causes before assigning savings."
    impact = "Not estimated"
    impact_label = "Annual impact"
    if row.get("status") == "quantified":
        annual_fuel, fuel = fmt(row.get("annual_fuel_mmbtu")), fmt(row.get("fuel_mmbtu"))
        if _money(currency, row.get("annual_cost")):
            impact = f"{_money(currency, row.get('annual_cost'))} / yr"
        elif annual_fuel != "Not estimated":
            impact = f"{annual_fuel} MMBtu / yr"
        elif _money(currency, row.get("cost")):
            impact = f"{_money(currency, row.get('cost'))} in period"
        elif fuel != "Not estimated":
            impact = f"{fuel} MMBtu in period"
    window = _date_window(row.get("start"), row.get("end"))
    a = pd.to_datetime(row.get("start"), utc=True, errors="coerce")
    b = pd.to_datetime(row.get("end"), utc=True, errors="coerce")
    exact = f"{a:%Y-%m-%d %H:%M} to {b:%Y-%m-%d %H:%M} UTC" if pd.notna(a) and pd.notna(b) else window
    return f"""<li class="issue">
<div><h3>{esc(name)}</h3><a class="detail-link" href="#evidence-{detail_id}">Evidence</a></div>
<div><span class="field">When</span><time title="{esc(exact)}">{esc(window)}</time></div>
<div><span class="field">Likely root cause</span>{esc(root)}</div>
<div><span class="field">Corrective action</span>{esc(action)}</div>
<div><span class="field">{impact_label}</span><span class="impact">{esc(impact)}</span></div></li>"""


def _money(currency: str | None, value: Any) -> str | None:
    text = fmt(value, 0)
    return f"{currency} {text}" if currency and text != "Not estimated" else None


def _capital_section(capital: dict | None, currency: str | None) -> str:
    head = ('<section class="action-plan capital" aria-labelledby="capital"><h2 id="capital">Capital improvements to consider</h2>')
    if not capital or not capital.get("reviewed"):
        return (head + "<p>No P&amp;IDs were reviewed. Provide the boiler's P&amp;IDs to screen for upgrades such as "
                "O₂ trim, an economizer, condensate return or blowdown heat recovery.</p></section>")
    source = capital.get("source")
    intro = "In priority order. " + (f"From a review of {esc(source)}. " if source else "From a review of the P&amp;IDs. ")
    intro += ("Upgrades tied to a loss this audit measured come first. Something missing from a drawing may still "
              "exist on site, so confirm each item first; each needs a feasibility study and cost estimate.")
    bullets = []
    first_for_loss: dict[tuple, int] = {}
    for item in capital.get("recommend", []):
        text = f"<strong>{esc(item['title'])}.</strong>"
        support = item.get("audit_support")
        window = (_date_window(support.get("start"), support.get("end"), time=False) if support else "")
        reason = grounded_reason(item.get("key", ""), support, f"from {window}" if window and " to " in window
                                 else (f"on {window}" if window else "in the audit period"))
        repeat = bool(support) and tuple(support.get("codes") or support["findings"]) in first_for_loss
        if (reason or item.get("why")) and not repeat:
            text += f" {esc(reason or item['why'])}"
        if support:
            what = " and ".join(support["findings"])
            loss_key = tuple(support.get("codes") or support["findings"])
            annual = _money(currency, support.get("annual_cost"))
            period = _money(currency, support.get("cost"))
            if loss_key in first_for_loss:
                text += (f" <em>Addresses the same {esc(what)} loss as item {first_for_loss[loss_key]}; "
                         "do not add the two.</em>")
            elif annual:
                text += f" <span class='capital-value'>Related {esc(what)} loss: {esc(annual)} a year.</span>"
            elif period:
                text += f" <span class='capital-value'>Related {esc(what)} loss: {esc(period)} in the period.</span>"
            elif support.get("fuel_mmbtu") is not None:
                text += f" <em>Related {esc(what)} loss: {fmt(support['fuel_mmbtu'])} MMBtu in the period.</em>"
            else:
                text += f" <em>This audit flagged a related {esc(what)} lead.</em>"
            first_for_loss.setdefault(loss_key, item.get("priority", len(bullets) + 1))
        if item.get("evidence"):
            text += f" <span class='quiet'>Drawings: {esc(item['evidence'])}</span>"
        bullets.append(f"<li>{text}</li>")
    body = (f"<ol class='capital-list'>{''.join(bullets)}</ol>" if bullets else
            "<p>The drawings already show every item on the checklist. No capital upgrade is suggested from the P&amp;ID review.</p>")
    extra = []
    if capital.get("present"):
        extra.append("Already on the drawings: " + ", ".join(esc(i["title"]) for i in capital["present"]) + ".")
    if capital.get("unclear"):
        extra.append("Could not tell from the drawings, check on site: " + ", ".join(esc(i["title"]) for i in capital["unclear"]) + ".")
    tail = "".join(f"<p class='quiet'>{line}</p>" for line in extra)
    return f"{head}<p class='quiet'>{intro}</p>{body}{tail}</section>"


def _manager_list(issues: list[str], meters: list[str]) -> str:
    if issues:
        issue_list = f"""<div class="issue-head" aria-hidden="true"><span>Issue</span><span>When</span>
<span>Likely root cause</span><span>Corrective action</span><span>Annual impact</span></div>
<ol class="issues">{''.join(issues)}</ol>"""
    else:
        issue_list = "<p>No opportunity was isolated. That does not rule out a loss.</p>"
    meter_list = (f"<h3 class='meter-heading'>Verify before counting savings</h3><ul class='issues meters'>{''.join(meters)}</ul>"
                  if meters else "")
    return f'<section class="action-plan" aria-labelledby="issues"><h2 id="issues">Issues to act on</h2>{issue_list}{meter_list}</section>'


def render_html(intervals: pd.DataFrame, findings: pd.DataFrame, summary: dict[str, Any],
                record: dict[str, Any]) -> str:
    # Report labels follow analyzer network boundary, keys, and coverage units.
    summary = dict(summary)
    aliases = {"excess_cost": "cost", "excess_co2_t": "co2_t",
               "start": "first_timestamp", "end": "last_timestamp"}
    for dst, src in aliases.items():
        summary.setdefault(dst, summary.get(src))
    if "coverage_pct" not in summary and summary.get("coverage_fraction") is not None:
        summary["coverage_pct"] = 100 * summary["coverage_fraction"]
    pairs = [
        ("Excess gas, standard ft³", "excess_gas_scf", "annual_gas_scf", 0),
        ("Excess energy, MMBtu HHV", "excess_fuel_mmbtu", "annual_fuel_mmbtu", 1),
        ("Excess fuel cost" + (f" ({esc(record['currency'])})" if record.get("currency") else ""), "excess_cost", "annual_cost", 0),
        ("Direct Scope 1 CO₂, metric tons", "excess_co2_t", "annual_co2_t", 1),
    ]
    cur = record.get("currency")
    hero_value = _money(cur, summary.get("annual_cost"))
    if hero_value:
        hero_label = "Excess fuel cost per year"
        hero_sub = (f"{_money(cur, summary.get('cost'))} in the observed period"
                    if _money(cur, summary.get("cost")) else "")
    else:
        hero_value = _money(cur, summary.get("cost"))
        hero_label, hero_sub = "Excess fuel cost in the observed period", "No annual figure: operating hours not supplied."
    hero = ""
    if hero_value:
        co2 = fmt(summary.get("annual_co2_t") if summary.get("annual_cost") is not None else summary.get("co2_t"), 1)
        co2_line = f" · {co2} metric tons of direct CO₂" if co2 != "Not estimated" else ""
        hero = (f"<div class='hero'><p class='hero-label'>{esc(hero_label)}</p>"
                f"<p class='hero-value'>{esc(hero_value)}</p>"
                f"<p class='hero-sub'>{esc(hero_sub)}{esc(co2_line)}</p></div>")
    headline = "<table><thead><tr><th scope='col'>Fuel gap</th><th scope='col'>Observed period</th><th scope='col'>Annual scenario</th></tr></thead><tbody>"
    for name, observed, annual, precision in pairs:
        css = " class='money'" if observed == "excess_cost" else ""
        headline += f"<tr{css}><th scope='row'>{name}</th><td>{fmt(summary.get(observed), precision)}</td><td>{fmt(summary.get(annual), precision)}</td></tr>"
    headline += "</tbody></table>"
    annual = (f"Annual scenario: {fmt(summary.get('annual_hours'), 0)} comparable operating hours. Not a forecast."
              if fmt(summary.get("annual_fuel_mmbtu")) != "Not estimated" else
              "Annual scenario not estimated. It requires a supported observed fuel gap and stated comparable operating hours.")
    gap_note = {
        "not_quantified": "A comparable observed fuel gap was not established.",
        "not_above_uncertainty": "The signed fuel gap is within the indicative uncertainty. It is not established savings.",
        "positive_signed_gap_not_all_recoverable": "The signed gap is positive. Only supported findings should be treated as potentially recoverable.",
        "negative_signed_gap": "Fuel used was below the estimated healthy benchmark. A negative gap is not reported as recoverable excess.",
    }.get(summary.get("gap_status"), "")
    score = [
        ("Usable matched-period coverage (%)", "coverage_pct"),
        ("Comparable hours", "comparable_hours"),
        ("All valid post-baseline fuel (MMBtu HHV)", "all_valid_observed_fuel_mmbtu"),
        ("Measured fuel over matched intervals (MMBtu HHV)", "observed_fuel_mmbtu"),
        ("Healthy expected fuel over matched intervals (MMBtu HHV)", "expected_fuel_mmbtu"),
        ("Steam-to-fuel efficiency, HHV (%)", "efficiency_hhv_pct"),
        ("Metered efficiency hours", "efficiency_hours"),
        ("Gross steam (thousand lb)", "steam_klb"),
        ("Net steam (thousand lb)", "net_steam_klb"),
        ("Quantified portion (MMBtu HHV)", "quantified_fuel_mmbtu"),
        ("Unexplained portion (MMBtu HHV)", "unexplained_fuel_mmbtu"),
        ("Fuel gap uncertainty, ± MMBtu (when supported)", "uncertainty_fuel_mmbtu"),
        ("Annual scenario uncertainty, ± MMBtu (when supported)", "annual_uncertainty_fuel_mmbtu"),
    ]
    metrics = "".join(f"<dt>{label}</dt><dd>{fmt(summary.get(key))}</dd>" for label, key in score)
    cards: list[str] = []
    issues: list[str] = []
    meters: list[str] = []
    if not findings.empty:
        grouped_cards: dict[str, list[str]] = {"quantified": [], "lead": [], "normal": [], "excluded": []}
        ordered = findings.copy()
        if "fuel_mmbtu" in findings:
            ordered = ordered.sort_values("fuel_mmbtu", ascending=False, na_position="last", kind="stable")
        event_charts = {
            "excess_air": ([("dry_o2_pct", "Dry flue gas O₂")], "Dry O₂ (%)"),
            "economizer": ([("econ_recovery_mmbtu_h", "Water-side heat pickup")], "MMBtu/h"),
            "condensate": ([("condensate_klb_h", "Condensate"), ("makeup_klb_h", "Makeup")], "Thousand lb/h"),
            "blowdown": ([("blowdown_klb_h", "Blowdown")], "Thousand lb/h"),
            "meter_bias": ([("gas_scfh", "Boiler gas meter"), ("reference_gas_scfh", "Reference meter")], "Standard ft³/h"),
            "normal_load": ([("steam_klb_h", "Gross steam")], "Thousand lb/h"),
        }
        plotted = 0
        timestamps = (pd.to_datetime(intervals["timestamp"], utc=True, errors="coerce")
                      if "timestamp" in intervals else None)
        for j, (_, row) in enumerate(ordered.iterrows(), 100):
            name = LABELS.get(row.get("code"), row.get("code", "Finding"))
            evidence = row.get("evidence")
            if any(k in row and pd.notna(row.get(k)) for k in ("fuel_mmbtu", "gas_scf", "cost", "co2_t")):
                value = (f"{fmt(row.get('gas_scf'),0)} scf · {fmt(row.get('fuel_mmbtu'))} MMBtu HHV · "
                         f"{fmt(row.get('cost'),0)} fuel cost · {fmt(row.get('co2_t'))} metric tons CO₂")
            else:
                value = "No savings estimate assigned."
            projected = ""
            if fmt(row.get("annual_fuel_mmbtu")) != "Not estimated":
                projected = (f"<p><strong>Standalone annual scenario:</strong> "
                             f"{fmt(row.get('annual_gas_scf'),0)} scf · "
                             f"{fmt(row.get('annual_fuel_mmbtu'))} MMBtu HHV · "
                             f"{fmt(row.get('annual_cost'),0)} fuel cost · "
                             f"{fmt(row.get('annual_co2_t'))} metric tons CO₂</p>")
            event_plot = ""
            code = row.get("code")
            if plotted < 12 and code in event_charts and timestamps is not None and row.get("start") is not None and row.get("end") is not None:
                ts = timestamps
                start = pd.to_datetime(row.get("start"), utc=True, errors="coerce")
                end = pd.to_datetime(row.get("end"), utc=True, errors="coerce")
                if pd.notna(start) and pd.notna(end) and end > start:
                    context = min((end-start) / 4, pd.Timedelta(hours=24))
                    event_df = intervals.loc[(ts >= start-context) & (ts < end+context)]
                    cols, ylabel = event_charts[code]
                    event_plot = _chart(event_df, "timestamp", cols, "Diagnostic trend around the event",
                                        "Hours", ylabel, j) if not event_df.empty else ""
                    plotted += bool(event_plot)
            bucket = row.get("status") if row.get("status") in grouped_cards else "lead"
            if bucket in ("quantified", "lead") and code not in ("normal_load", "unsupported_load", "meter_bias"):
                issues.append(_manager_issue(row, record.get("currency"), j))
            elif code == "meter_bias":
                meters.append(_manager_issue(row, record.get("currency"), j))
            uncertainty = fmt(row.get("uncertainty_fuel_mmbtu"))
            uncertainty_line = "" if uncertainty == "Not estimated" else f"<p>Indicative fuel uncertainty: ±{uncertainty} MMBtu HHV.</p>"
            mechanism = fmt(row.get("mechanism_fuel_mmbtu"))
            mechanism_line = "" if mechanism == "Not estimated" else (f"<p>Separate engineering check: {mechanism} MMBtu HHV. {esc(row.get('mechanism_method'))} Do not add to the measured fuel gap.</p>")
            grouped_cards[bucket].append(f"""<details class="card" id="evidence-{j}"><summary>{esc(name)} <span>{esc(row.get('status'))}</span></summary>
<p class="quiet">{esc(row.get('start'))} to {esc(row.get('end'))} · Confidence: {esc(row.get('confidence'))}</p>
<p><strong>Observed-period impact:</strong> {value}</p>{uncertainty_line}{projected}{mechanism_line}<p><strong>Evidence:</strong> {esc(evidence)}</p>
<p><strong>Other explanations:</strong> {esc(row.get('alternative', row.get('alternatives')))}</p>
<p><strong>Next verification step:</strong> {esc(row.get('next_check'))}</p>{event_plot}</details>""")
        labels = {"quantified": "Quantified opportunities", "lead": "Leads to verify",
                  "normal": "Normal changes", "excluded": "Excluded or insufficient evidence"}
        for key, entries in grouped_cards.items():
            if entries:
                cards.append(f"<details class='bucket'>"
                             f"<summary>{labels[key]} ({len(entries)})</summary>{''.join(entries)}</details>")
    plot_frame = intervals.copy()
    if "included" in plot_frame:
        for k in ("expected_fuel_mmbtu_h", "observed_fuel_mmbtu_h"):
            if k in plot_frame:
                plot_frame.loc[~plot_frame["included"].fillna(False).astype(bool), k] = float("nan")
    steam_basis = "net" if summary.get("steam_basis") == "net" else "gross"
    load_key = "net_steam_klb_h" if steam_basis == "net" else "steam_klb_h"
    chart_defs = [
        ("timestamp", [("observed_fuel_mmbtu_h","Actual"),("expected_fuel_mmbtu_h","Healthy model")], "Actual and healthy fuel use over time", "Hours", "MMBtu/h HHV", False),
        (load_key, [("observed_fuel_mmbtu_h","Actual"),("expected_fuel_mmbtu_h","Healthy model")], f"Fuel versus {steam_basis} steam load", "Steam, thousand lb/h", "MMBtu/h HHV", True),
        ("timestamp", [("econ_recovery_mmbtu_h","Water-side heat pickup")], "Economizer recovery", "Hours", "MMBtu/h", False),
        ("timestamp", [("stack_f","Stack"),("econ_gas_in_f","Economizer inlet gas")], "Flue gas temperatures", "Hours", "°F", False),
        ("timestamp", [("dry_o2_pct","Dry flue gas O₂")], "Flue gas oxygen", "Hours", "Dry O₂ (%)", False),
        ("timestamp", [("condensate_klb_h","Condensate"),("makeup_klb_h","Makeup"),("blowdown_klb_h","Blowdown")], "Steam system water flows", "Hours", "Thousand lb/h", False),
    ]
    charts = "".join(_chart(plot_frame, x, s, title, xl, yl, j, scatter=sc) for j, (x,s,title,xl,yl,sc) in enumerate(chart_defs))
    manager = _manager_list(issues, meters)
    capital = _capital_section(record.get("capital_improvements"), record.get("currency"))
    period = _date_window(summary.get("start"), summary.get("end"), time=False)
    return f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Boiler Energy Efficiency Audit</title>
<style>
*{{box-sizing:border-box}}
:root{{font-family:system-ui,sans-serif;color:#172a36;background:#f2f5f6;font-size:16px}}
body{{max-width:1170px;margin:auto;padding:1.1rem}}header,.action-plan,.appendix{{background:white;border:1px solid #dce5e8;border-radius:12px;padding:1.25rem;margin:0 0 1rem}}
.eyebrow{{color:#425b66;font-size:.8rem;font-weight:700;letter-spacing:.08em;text-transform:uppercase;margin:0 0 .4rem}}
h1{{font-size:clamp(1.6rem,4.5vw,2.25rem);margin:0 0 .32rem;line-height:1.12;letter-spacing:-.025em}}
h2{{font-size:1.35rem;margin:0 0 .78rem;line-height:1.2}}h3{{font-size:1rem;margin:0 0 .2rem;line-height:1.22}}
.period{{font-size:.9rem;color:#43545e;margin:0 0 .75rem}}
p{{line-height:1.45}}table{{width:100%;border-collapse:collapse;font-variant-numeric:tabular-nums;font-size:.91rem}}th,td{{padding:.37rem .52rem;border-bottom:1px solid #e3e9eb;text-align:left}}
thead th{{background:#eff4f6;color:#344e5a}}td,thead th:not(:first-child){{text-align:right}}tbody th{{font-weight:600}}tbody td{{font-weight:650}}
.quiet{{color:#435761;font-size:.86rem}}.caveat{{margin:.55rem 0 0}}
.issue-head,.issue{{display:grid;grid-template-columns:1.17fr .86fr 1.44fr 1.67fr .66fr;align-items:start;gap:1rem}}
.issue-head{{background:#173844;color:#fff;border-radius:6px 6px 0 0;padding:.58rem .65rem;font-size:.76rem;font-weight:700}}
.issues{{margin:0;padding:0;list-style:none}}.issue{{padding:.72rem .65rem;border-bottom:1px solid #e1e8ea;font-size:.87rem;line-height:1.37}}
.issue:nth-child(even){{background:#f6f9fa}}.meters .issue{{background:#f9f4e8;border-bottom:0;border-radius:6px}}.meter-heading{{margin:1rem 0 .45rem}}
.impact{{font-weight:700;font-variant-numeric:tabular-nums}}.field{{display:none}}.detail-link{{font-size:.76rem}}
a{{color:#176071;text-underline-offset:.13em}}summary{{cursor:pointer;font-weight:700}}summary span{{font-size:.84rem;color:#42556a;margin-left:.7rem}}
.hero{{background:#eaf4ef;border:1px solid #bfdccd;border-radius:10px;padding:.9rem 1.1rem;margin:0 0 1rem}}
.hero p{{margin:0}}.hero-label{{font-size:.95rem;font-weight:650;color:#1d4d37}}
.hero-value{{font-size:clamp(2.6rem,7vw,3.6rem);font-weight:750;line-height:1.08;color:#123a28;letter-spacing:-.02em}}
.hero-sub{{font-size:.95rem;color:#2f5a45}}
tr.money th,tr.money td{{background:#eaf4ef;font-size:1.05rem;font-weight:750;color:#123a28}}
.capital-value{{font-weight:700;color:#123a28;background:#eaf4ef;border-radius:4px;padding:0 .25rem}}
.capital-list{{margin:.2rem 0 .4rem;padding-left:1.5rem}}.capital-list li{{margin:.5rem 0;line-height:1.42;padding-left:.2rem}}
.capital-list li::marker{{font-weight:750;color:#173844}}
.bucket,.card{{border:1px solid #dce5e8;border-radius:6px;padding:.7rem;margin:.55rem 0}}
dl{{display:grid;grid-template-columns:2fr 1fr;gap:.3rem}}dd{{font-weight:650;margin:0 0 .3rem}}
svg{{width:100%;height:auto;font-size:14px}}.legend label{{display:inline-block;margin-right:1rem}}.legend i{{display:inline-block;width:.65rem;height:.65rem;margin-right:.2rem;border-radius:2px}}pre{{white-space:pre-wrap;overflow-wrap:anywhere}}
@media(max-width:760px){{
 body{{padding:.56rem}}header,.action-plan,.appendix{{padding:.84rem}}.issue-head{{display:none}}
 .issue,.issue:nth-child(even){{grid-template-columns:1fr auto;gap:.46rem .8rem;padding:.69rem 0;background:none}}
 .issue>div:first-child{{grid-column:1/-1;display:flex;align-items:baseline;justify-content:space-between;gap:.5rem}}
 .issue>div:nth-child(2){{grid-row:2}}.issue>div:nth-child(3),.issue>div:nth-child(4){{grid-column:1/-1}}
 .issue>div:last-child{{grid-row:2;grid-column:2;text-align:right}}.issue h3{{font-size:1.02rem}}
 .field{{display:block;font-size:.7rem;font-weight:750;color:#425b66}}.meters .issue{{padding:.75rem}}
 table{{font-size:.77rem}}th,td{{padding:.38rem .26rem}}
}}
@media print{{body{{background:#fff;padding:0}}header,.action-plan{{padding:.45rem;border:0}}.issue{{break-inside:avoid}}.appendix:not([open]),.detail-link{{display:none}}}}
</style></head><body><main><header>
<p class="eyebrow">Energy performance</p><h1>Boiler Energy Efficiency Audit</h1><p class="period">{esc(period)}</p>
{hero}{headline}<p class="quiet caveat">{esc(annual)} The fuel gap is not all recoverable.</p>
{f'<p class="quiet caveat"><strong>{esc(gap_note)}</strong></p>' if gap_note and summary.get('gap_status') != 'positive_signed_gap_not_all_recoverable' else ''}
</header>
{manager}
{capital}
<details class="appendix" id="engineering"><summary>Engineering appendix: evidence, charts and assumptions</summary>
<h2>Performance and coverage</h2><dl>{metrics}</dl>
<h2>Evidence by event</h2>{"".join(cards)}
<h2>Full-period trends</h2>{charts or "<p>No eligible trends to display.</p>"}
<h2>Method and assumptions</h2><p>{esc(summary.get('notes'))}</p>
<p>The efficiency calculation uses gross boiler steam and feedwater upstream of the economizer. Net delivery is shown separately when measured. The matched-load audit used {steam_basis} steam as the load basis. Do not add overlapping opportunities.</p>
<p>Audit period in the source record: {esc(summary.get('start'))} to {esc(summary.get('end'))}. This is read-only decision support. Verify findings with site personnel before changing equipment, controls, or chemistry.</p>
<details><summary>Run configuration</summary><pre>{esc(json.dumps(record, indent=2, default=str))}</pre></details></details></main>
<script>document.querySelectorAll('.detail-link').forEach(function(link){{link.addEventListener('click',function(){{
 var node=document.getElementById(link.hash.slice(1)); for(;node;node=node.parentElement){{if(node.tagName==='DETAILS')node.open=true;}}
 }});}});
document.querySelectorAll('input[data-series]').forEach(function(i){{i.addEventListener('change',function(){{document.getElementById(i.dataset.series).style.display=i.checked?'':'none';}});}});</script></body></html>"""


def write_outputs(out: Path, intervals: pd.DataFrame, findings: pd.DataFrame, summary: dict,
                  record: dict) -> None:
    out.mkdir(parents=True, exist_ok=True)
    findings.to_csv(out/"findings.csv", index=False)
    intervals.to_parquet(out/"interval_results.parquet", index=False)
    (out/"run_record.json").write_text(json.dumps({**record, "summary": summary}, indent=2, default=str)+"\n", encoding="utf-8")
    (out/"boiler_audit.html").write_text(render_html(intervals, findings, summary, record), encoding="utf-8")

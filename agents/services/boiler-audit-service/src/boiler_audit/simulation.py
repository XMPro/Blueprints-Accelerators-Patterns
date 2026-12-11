"""Seeded synthetic boiler case using pinned HistorianSim measurement primitives."""

from __future__ import annotations

import csv
from dataclasses import dataclass
from pathlib import Path
import json
from contextlib import ExitStack

import numpy as np
import pandas as pd

from ._historiansim.instrument import INSTRUMENT_CLASSES, apply_instrument
from ._historiansim.noise import first_order_filter, ou_noise
from ._historiansim.pathology import apply_spikes
from ._historiansim.swinging_door import compress, reconstruct

UPSTREAM_REV = "14e616c382a9db8026cbb4ab86bdd803d56ca72e"
DT = 10.0
HOUR = int(3600 / DT)
DAY = 24 * HOUR
HHV = 1026.0
PRICE = 4.0
CO2 = 53.06
START = pd.Timestamp("2025-01-06T00:00:00Z")
# Range and HistorianSim instrument class reflect the synthetic instruments,
# not a recommendation on plant instrument sizing.
TAGS = {
    "steam_klb_h": ("klb/h", "Gross saturated steam at boiler outlet", "flow", 0, 60),
    "net_steam_klb_h": ("klb/h", "Net saturated steam delivered to the plant header", "flow", 0, 55),
    "feedwater_klb_h": ("klb/h", "Feedwater entering economizer", "flow", 0, 65),
    "steam_psig": ("psig", "Saturated boiler outlet pressure, gauge", "pressure", 120, 180),
    "feedwater_f": ("degF", "Feedwater before the economizer, after deaeration", "temperature", 185, 250),
    "gas_scfh": ("scf/h", "Primary gas flow, 60 degF and 14.73 psia standard basis", "flow", 0, 65_000),
    "reference_gas_scfh": ("scf/h", "Independent dedicated fuel meter on the same standard basis", "flow", 0, 65_000),
    "dry_o2_pct": ("vol% dry", "Dry flue gas oxygen at stack sampling point", "analyzer", 0, 12),
    "co_ppm": ("ppm dry", "Uncorrected dry CO at stack sampling point", "analyzer", 0, 80),
    "firing_pct": ("%", "Firing demand, percent of nominal fuel flow", "calculated", 0, 110),
    "stack_f": ("degF", "Flue gas temperature after economizer", "temperature", 235, 600),
    "econ_gas_in_f": ("degF", "Flue gas temperature entering economizer", "temperature", 380, 700),
    "econ_water_out_f": ("degF", "Feedwater temperature leaving economizer", "temperature", 210, 310),
    "condensate_klb_h": ("klb/h", "Hot condensate flow to deaerator", "flow", 0, 40),
    "condensate_f": ("degF", "Hot condensate temperature entering deaerator", "temperature_slow", 125, 230),
    "makeup_klb_h": ("klb/h", "Treated makeup flow to deaerator", "flow", 0, 45),
    "makeup_f": ("degF", "Treated makeup temperature to deaerator", "temperature_slow", 37, 103),
    "deaerator_steam_klb_h": ("klb/h", "Internal steam from boiler header to deaerator", "flow", 0, 12),
    "blowdown_klb_h": ("klb/h", "Continuous boiler blowdown to drain", "flow", 0, 7),
    "ambient_f": ("degF", "Outdoor air temperature near combustion air intake", "temperature_slow", 25, 110),
}

@dataclass(frozen=True)
class Event:
    code: str
    start: int
    stop: int
    magnitude: float
    details: str

CASES = (
    ("excess_air", 19, 24, .19, "Fuel/air ratio shifted toward more air"),
    ("economizer", 29, 34, .56, "Economizer gas-to-water heat transfer degraded"),
    ("condensate", 39, 44, .27, "Hot condensate replaced by treated makeup"),
    ("blowdown", 49, 54, .064, "Continuous blowdown increased"),
    ("normal_load", 59, 64, 5.8, "Legitimate reduction in plant steam demand"),
    ("meter_bias", 69, 74, .085, "Primary fuel meter became positively biased"),
    ("combined", 79, 85, 1.0, "Excess air and economizer degradation overlap"),
)

PFD = """<svg xmlns="http://www.w3.org/2000/svg" width="1050" height="520" viewBox="0 0 1050 520" role="img" aria-labelledby="ttl">
<title id="ttl">Conceptual simulated natural gas boiler flow diagram</title>
<defs><marker id="a" orient="auto" markerWidth="9" markerHeight="9" refX="8" refY="4.5"><path d="M0 0L9 4.5L0 9z" fill="#155e75"/></marker></defs>
<rect width="1050" height="520" fill="#f4f8fb"/>
<g fill="#132e45" font-family="sans-serif"><text x="34" y="42" font-size="25" font-weight="bold">B-101 • Simulated boiler steam system</text><text x="34" y="65" font-size="13">Conceptual process flow. Synthetic teaching model, not for construction or operation.</text></g>
<g fill="#fff" stroke="#155e75" stroke-width="2"><rect x="195" y="190" width="145" height="80" rx="6"/><rect x="440" y="190" width="150" height="80" rx="6"/><rect x="700" y="190" width="140" height="80" rx="6"/></g>
<g fill="#132e45" font-family="sans-serif" text-anchor="middle" font-size="17"><text x="267" y="235">Deaerator</text><text x="515" y="235">Economizer</text><text x="770" y="235">B-101 boiler</text></g>
<g stroke="#155e75" stroke-width="2" fill="none" marker-end="url(#a)"><path d="M36 207H195"/><path d="M36 255H195"/><path d="M340 230H440"/><path d="M590 230H700"/><path d="M770 190V110H995"/><path d="M840 250H995"/><path d="M755 270V352H515V270"/><path d="M486 270V400H353"/><path d="M770 110H265V190"/><path d="M997 200H840"/></g>
<g fill="#132e45" font-family="sans-serif" font-size="13"><text x="40" y="199">Hot condensate</text><text x="40" y="247">Treated makeup</text><text x="340" y="221">Feedwater in</text><text x="599" y="221">Feedwater out</text><text x="844" y="101">Net steam to plant</text><text x="489" y="101">Internal deaerator steam</text><text x="854" y="242">Continuous blowdown</text><text x="857" y="191">Natural gas + air</text><text x="561" y="343">Hot flue gas to economizer</text><text x="355" y="391">Stack T / dry O₂ / CO</text></g>
<g fill="#132e45" font-family="sans-serif" font-size="13"><text x="34" y="461">Metered points are listed by exact historian tag in tags.csv. Steam energy and fuel are evaluated on separate</text><text x="34" y="482">boiler + economizer and net-delivery boundaries. Linework omits safeguards, details and control hardware.</text></g>
</svg>"""

def _events(seed: int, days: int) -> list[Event]:
    rng = np.random.default_rng(np.random.SeedSequence([seed, 9417]))
    events = []
    for code, first, last, nominal, description in CASES:
        # Repeatable severity and onset jitter. Longer spacing keeps truth disjoint.
        shift = rng.uniform(-.65, .65)
        start = round((first + shift) * days / 90 * DAY)
        stop = round((last + shift) * days / 90 * DAY)
        events.append(Event(code, start, stop, nominal * rng.uniform(.90, 1.10), description))
    return events

def _drivers(seed: int, n: int) -> dict[str, np.ndarray]:
    rng = np.random.default_rng(np.random.SeedSequence([seed, 813]))
    t = np.arange(n, dtype=float) / HOUR
    h = 2 * np.pi * t / 24
    ambient = 67 + 11 * np.sin(h - 1.6) + 6 * np.sin(h / 9) + ou_noise(n, .90, 2800., DT, rng)
    demand = 32.6 + 6.2*np.sin(h - .55) + 2.8*np.sin(h / 4.3) + 1.3*np.cos(2*h)
    demand += ou_noise(n, .85, 1600., DT, rng)
    return {"ambient": ambient, "demand": np.clip(demand, 23., 43.)}

def _profile(n: int, event: Event) -> np.ndarray:
    """Finite ramp inside the labeled window; zero outside."""
    a = np.zeros(n)
    length = event.stop - event.start
    ramp = max(1, min(5 * HOUR, length // 6))
    i = np.arange(length)
    a[event.start:event.stop] = event.magnitude * np.minimum(1., np.minimum(i / ramp, (length - 1 - i) / ramp))
    return a

def _physics(drivers: dict[str, np.ndarray], events: list[Event]) -> tuple[dict[str, np.ndarray], np.ndarray]:
    """Quasi-steady boiler, with lagged operating trajectories and exact balances."""
    ambient = drivers["ambient"]
    demand = drivers["demand"].copy()
    n = len(demand)
    excess = np.zeros(n)
    econ_bad = np.zeros(n)
    return_bad = np.zeros(n)
    blow_bad = np.zeros(n)
    for event in events:
        if event.code == "meter_bias":
            continue
        p = _profile(n, event)
        if event.code == "normal_load":
            demand -= p
        elif event.code == "excess_air":
            excess += p
        elif event.code == "economizer":
            econ_bad += p
        elif event.code == "condensate":
            return_bad += p
        elif event.code == "blowdown":
            blow_bad += p
        elif event.code == "combined":
            excess += .16 * p
            econ_bad += .49 * p

    # Gross throughput follows demand plus steam withdrawn for deaeration.
    # Demand is already slowly varying; the header response gives a small gauge-pressure deviation.
    net = first_order_filter(demand, 85., DT)
    lagged = first_order_filter(net, 330., DT)
    pressure = 150. + 1.9 * (lagged - net)
    hf = 338. + .42 * (pressure - 150.)
    hs = 1195. + .095 * (pressure - 150.)
    da_t = 225. + .15 * (ambient - 67.)
    feed_h = (da_t - 32.) * 1.003
    makeup_t = 65. + .32 * (ambient - 67.)
    ret_t = 190. + .18 * (ambient - 67.)
    ret = net * np.clip(.70 - return_bad + .02 * (net - 32.) / 12., .21, .78)
    blow_frac = .034 + blow_bad  # fraction of gross steam
    # DA mass: feed = return + makeup + DA steam. Enthalpy then solves
    # DA steam while accounting for its effect on the boiler's blowdown flow.
    vent_eq = .18  # MMBtu/h standing/vent heat sink in the DA boundary
    h_makeup = makeup_t - 32.
    h_return = ret_t - 32.
    da_steam = ((1. + blow_frac)*net*(feed_h - h_makeup) - ret*(h_return - h_makeup) + 1000 * vent_eq) / (
        (hs - feed_h) - blow_frac*(feed_h - h_makeup))
    gross = net + da_steam
    blow = blow_frac * gross
    fw = gross + blow
    makeup = net + blow - ret
    useful = gross * (hs - feed_h) + blow * (hf - feed_h)  # kBtu/h
    # CH4-like dry stoichiometry: O2 = 2*(lambda - 1)/(9.52*lambda-1).
    # The fuel heat value is separately stated; this is a simplified composition surrogate.
    lam = 1.14 + .055 * np.clip((37. - gross) / 15., -.4, 1.) + excess
    o2 = 100. * 2. * (lam - 1.) / (9.52 * lam - 1.)
    dry_mass_per_scf = .0423 * (17.24 * lam + 1. - 2.247)
    dry_cp, water_per_scf, vapor_cp = .255, .0423 * 2.247, .457
    gas_capacity = dry_mass_per_scf * dry_cp + water_per_scf * vapor_cp
    econ_in = 479. + 3.0 * gross + .18 * (ambient - 67.) + 70. * excess
    effectiveness = (1. - np.exp(-.83 * (34. / gross)**.36)) * (1. - econ_bad)
    stack = econ_in - effectiveness * (econ_in - da_t)
    # Latent reference includes fuel-derived water on the HHV basis.
    # Fixed per-boiler casing losses do not scale with throughput.
    stack_loss_per_scf = gas_capacity * (stack - ambient) + 1055. * water_per_scf
    casing = 465. + 2.8 * (67. - ambient)
    fuel_scfh = 1000. * (useful + casing) / (HHV - stack_loss_per_scf)
    econ_q = fuel_scfh * gas_capacity * (econ_in - stack)
    econ_out = da_t + econ_q / (1000. * fw * 1.008)
    balance = fuel_scfh * HHV - 1000. * (useful + casing) - fuel_scfh * stack_loss_per_scf
    values = {
        "steam_klb_h": gross, "net_steam_klb_h": net, "steam_psig": pressure,
        "feedwater_f": da_t, "feedwater_klb_h": fw, "gas_scfh": fuel_scfh,
        "reference_gas_scfh": fuel_scfh, "dry_o2_pct": o2,
        "co_ppm": 17. + .25 * (gross - 34.) - 3. * excess,
        "firing_pct": fuel_scfh / 650., "stack_f": stack, "econ_gas_in_f": econ_in,
        "econ_water_out_f": econ_out, "condensate_klb_h": ret, "condensate_f": ret_t,
        "makeup_klb_h": makeup, "makeup_f": makeup_t, "deaerator_steam_klb_h": da_steam,
        "blowdown_klb_h": blow, "ambient_f": ambient,
    }
    return values, balance

def generate(out: Path, seed: int = 7, days: int = 90) -> dict:
    """Write tag-aligned analyst files and distinct scoring artifacts.

    If the requested output path already exists, generated names are replaced.
    Use a separate run directory for every seed or rerun.
    """
    if isinstance(days, bool) or not isinstance(days, int) or not 2 <= days <= 180:
        raise ValueError("Simulation duration must be an integer between 2 and 180 days.")
    if isinstance(seed, bool) or not isinstance(seed, int) or seed < 0:
        raise ValueError("The simulation seed must be a nonnegative integer.")
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    truth = out / "truth"
    truth.mkdir(exist_ok=True)
    n = days * DAY
    baseline_days = 14 if days >= 90 else 14. * days / 90.
    stride = int(60 / DT)
    ts = pd.date_range(START, periods=n, freq=f"{int(DT)}s")
    seconds = np.arange(n, dtype=float) * DT
    sid = np.arange(0, n, stride)
    minute_ts = ts[sid]
    events = _events(seed, days)
    drivers = _drivers(seed, n)
    values, balance = _physics(drivers, events)
    # Preserve actual operations including the scheduled benign load drop; remove
    # only physical problems for the healthy replay. A meter fault changes only
    # the historian's reading, never either physical run.
    normal_ops = [e for e in events if e.code == "normal_load"]
    twin, twin_balance = _physics(drivers, normal_ops)
    if max(np.max(np.abs(balance)), np.max(np.abs(twin_balance))) > 1e-5:
        raise ArithmeticError("Physical fuel balance did not close before applying instrumentation.")
    gas_actual = values["gas_scfh"].copy()
    gas_twin = twin["gas_scfh"]
    del twin
    meter_event = next(e for e in events if e.code == "meter_bias")
    values["gas_scfh"] = gas_actual * (1. + _profile(n, meter_event))
    # One replicated controls node dropout stamped as BAD, outside the healthy
    # learning interval. The irregular export retains quality transition edges.
    gap_start = round(days * .414 * DAY)
    gap_stop = min(n, gap_start + max(3 * stride, round(.006 * n)))
    gap_tags = {"steam_klb_h", "steam_psig", "feedwater_klb_h"}
    wide = {"timestamp": minute_ts, "baseline": (sid < baseline_days * DAY).astype("int8")}
    rngs = np.random.SeedSequence([seed, 77]).spawn(len(TAGS))
    try:
        import pyarrow as pa
        import pyarrow.parquet as pq
    except ImportError:
        pa = pq = None

    path = out / ("historian_events.parquet" if pa else "historian_events.csv.gz")
    with ExitStack() as stack:
        writer = None
        csv_native = None
        if pa:
            schema = pa.schema([("timestamp", pa.timestamp("ns", tz="UTC")), ("tag", pa.string()),
                                ("value", pa.float32()), ("quality", pa.int8())])
            writer = stack.enter_context(pq.ParquetWriter(path, schema, compression="zstd"))
        else:
            import gzip
            csv_native = stack.enter_context(gzip.open(path, "wt", encoding="utf-8"))
        for tag, tag_seed in zip(TAGS, rngs):
            unit, description, instrument, lo, hi = TAGS[tag]
            rng = np.random.default_rng(tag_seed)
            model = INSTRUMENT_CLASSES[instrument]
            measured = apply_instrument(values[tag], model, (lo, hi), DT, rng)
            if tag not in {"gas_scfh", "reference_gas_scfh", "dry_o2_pct"}:
                measured = apply_spikes(measured, (lo, hi), model.spike_per_day, DT, rng, magnitude=.025)
            measured = np.clip(measured, lo, hi)
            quality = np.zeros(n, dtype=np.int8)
            if tag in gap_tags:
                quality[gap_start:gap_stop] = 2
            # The dry analyzer's synthetic DCS signal updates every five
            # minutes. Retain transitions, and reconstruct as a step.
            if model.sample_s > DT:
                edges = np.flatnonzero((np.diff(measured) != 0) | (np.diff(quality) != 0))
                keep = np.unique(np.r_[0, edges, edges + 1, n - 1])
                read = measured[keep[np.searchsorted(keep, sid, side="right") - 1]]
            else:
                keep = compress(seconds, measured, quality, model.deadband, (lo, hi))
                read = reconstruct(seconds[keep], measured[keep], seconds[sid])
            read[quality[sid] != 0] = np.nan
            wide[tag] = read.astype("float32")
            frame = pd.DataFrame({"timestamp": ts[keep], "tag": tag, "value": measured[keep].astype("float32"), "quality": quality[keep]})
            if writer:
                writer.write_table(pa.Table.from_pandas(frame, schema=schema, preserve_index=False))
            else:
                frame.to_csv(csv_native, index=False, header=tag == next(iter(TAGS)), float_format="%.6g")
    frame = pd.DataFrame(wide)
    frame.to_csv(out / "historian.csv", index=False, float_format="%.7g")
    if pa:
        frame.to_parquet(out / "historian_60s.parquet", compression="zstd", index=False)

    with (out / "tags.csv").open("w", encoding="utf-8", newline="") as stream:
        tagwriter = csv.writer(stream)
        tagwriter.writerow(["tag", "description", "units", "instrument_class", "min", "max", "native_update_seconds"])
        tagwriter.writerow(["baseline", "Provided healthy baseline membership", "0/1", "label", 0, 1, 60])
        for tag, (unit, description, instrument, lo, hi) in TAGS.items():
            tagwriter.writerow([tag, description, unit, instrument, lo, hi, max(DT, INSTRUMENT_CLASSES[instrument].sample_s)])
    (out / "PFD.svg").write_text(PFD, encoding="utf-8")
    config = {
        "hhv_btu_scf": HHV, "price_per_mmbtu": PRICE, "co2_kg_per_mmbtu": CO2,
        "currency": "USD", "annual_hours": 6000,
    }
    (out / "audit_config.json").write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")
    meta = {
        "model": "B-101 fictional natural-gas water-tube boiler plus economizer and deaerator",
        "seed": seed, "days": days, "baseline_days": baseline_days, "native_scan_seconds": DT,
        "first_timestamp": START.isoformat(), "gas_standard_basis": "60 degF and 14.73 psia",
        "upstream_historiansim_commit": UPSTREAM_REV, "sources": ["simulated; no plant data"],
        "steam_basis": "dry saturated steam", "irregular_export": path.name,
    }
    (out / "dataset.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")

    delta = gas_actual - gas_twin
    truth_rows = []
    for ix, event in enumerate(events, 1):
        start, stop = event.start, event.stop
        vol = float(delta[start:stop].sum()) / HOUR
        energy = vol * HHV / 1e6
        record = {
            "event_id": f"EP-{ix:03d}", "start": ts[start], "end": ts[stop],
            "root": event.code, "fuel_mmbtu": energy, "fuel_scf": vol,
            "cost_usd": energy * PRICE, "co2_metric_t": energy * CO2 / 1000.,
            "evidence": event.details,
        }
        if event.code == "combined":
            ba, _ = _physics(drivers, normal_ops + [Event("excess_air", start, stop, event.magnitude * .16, "")])
            single_air = float(np.sum(ba["gas_scfh"][start:stop] - gas_twin[start:stop])) / HOUR * HHV / 1e6
            del ba
            ea, _ = _physics(drivers, normal_ops + [Event("economizer", start, stop, event.magnitude * .49, "")])
            single_econ = float(np.sum(ea["gas_scfh"][start:stop] - gas_twin[start:stop])) / HOUR * HHV / 1e6
            del ea
            record.update(standalone_air_mmbtu=single_air, standalone_economizer_mmbtu=single_econ,
                          interaction_mmbtu=energy - single_air - single_econ)
        truth_rows.append(record)
    pd.DataFrame(truth_rows).to_csv(truth / "events.csv", index=False, float_format="%.9g")
    by_min = pd.DataFrame({
        "timestamp": minute_ts,
        "physical_gas_scfh": gas_actual.reshape(-1, stride).mean(axis=1),
        "paired_healthy_gas_scfh": gas_twin.reshape(-1, stride).mean(axis=1),
        "excess_mmbtu_per_interval": delta.reshape(-1, stride).sum(axis=1) / HOUR * HHV / 1e6,
        "max_abs_fuel_balance_residual_btu_h": np.abs(balance).reshape(-1, stride).max(axis=1),
    })
    by_min.to_csv(truth / "interval_truth.csv.gz", compression="gzip", index=False, float_format="%.9g")
    return meta

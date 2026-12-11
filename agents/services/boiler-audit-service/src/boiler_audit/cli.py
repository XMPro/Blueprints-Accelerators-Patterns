"""Command line for the Boiler Energy Efficiency Audit Skill."""
from __future__ import annotations

import argparse
import hashlib
from importlib import metadata
import json
import math
from pathlib import Path
from typing import Any

import pandas as pd

from .report import fmt, write_outputs

CANONICAL = {
    "timestamp", "baseline", "steam_klb_h", "net_steam_klb_h", "steam_psig",
    "feedwater_f", "feedwater_psig", "steam_f", "feedwater_klb_h", "gas_scfh", "dry_o2_pct", "co_ppm", "firing_pct",
    "stack_f", "econ_gas_in_f", "econ_water_out_f", "condensate_klb_h", "condensate_f",
    "makeup_klb_h", "makeup_f", "deaerator_steam_klb_h", "blowdown_klb_h", "ambient_f",
    "reference_gas_scfh",
}
# Standard gas volume must be declared on the same basis as the heating value.
CANONICAL_UNITS = {
    "baseline": "1/0", "steam_klb_h": "klb/h", "net_steam_klb_h": "klb/h",
    "steam_psig": "psig", "steam_f": "degF", "feedwater_f": "degF",
    "feedwater_psig": "psig", "feedwater_klb_h": "klb/h",
    "gas_scfh": "scf/h", "reference_gas_scfh": "scf/h", "dry_o2_pct": "percent dry",
    "co_ppm": "ppm", "firing_pct": "percent", "stack_f": "degF", "econ_gas_in_f": "degF",
    "econ_water_out_f": "degF", "condensate_klb_h": "klb/h", "condensate_f": "degF",
    "makeup_klb_h": "klb/h", "makeup_f": "degF", "deaerator_steam_klb_h": "klb/h",
    "blowdown_klb_h": "klb/h", "ambient_f": "degF",
}


def _time(values: pd.Series, timezone: str | None) -> pd.Series:
    def utc_value(raw: Any) -> pd.Timestamp:
        if pd.isna(raw):
            raise ValueError("Missing timestamp.")
        if not isinstance(raw, (str, pd.Timestamp)) and isinstance(raw, (int, float)):
            raise ValueError("Numeric timestamps are not supported; export timestamp text.")
        value = pd.Timestamp(raw)
        if value.tzinfo is None:
            if not timezone:
                raise ValueError("Timezone-naive timestamps require config input_timezone, for example America/Chicago.")
            value = value.tz_localize(timezone, ambiguous="raise", nonexistent="raise")
        return value.tz_convert("UTC")

    # For clearly offset-qualified feeds, use the vectorized fast path.
    if isinstance(values.dtype, pd.DatetimeTZDtype):
        return values.dt.tz_convert("UTC")
    if values.dtype == "object" and values.map(lambda x: isinstance(x, str)).all():
        if values.str.contains(r"(?:Z|[+-]\d{2}:?\d{2})$", case=False, regex=True).all():
            return pd.to_datetime(values, utc=True, format="mixed", errors="raise")
    return pd.Series(pd.to_datetime(values.map(utc_value), utc=True), index=values.index)


def _mapping(config: dict, *, long: bool) -> dict:
    mapping = config.get("tag_map", {})
    if not isinstance(mapping, dict) or (long and not mapping):
        raise ValueError("Long historian input requires an explicit tag_map object.")
    for target, entry in mapping.items():
        if target not in CANONICAL or target == "timestamp" or not isinstance(entry, dict):
            raise ValueError(f"Invalid target or mapping for {target!r}.")
        if not isinstance(entry.get("source"), str) or not entry["source"].strip():
            raise ValueError(f"Mapping for {target!r} requires source.")
        if not isinstance(entry.get("source_unit"), str) or not entry["source_unit"].strip():
            raise ValueError(f"Mapping for {target!r} requires source_unit.")
        if entry["source_unit"] != CANONICAL_UNITS[target] and not ("scale" in entry or "offset" in entry):
            raise ValueError(f"{target}: noncanonical units need an explicit scale or offset.")
    names = [row["source"] for row in mapping.values()]
    if len(set(names)) != len(names):
        raise ValueError("Do not map a single source signal to two different measurement roles.")
    return mapping


def _convert(series: pd.Series, spec: dict, target: str) -> pd.Series:
    scale = float(spec.get("scale", 1))
    offset = float(spec.get("offset", 0))
    if not (math.isfinite(scale) and math.isfinite(offset)) or scale == 0:
        raise ValueError(f"Invalid explicit unit conversion for {target}.")
    value = pd.to_numeric(series, errors="coerce")
    if (series.notna() & value.isna()).any():
        raise ValueError(f"Non-numeric measurements in {target}; clean input or export bad values as null.")
    return value * scale + offset


def read_input(source: Path, config: dict) -> pd.DataFrame:
    if source.suffix.lower() == ".csv":
        raw = pd.read_csv(source)
    elif source.suffix.lower() in {".parquet", ".pq"}:
        raw = pd.read_parquet(source)
    else:
        raise ValueError("Input must be CSV or Parquet.")
    if raw.empty:
        raise ValueError("The historian export is empty.")
    timestamp_column = config.get("timestamp_column", "timestamp")
    if timestamp_column not in raw:
        raise ValueError("Timestamp column is missing; set timestamp_column if it has another name.")
    if config.get("input_format") not in {None, "wide", "long"}:
        raise ValueError("input_format must be wide or long.")
    long = config.get("input_format") == "long" or (
        config.get("input_format") is None and {"tag", "value"}.issubset(raw)
    )
    mapping = _mapping(config, long=long)
    tz = config.get("input_timezone")
    stamps = _time(raw[timestamp_column], tz)
    if long:
        tag_column = config.get("tag_column", "tag")
        value_column = config.get("value_column", "value")
        quality_column = config.get("quality_column", "quality" if "quality" in raw else None)
        if tag_column not in raw or value_column not in raw:
            raise ValueError("Long data must identify the tag and value columns.")
        sub = pd.DataFrame({"timestamp": stamps, "source": raw[tag_column].astype(str), "value": raw[value_column]})
        sub = sub[sub["source"].isin([entry["source"] for entry in mapping.values()])].copy()
        if sub.empty:
            raise ValueError("None of the explicitly mapped tags appeared in the export.")
        sub = sub.sort_values("timestamp", kind="stable")
        # Preserve bad-quality events as null. Never replace a bad last value with an earlier good one.
        if quality_column:
            if quality_column not in raw:
                raise ValueError("The configured quality column is missing.")
            good = config.get("good_quality")
            if not isinstance(good, list) or not good:
                raise ValueError("Long input with quality requires an explicit good_quality list.")
            sub.loc[~raw.loc[sub.index, quality_column].isin(good), "value"] = None
        minutes = config.get("grid_minutes")
        if not isinstance(minutes, int) or isinstance(minutes, bool) or not 1 <= minutes <= 60:
            raise ValueError("Long input requires a grid_minutes integer between 1 and 60.")
        sub["timestamp"] = sub["timestamp"].dt.floor(f"{minutes}min")
        # Only the latest observation within each grid bucket. No interpolation or backfilling.
        sub = sub.drop_duplicates(["timestamp", "source"], keep="last")
        pivot = sub.pivot(index="timestamp", columns="source", values="value")
        grid = pd.date_range(pivot.index.min(), pivot.index.max(), freq=f"{minutes}min")
        if len(grid) > 1_000_000:
            raise ValueError("Long export would produce over one million rows; narrow the period.")
        pivot = pivot.reindex(grid)
        result = pd.DataFrame({"timestamp": grid})
        for target, spec in mapping.items():
            if spec["source"] not in pivot:
                raise ValueError(f"Mapped source {spec['source']!r} for {target!r} did not appear.")
            result[target] = _convert(pivot[spec["source"]], spec, target).to_numpy()
    else:
        result = pd.DataFrame({"timestamp": stamps})
        for target in CANONICAL_UNITS:
            spec = mapping.get(target)
            if spec and spec["source"] not in raw:
                raise ValueError(f"Mapped source {spec['source']!r} for {target!r} is missing.")
            if spec:
                result[target] = _convert(raw[spec["source"]], spec, target)
            elif target in raw:
                result[target] = _convert(raw[target], {}, target)
        if len(result.columns) == 1:
            raise ValueError("No canonical tags were found. Supply a reviewed tag_map.")
        for quality in ("quality", "data_quality_good"):
            if quality in raw:
                result[quality] = raw[quality]
        quality_column = config.get("quality_column")
        if quality_column is not None:
            if quality_column not in raw:
                raise ValueError("The configured quality column is missing.")
            good = config.get("good_quality")
            if not isinstance(good, list) or not good:
                raise ValueError("Explicit wide quality_column requires a nonempty good_quality list.")
            result["quality"] = raw[quality_column].isin(good)
            # Any second, independent wide quality flag still applies upstream. Do not
            # override it unless it is the very field being decoded.
            if quality_column == "data_quality_good":
                result["data_quality_good"] = result["quality"]
    period = config.get("baseline_utc")
    if period is not None:
        if "baseline" in result:
            raise ValueError("Choose either a baseline signal or baseline_utc; do not provide both.")
        if not isinstance(period, list) or len(period) != 2:
            raise ValueError("baseline_utc must be [start, end] with explicit offsets, end exclusive.")
        start, end = _time(pd.Series(period), None)
        if end <= start:
            raise ValueError("Baseline end must be later than start.")
        result["baseline"] = ((result.timestamp >= start) & (result.timestamp < end)).astype(int)
    if result.timestamp.isna().any() or result.timestamp.duplicated().any():
        raise ValueError("Observed timestamps must be nonmissing and unique after alignment.")
    if "baseline" in result and not result["baseline"].dropna().isin([0, 1]).all():
        raise ValueError("The baseline signal must contain only 1, 0, or null.")
    return result.sort_values("timestamp").reset_index(drop=True)


def _config(path: Path | None, annual_hours: float | None, price: float | None, hhv: float | None) -> dict:
    config = json.loads(path.read_text(encoding="utf-8")) if path else {}
    if not isinstance(config, dict):
        raise ValueError("The JSON configuration must be an object.")
    for key, override, lo, hi in [
        ("annual_hours", annual_hours, 0, 8784),
        ("price_per_mmbtu", price, 0, float("inf")),
        ("hhv_btu_scf", hhv, 0, float("inf")),
        ("co2_kg_per_mmbtu", None, 0, float("inf")),
    ]:
        val = override if override is not None else config.get(key)
        if val is not None:
            val = float(val)
            if not math.isfinite(val) or not (lo <= val <= hi) or (key != "price_per_mmbtu" and val == 0):
                raise ValueError(f"Invalid {key}; check units and ranges.")
            config[key] = val
    return config


def _version() -> str:
    for project in ("boiler-energy-efficiency-audit", "boiler-audit"):
        try:
            return metadata.version(project)
        except metadata.PackageNotFoundError:
            pass
    from . import __version__
    return __version__


def _inputs(source: Path, config: dict, data: pd.DataFrame) -> dict:
    digest = hashlib.sha256()
    with source.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1_048_576), b""):
            digest.update(chunk)
    return {
        "schema_version": 1, "software_version": _version(),
        "input_name": source.name, "input_sha256": digest.hexdigest(), "input_rows": len(data),
        "units": {tag: CANONICAL_UNITS[tag] for tag in data if tag in CANONICAL_UNITS},
        "boiler_boundary": "Gross steam; feedwater measured upstream of economizer",
        "net_delivery_boundary": "Site steam delivered after internal deaerator steam if metered",
        "currency": config.get("currency"), "configuration": config,
    }


def _audit(args: argparse.Namespace) -> None:
    from .analysis import analyze
    from .capital import recommendations, validate

    config = _config(args.config, args.annual_hours, args.price_per_mmbtu, args.hhv_btu_scf)
    review = validate(config.get("pid_review"))
    data = read_input(args.input, config)
    # Prevent convenience defaults from turning unavailable site inputs into verified savings facts.
    for k in ("hhv_btu_scf", "price_per_mmbtu", "co2_kg_per_mmbtu", "annual_hours"):
        config.setdefault(k, None)
    record = _inputs(args.input, config, data)
    intervals, findings, summary = analyze(data, config)
    record["capital_improvements"] = recommendations(review, findings)
    write_outputs(args.out, intervals, findings, summary, record)
    print(f"Report: {args.out / 'boiler_audit.html'}")
    for line in _headline_lines(summary, config.get("currency")):
        print(line)


def _headline_lines(summary: dict, currency: str | None) -> list[str]:
    def figure(value: Any, precision: int, unit: str) -> str:
        formatted = fmt(value, precision)
        return f"{formatted} {unit}" if formatted != "Not estimated" else f"{unit}: not estimated"

    cost_label = str(currency or "fuel cost")
    observed = [
        figure(summary.get("excess_gas_scf"), 0, "scf"),
        figure(summary.get("excess_fuel_mmbtu"), 1, "MMBtu HHV"),
        figure(summary.get("excess_cost", summary.get("cost")), 0, cost_label),
        figure(summary.get("excess_co2_t", summary.get("co2_t")), 1, "metric tons direct CO₂"),
    ]
    annual = [
        figure(summary.get("annual_gas_scf"), 0, "scf"),
        figure(summary.get("annual_fuel_mmbtu"), 1, "MMBtu HHV"),
        figure(summary.get("annual_cost"), 0, cost_label),
        figure(summary.get("annual_co2_t"), 1, "metric tons direct CO₂"),
    ]
    label = "Annual scenario"
    if fmt(summary.get("annual_gas_scf")) != "Not estimated":
        label += f" ({fmt(summary.get('annual_hours'), 0)} comparable hours; not a forecast)"
    return ["Observed signed fuel gap: " + " | ".join(observed), label + ": " + " | ".join(annual)]


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="boiler-audit", description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    sim = commands.add_parser("simulate", help="Generate a simulated boiler historian export and separate truth.")
    sim.add_argument("--out", required=True, type=Path)
    sim.add_argument("--seed", type=int, default=7)
    sim.add_argument("--days", type=int, default=90)
    audit = commands.add_parser("audit", help="Audit a site or simulated export.")
    audit.add_argument("input", type=Path)
    audit.add_argument("--out", required=True, type=Path)
    audit.add_argument("--config", type=Path, help="Reviewed JSON tag, gas, pricing and baseline assumptions.")
    audit.add_argument("--annual-hours", type=float, help="Comparable hours per year for an illustrative scenario.")
    audit.add_argument("--price-per-mmbtu", type=float, help="Marginal gas price per HHV MMBtu in the configured currency.")
    audit.add_argument("--hhv-btu-scf", type=float, help="Fuel HHV in BTU per standard cubic foot.")
    args = parser.parse_args(argv)
    try:
        if args.command == "simulate":
            from .simulation import generate
            generate(args.out, seed=args.seed, days=args.days)
            print(f"Simulated analyst export: {args.out / 'historian.csv'}")
        else:
            _audit(args)
    except (ValueError, OSError, ImportError) as exc:
        parser.exit(2, f"boiler-audit: {exc}\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

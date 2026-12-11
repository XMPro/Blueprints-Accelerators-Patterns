"""Deterministic boiler balances, matched-load comparisons and evidence screens."""
from __future__ import annotations

from functools import lru_cache
import json
import math

import numpy as np
import pandas as pd

from .wording import describe

BTU_PER_LB_PER_KJ_KG = 0.429922614
PSI_TO_MPA = 0.006894757293
REQUIRED = ("timestamp", "gas_scfh", "steam_klb_h")
NUMERIC = ("gas_scfh", "steam_klb_h", "net_steam_klb_h", "steam_psig", "steam_f",
           "feedwater_f", "feedwater_psig", "feedwater_klb_h", "dry_o2_pct", "co_ppm",
           "firing_pct", "stack_f", "econ_gas_in_f", "econ_water_out_f",
           "condensate_klb_h", "condensate_f", "makeup_klb_h", "makeup_f",
           "deaerator_steam_klb_h", "blowdown_klb_h", "ambient_f", "reference_gas_scfh")
FINDING_COLUMNS = ("code", "start", "end", "status", "confidence", "fuel_mmbtu",
                   "gas_scf", "cost", "co2_t", "annual_fuel_mmbtu",
                   "annual_gas_scf", "annual_cost", "annual_co2_t", "uncertainty_fuel_mmbtu",
                   "peak_fuel_mmbtu_h", "mechanism_fuel_mmbtu", "mechanism_method",
                   "evidence", "alternative", "next_check", "root_cause", "action", "readings")
TEXT = {
    "excess_air": ("Dry O₂ and stack temperature increased at comparable duty.",
                   "O₂ analyzer drift, downstream air ingress, or a change in ambient conditions.",
                   "Check sample location, analyzer calibration, CO and firing-rate curves. Have qualified staff evaluate any tuning."),
    "economizer": ("Water-side heat recovery declined while exit flue gas warmed at comparable duty.",
                   "Economizer bypass, changed inlet conditions, low water flow or temperature-instrument bias.",
                   "Verify bypass position and both water-side temperature readings; then inspect surfaces and evaluate restoring heat recovery."),
    "condensate": ("Lower condensate return or higher makeup coincided with greater deaerator steam use.",
                   "A deliberate return diversion, makeup-meter bias or changed return temperature.",
                   "Reconcile return and makeup at the deaerator; identify which return was lost and verify it can be recovered safely."),
    "blowdown": ("Measured blowdown fraction rose above the healthy load relationship.",
                 "Scheduled chemistry intervention, a faulty meter or an upset in feedwater quality.",
                 "Verify blowdown flow and chemistry history with the water-treatment team; check heat recovery performance."),
    "combined": ("Multiple independently corroborated loss signatures overlap. The reported fuel gap is for the combination.",
                 "A shared operating change or sensor error influencing more than one signature.",
                 "Check the corroborating tags together. Verify individual mechanisms before allocating or adding savings."),
    "meter_bias": ("The boiler fuel meter and independent fuel reference disagree persistently.",
                    "Reference-meter bias, inconsistent standard-volume bases or unmetered consumers.",
                    "Reconcile the meters and verify calibration and volume basis; no savings claim is made for this window."),
    "normal_load": ("Load differs materially from the baseline median but matched-load fuel use remains within the healthy band.",
                    "A subtle loss below the detection threshold.",
                    "No corrective action indicated; continue comparing within the same load range."),
    "unexplained": ("Fuel exceeded the matched-duty baseline without a corroborated loss signature.",
                    "Unmeasured steam use, changing fuel quality, another heat loss or meter error.",
                    "Check metering and operating logs; investigate deaerator vents, insulation, steam distribution and other unmetered streams."),
    "performance_lead": ("A loss-related tag pattern changed, but no defensible incremental fuel estimate was established.",
                         "Instrument error, an unaccounted operating change, or a loss below baseline resolution.",
                         "Check instrument quality and the recorded operating conditions before quantifying any benefit."),
    "unsupported_load": ("The observed load or other modeled operating conditions lack healthy baseline support.",
                         "A legitimate operating change or too little healthy comparison data.",
                         "Collect healthy history under these conditions before estimating savings."),
}


@lru_cache(maxsize=512)
def _steam_anchor(psia: float, superheat_f: float | None) -> float:
    from iapws import IAPWS97
    p = psia * PSI_TO_MPA
    if superheat_f is None:
        state = IAPWS97(P=p, x=1)
    else:
        t = (superheat_f - 32) * 5 / 9 + 273.15
        if t <= IAPWS97(P=p, x=1).T:
            return np.nan   # superheat claimed but not demonstrated
        state = IAPWS97(P=p, T=t)
    return state.h * BTU_PER_LB_PER_KJ_KG


@lru_cache(maxsize=4096)
def _liquid_anchor(psia: float, temp_f: float) -> float:
    from iapws import IAPWS97
    state = IAPWS97(P=psia * PSI_TO_MPA, T=(temp_f - 32) * 5 / 9 + 273.15)
    if state.x != 0:
        return np.nan  # liquid assumption invalid at the requested state
    return state.h * BTU_PER_LB_PER_KJ_KG


def _prop_via_grid(absolute_pressure, temp=None, *, liquid=False):
    """Interpolate between IF97 calls on a fine pressure/temperature grid."""
    psia = np.asarray(absolute_pressure, dtype=float)
    if temp is None:
        good = np.isfinite(psia) & (psia >= 1) & (psia <= 3000)
        out = np.full(len(psia), np.nan)
        p0 = np.floor(psia[good])
        if not good.any():
            return out
        out[good] = np.interp(psia[good], (a := np.unique(np.r_[p0, p0+1])),
                              [_steam_anchor(float(p), None) for p in a])
        return out
    tf = np.asarray(temp, dtype=float)
    good = np.isfinite(psia) & np.isfinite(tf) & (psia >= 1) & (psia <= 3000) & (tf >= 33) & (tf <= 1000)
    result = np.full(len(psia), np.nan)
    if not good.any():
        return result
    p, t = psia[good], tf[good]
    dp, dt = 2, 1
    p0, t0 = np.maximum(1, np.floor(p/dp)*dp), np.floor(t/dt)*dt
    pw, tw = (p-p0)/dp, (t-t0)/dt
    fun = _liquid_anchor if liquid else _steam_anchor
    ys = []
    for pp, tt in ((p0, t0), (p0+dp, t0), (p0, t0+dt), (p0+dp, t0+dt)):
        pts, idx = np.unique(np.column_stack((pp, tt)), axis=0, return_inverse=True)
        ys.append(np.array([fun(float(x), float(y)) for x, y in pts])[idx])
    result[good] = ((1-pw)*(1-tw)*ys[0] + pw*(1-tw)*ys[1] + (1-pw)*tw*ys[2] + pw*tw*ys[3])
    return result


def _scale(values, floor):
    a = np.asarray(values, dtype=float)
    a = a[np.isfinite(a)]
    if a.size < 3:
        return floor
    return max(float(1.4826*np.median(np.abs(a-np.median(a)))), floor)


def _term(x, names):
    out = np.column_stack([np.ones(len(x)), x[names[0]], x[names[0]]**2] + [x[k] for k in names[1:]])
    return out


def _model(y, inputs, eligible, *, supported_only=True, min_rows=30):
    """Chronological calibration with independent healthy residuals when possible."""
    target = pd.Series(y, index=inputs.index, dtype=float)
    training = eligible & target.notna() & inputs.notna().all(axis=1)
    indices = np.flatnonzero(training)
    empty = pd.Series(np.nan, index=inputs.index)
    supported = pd.Series(False, index=inputs.index)
    if len(indices) < min_rows:
        return empty, empty, supported, 0
    holdout_n = max(3, len(indices)//5) if len(indices) >= 2*min_rows else 0
    fit_ix = indices[:-holdout_n] if holdout_n else indices
    center = inputs.iloc[fit_ix].median()
    span = inputs.iloc[fit_ix].std().where(lambda s: s > 1e-9, 1)
    x = (inputs-center)/span
    design = _term(x, list(inputs.columns))
    xx = design[fit_ix]
    # Mild shrinkage prevents correlated healthy inputs from generating extreme adjustments.
    penalty = np.diag([0] + [0.02 if j != 2 else 0.1 for j in range(1, xx.shape[1])])
    beta = np.linalg.lstsq(xx.T @ xx + penalty, xx.T @ target.iloc[fit_ix].to_numpy(), rcond=None)[0]
    predicted = pd.Series(design @ beta, index=inputs.index)
    known = inputs.iloc[indices]
    for name in known:
        delta = max(float(known[name].max() - known[name].min()) * .02, 1e-6)
        condition = inputs[name].between(known[name].min()-delta, known[name].max()+delta)
        supported = (supported & condition) if name != known.columns[0] else condition
    validation = pd.Series(np.nan, index=inputs.index)
    validation.iloc[indices[-holdout_n:] if holdout_n else indices] = (
        target.iloc[indices[-holdout_n:] if holdout_n else indices]
        - predicted.iloc[indices[-holdout_n:] if holdout_n else indices]
    )
    if supported_only:
        predicted = predicted.where(supported)
    return predicted, validation, supported, holdout_n


def _number(config, key, default=None, *, strictly_positive=True):
    value = config.get(key, default)
    if value is None:
        return None
    value = float(value)
    if not math.isfinite(value) or value < 0 or (strictly_positive and value == 0):
        raise ValueError(f"{key} must be finite and {'positive' if strictly_positive else 'nonnegative'}")
    return value


def _qualify(mask, timestamps, duration_h, minimum_h, *, maxgap_h=None):
    # Run filter without crossing a historian gap or extrapolating the final sample.
    index = np.flatnonzero(np.asarray(mask.fillna(False)))
    qualifying = np.zeros(len(mask), dtype=bool)
    if len(index) == 0:
        return pd.Series(qualifying, index=mask.index)
    splits = np.diff(index) > 1
    if maxgap_h is not None:
        elapsed_h = np.diff(timestamps.iloc[index].astype("int64").to_numpy()) / 3.6e12
        splits |= elapsed_h > maxgap_h
    for run in np.split(index, np.flatnonzero(splits)+1):
        if duration_h.iloc[run].sum() >= minimum_h:
            qualifying[run] = True
    return pd.Series(qualifying, index=mask.index)


def _bridge(mask, barrier, timestamps, gap_h):
    """Bridge short diagnostic interruptions without crossing excluded samples."""
    arr = mask.to_numpy(dtype=bool, copy=True)
    ix = np.flatnonzero(arr)
    if len(ix) < 2:
        return mask.copy()
    ti = timestamps.astype("int64").to_numpy()
    blocked = barrier.to_numpy(dtype=bool)
    for left, right in zip(ix[:-1],ix[1:]):
        if right-left > 1 and (ti[right]-ti[left])/3.6e12 <= gap_h and not blocked[left+1:right].any():
            arr[left+1:right] = True
    return pd.Series(arr,index=mask.index)


def analyze(data: pd.DataFrame, config: dict) -> tuple[pd.DataFrame, pd.DataFrame, dict]:
    """Return interval-level calculations, an evidence ledger and scalar headline results."""
    absent = sorted(set(REQUIRED)-set(data.columns))
    if absent:
        raise ValueError("Required historian tag(s) missing: " + ", ".join(absent))
    d = data.copy()
    d["timestamp"] = pd.to_datetime(d["timestamp"], utc=True, errors="coerce")
    bad_time = int(d["timestamp"].isna().sum())
    d = d.dropna(subset=["timestamp"]).sort_values("timestamp", kind="stable")
    duplicate = d["timestamp"].duplicated(keep=False)
    duplicates = int(duplicate.sum())
    d = d.loc[~duplicate].reset_index(drop=True)
    if len(d) < 3:
        raise ValueError("Need at least three distinct, parseable timestamps.")
    for c in NUMERIC:
        d[c] = pd.to_numeric(d[c], errors="coerce").replace([np.inf, -np.inf], np.nan) if c in d else np.nan
    notes = []
    if bad_time or duplicates:
        notes.append(f"Dropped {bad_time} unparseable and {duplicates} duplicate timestamps; neither was integrated.")
    # Nonpositive gas/steam are unsupported shutdown or very low load, not active efficiency data.
    time_h = d["timestamp"].diff().shift(-1).dt.total_seconds()/3600
    nominal_h = float(time_h[time_h > 0].median())
    maxgap_h = _number(config, "max_gap_hours", 3*nominal_h)
    d["duration_h"] = time_h.where(time_h.gt(0) & time_h.le(maxgap_h), 0).fillna(0)
    external_quality = pd.Series(True, index=d.index)
    if "quality" in d:
        external_quality &= d["quality"].astype(str).str.strip().str.lower().isin(["good", "ok", "1", "true"])
    if "data_quality_good" in d:
        external_quality &= d["data_quality_good"].astype(str).str.strip().str.lower().isin(["good", "ok", "1", "true"])
    plausible = d.gas_scfh.gt(0) & d.steam_klb_h.gt(0)
    # A single mapped reference meter resolves whether a divergence is worth investigating, not which meter is wrong.
    ref = d.reference_gas_scfh.where(d.reference_gas_scfh.gt(0))
    disagreement = (d.gas_scfh/ref-1).abs()
    min_event_h = _number(config, "minimum_event_hours", .5)
    meter_bias = _qualify(disagreement.gt(_number(config, "meter_disagreement_fraction", .035)) & external_quality,
                          d.timestamp, d.duration_h, min_event_h, maxgap_h=maxgap_h)
    if meter_bias.any():
        shoulder = disagreement.gt(_number(config,"meter_disagreement_fraction",.035)*.65) & external_quality
        groups = shoulder.ne(shoulder.shift(fill_value=False)) | d.duration_h.eq(0)
        attach = meter_bias.groupby(groups.cumsum()).transform("any")
        meter_bias |= shoulder & attach
    trusted = external_quality & plausible & ~meter_bias
    hhv = _number(config, "hhv_btu_scf")
    price = _number(config, "price_per_mmbtu", strictly_positive=False)
    ef = _number(config, "co2_kg_per_mmbtu", strictly_positive=False)
    ay = _number(config, "annual_hours")
    if ay is not None and ay > 8784:
        raise ValueError("annual_hours cannot exceed 8784.")
    if hhv is None:
        notes.append("Gas HHV was not supplied; gas-volume comparison only. Efficiency, energy, cost and CO₂ are withheld.")
    if price is None:
        notes.append("No marginal gas tariff supplied; cost withheld.")
    if ef is None:
        notes.append("No combustion CO₂ factor supplied; CO₂ withheld.")
    d["observed_fuel_mmbtu_h"] = d.gas_scfh * hhv / 1e6 if hhv is not None else np.nan

    basis = config.get("steam_basis")
    if basis is None:
        basis = "net" if d.net_steam_klb_h.notna().mean() >= .9 else "gross"
    if basis not in {"net", "gross"}:
        raise ValueError("steam_basis must be net or gross.")
    load_col = "net_steam_klb_h" if basis == "net" else "steam_klb_h"
    if basis == "gross":
        notes.append("Gross steam is the baseline load basis. Condensate opportunities cannot be valued as whole-system savings without a net steam split.")
    healthy = pd.Series(False, index=d.index)
    if "baseline" in d:
        healthy |= d.baseline.astype(str).str.strip().str.lower().isin(["1", "1.0", "true", "healthy", "good"])
    for window in config.get("baseline_windows", []):
        start, end = [pd.to_datetime(v, utc=True) for v in window]
        if start >= end:
            raise ValueError("A baseline start must precede its end.")
        healthy |= d.timestamp.ge(start) & d.timestamp.lt(end)
    health = healthy & trusted & d.duration_h.gt(0) & d[load_col].gt(0)
    features = pd.DataFrame({"load": d[load_col]})
    for c in ("steam_psig", "ambient_f"):
        samples = d.loc[health, c].dropna()
        if len(samples) > 30 and samples.quantile(.95)-samples.quantile(.05) > (2 if c == "steam_psig" else 5):
            features[c] = d[c]
    predicted_gas, val_gas, supported, holdout_count = _model(d.gas_scfh, features, health)
    if supported.sum() == 0:
        notes.append("No usable documented healthy baseline; no measured excess gas claim.")
    elif holdout_count == 0:
        notes.append("Healthy baseline was too short for a separate chronological validation slice.")
    d["expected_gas_scfh"] = predicted_gas.where(predicted_gas > 0)
    residual = d.gas_scfh - d.expected_gas_scfh
    scale_gas = _scale(val_gas, max(1., .003*float(d.loc[health, "gas_scfh"].median())) if health.any() else 1.)
    features_diagnostic = features.copy()
    hydro_pressure = d.steam_psig + float(config.get("atmospheric_psia", 14.696))
    feed_p = d.feedwater_psig + float(config.get("atmospheric_psia", 14.696))
    feed_p = feed_p.where(feed_p.notna(), hydro_pressure + float(config.get("feedwater_pressure_margin_psi", 20.)))
    wet = bool(config.get("superheated", False))
    if np.isfinite(hydro_pressure).any():
        hsteam = _prop_via_grid(hydro_pressure, d.steam_f if wet else None)
        hfw = _prop_via_grid(feed_p, d.feedwater_f, liquid=True)
        hw_out = _prop_via_grid(feed_p, d.econ_water_out_f, liquid=True)
    else:
        hsteam = hfw = hw_out = np.full(len(d), np.nan)
    # klb/h × Btu/lb divided by 1,000 = MMBtu/h.
    d["steam_useful_mmbtu_h"] = d.steam_klb_h*(hsteam-hfw)/1000
    d["econ_recovery_mmbtu_h"] = d.feedwater_klb_h*(hw_out-hfw)/1000
    d["boiler_boundary_blowdown_mmbtu_h"] = np.nan
    # Saturated blowdown enthalpy uses the saturated-liquid branch, not feedwater temperature.
    if np.isfinite(hydro_pressure).any():
        from iapws import IAPWS97
        valid_h = hydro_pressure.where(hydro_pressure.between(1,3000)).round(1)
        hblow = valid_h.map({p: IAPWS97(P=float(p)*PSI_TO_MPA, x=0).h*BTU_PER_LB_PER_KJ_KG for p in valid_h.dropna().unique()})
        d["boiler_boundary_blowdown_mmbtu_h"] = d.blowdown_klb_h*(hblow-hfw)/1000
    ratio = 100*d.steam_useful_mmbtu_h/d.observed_fuel_mmbtu_h
    d["efficiency_hhv_pct"] = ratio.where(trusted & ratio.between(0, 100, inclusive="neither"))
    # Gross boiler comparison at equivalent enthalpy duty includes inlet feedwater
    # temperature as a physical input. Net system comparison intentionally does not.
    gross_x = pd.DataFrame({"thermal_duty": d.steam_useful_mmbtu_h})
    gross_expected, _, _, _ = _model(d.gas_scfh, gross_x, health)
    d["gross_expected_gas_scfh"] = gross_expected.where(gross_expected > 0)
    d["gross_excess_gas_scfh"] = (d.gas_scfh-d.gross_expected_gas_scfh).where(trusted)
    d["mass_closure_klb_h"] = d.feedwater_klb_h-d.steam_klb_h-d.blowdown_klb_h
    mass_unreconciled = (d.mass_closure_klb_h.abs()/d.feedwater_klb_h.where(d.feedwater_klb_h.gt(0))).gt(
        _number(config, "mass_closure_fraction", .07))
    if _qualify(mass_unreconciled & ~healthy & external_quality, d.timestamp, d.duration_h, min_event_h, maxgap_h=maxgap_h).any():
        notes.append("Persistent feedwater versus steam-plus-blowdown mismatch: check mass flow meters and boundary before trusting heat-duty attribution.")

    # Engineering channels use independent evidence wherever records allow it.
    d["makeup_fraction"] = d.makeup_klb_h/(d.makeup_klb_h+d.condensate_klb_h).where(lambda s: s.gt(0))
    d["deaerator_fraction"] = d.deaerator_steam_klb_h/d.steam_klb_h
    d["blowdown_fraction"] = d.blowdown_klb_h/d.steam_klb_h
    econ_in_out = d.econ_gas_in_f-d.stack_f
    thresholds = {"dry_o2_pct": .35, "stack_f": 5., "econ_recovery_mmbtu_h": .12,
                  "gas_cooling_f": 5., "makeup_fraction": .06, "deaerator_fraction": .005,
                  "blowdown_fraction": .006, "condensate_f": 8., "firing_pct": 2.}
    trend_sources = {key: d[key] for key in thresholds if key in d}
    trend_sources["gas_cooling_f"] = econ_in_out
    # Precisely measured modest stack responses still corroborate substantial O₂ deviations.
    thresholds["stack_f"] = _number(config, "minimum_stack_change_f", 3.)
    # Chronological rolling windows reduce historian noise without using future samples.
    window_hours = max(.5, 3*nominal_h)
    stamps = pd.DatetimeIndex(d.timestamp)
    def smooth(x):
        return pd.Series(pd.Series(np.asarray(x), index=stamps).rolling(
            pd.to_timedelta(window_hours, unit="h"), min_periods=max(2, int(.3*window_hours/nominal_h))
        ).median().to_numpy(), index=d.index)
    indicators, expected_signals = {}, {}
    for c, y in trend_sources.items():
        fitted, errors, _, _ = _model(y, features_diagnostic, health)
        expected_signals[c] = fitted
        delta = smooth((y-fitted).where(external_quality & d.duration_h.gt(0)))
        floor = thresholds[c]
        robust = _scale(errors, floor/3)
        limit = max(floor, 3*robust)
        d[f"delta_{c}"] = delta
        indicators[c] = (delta.gt(limit), delta.lt(-limit))
    aerobic = indicators["dry_o2_pct"][0] & indicators["stack_f"][0]
    econ = indicators["econ_recovery_mmbtu_h"][1] & (
        indicators["stack_f"][0] | indicators["gas_cooling_f"][1])
    condensate = (indicators["makeup_fraction"][0] | indicators["condensate_f"][1]) & indicators["deaerator_fraction"][0]
    blowdown = indicators["blowdown_fraction"][0]
    smoothed_fuel_residual = smooth(residual.where(trusted & d.duration_h.gt(0)))
    fuel_limit = (d.expected_gas_scfh*_number(config,"minimum_fuel_gap_fraction",.012)).clip(lower=3*scale_gas)
    fuel_positive = smoothed_fuel_residual.gt(fuel_limit)
    signs = pd.DataFrame({"excess_air": aerobic, "economizer": econ, "condensate": condensate, "blowdown": blowdown})
    # A persistent positive gap with no firing response plus normal independently measured
    # steam-side and stack evidence is a meter suspicion, not a quantified finding.
    signature_data = d[["firing_pct","dry_o2_pct","stack_f"]].notna().all(axis=1) & d.efficiency_hhv_pct.notna()
    suspect_meter = (ref.isna() & fuel_positive & signature_data & ~signs.any(axis=1) &
                     ~indicators["firing_pct"][0] & ~indicators["firing_pct"][1])
    suspect_meter = _qualify(suspect_meter & ~healthy, d.timestamp, d.duration_h, min_event_h, maxgap_h=maxgap_h)
    if suspect_meter.any():
        notes.append("A fuel-only deviation lacked corroborating firing, combustion or heat-recovery evidence. Check fuel metering before claiming its value.")
    d["included"] = (trusted & supported & d.expected_gas_scfh.notna() & ~healthy & ~suspect_meter & d.duration_h.gt(0))
    d["exclusion_reason"] = np.select(
        [~external_quality, ~plausible, meter_bias, suspect_meter, d.duration_h.eq(0), healthy, ~supported],
        ["bad_quality", "missing_or_nonoperating", "meter_disagreement", "meter_suspect",
         "gap_or_final_sample", "healthy_reference", "outside_healthy_support"], default="")
    d["excess_gas_scfh"] = residual.where(d.included)
    d["expected_fuel_mmbtu_h"] = d.expected_gas_scfh * hhv / 1e6 if hhv is not None else np.nan
    d["excess_fuel_mmbtu_h"] = d.excess_gas_scfh * hhv / 1e6 if hhv is not None else np.nan

    # Independent, standalone heat-balance screens. These are not added to a measured gap.
    healthy_eta_values = d.loc[health,"efficiency_hhv_pct"].dropna()/100
    healthy_eta = healthy_eta_values.median() if len(healthy_eta_values) else np.nan
    mech = {}
    if math.isfinite(healthy_eta) and healthy_eta > 0:
        mech["economizer"] = ((expected_signals["econ_recovery_mmbtu_h"]-d.econ_recovery_mmbtu_h)/healthy_eta,
                              "Lost economizer water-side duty divided by healthy boiler efficiency.")
        base_bd = expected_signals["blowdown_fraction"] * d.steam_klb_h
        mech["blowdown"] = ((d.blowdown_klb_h-base_bd)*(
            d.boiler_boundary_blowdown_mmbtu_h/d.blowdown_klb_h.where(d.blowdown_klb_h.gt(0)))
            /healthy_eta, "Incremental blowdown mass × enthalpy above feedwater, divided by healthy efficiency; no credit for unmetered recovery.")
        mech["condensate"] = ((d.deaerator_steam_klb_h-expected_signals["deaerator_fraction"]*d.steam_klb_h)*
                               (hsteam-hfw)/1000/healthy_eta,
                               "Incremental deaerator steam duty divided by healthy efficiency; applies only to confirmed boiler-fed deaeration.")
        # Pure methane surrogate: use only if explicitly enabled for a screening calculation.
        if config.get("allow_methane_stack_proxy",False):
            o2a = d.dry_o2_pct/100
            o2b = expected_signals["dry_o2_pct"]/100
            ratio_air = lambda o2: ((2-o2)/(2-9.52*o2)).where(o2.between(0,.17))
            # 9.52 mol air/mol methane; dry air cp ~29.2 J/mol K and methane HHV 890.3 kJ/mol.
            # Counterfactual keeps actual stack temperature: isolate excess-air sensible heat only.
            extra_fraction = (ratio_air(o2a)-ratio_air(o2b))*9.52*29.2*(d.stack_f-d.ambient_f)*5/9/890300
            mech["excess_air"] = (d.observed_fuel_mmbtu_h*extra_fraction/healthy_eta,
                                  "Pure-methane stack proxy, extra dry-air sensible heat at unchanged stack temperature, converted to fuel.")
    evaluation_mask = ~healthy & external_quality & plausible & d.duration_h.gt(0)
    # Group persistent physical signatures before integrating fuel; do not break
    # multi-day events whenever instantaneous residual dips under a noisy threshold.
    fault_minimum_h = _number(config,"minimum_loss_episode_hours",max(2., min_event_h))
    bridge_h = _number(config,"evidence_bridge_hours",2.)
    for c in signs:
        sign_mask = _bridge(signs[c] & d.included, ~d.included, d.timestamp, bridge_h)
        signs[c] = _qualify(sign_mask, d.timestamp, d.duration_h, fault_minimum_h, maxgap_h=maxgap_h)
    nsign = signs.sum(axis=1)
    ref_values = d.loc[health,load_col].dropna()
    ref_median = ref_values.median() if len(ref_values) else np.nan
    long_load = pd.Series(d[load_col].to_numpy(),index=stamps).rolling(
        "12h",min_periods=max(2,int(3/nominal_h))).median().to_numpy()
    sustained_load_delta = pd.Series(np.abs(long_load-ref_median) > .12*ref_median,index=d.index)
    code = np.full(len(d), "", dtype=object)
    modes = [(evaluation_mask & ~supported, "unsupported_load", max(2.,min_event_h)),
             (d.included & ~fuel_positive & nsign.eq(0) & sustained_load_delta, "normal_load", max(8.,min_event_h)),
             (d.included & fuel_positive & nsign.eq(0), "unexplained", max(3.,min_event_h))]
    modes += [(d.included & nsign.eq(1) & signs[c], c, fault_minimum_h) for c in signs]
    modes += [(d.included & nsign.gt(1), "combined", fault_minimum_h),
              ((meter_bias | suspect_meter) & ~healthy, "meter_bias", min_event_h)]
    for mask,k,minimum in modes:
        code[_qualify(mask, d.timestamp, d.duration_h, minimum, maxgap_h=maxgap_h).to_numpy()] = k
    d["diagnosis"] = code

    h = float(d.loc[d.included, "duration_h"].sum())
    audit_span = float(time_h.where(~healthy & time_h.gt(0), 0).sum())
    scale_factor = ay/h if ay is not None and h else None
    if ay is None:
        notes.append("No comparable annual operating hours supplied; annual estimates withheld.")
    else:
        notes.append("Annual scenario assumes the supported audit-period mix and loss persistence repeat for the stated operating hours; not a forecast.")
    def units(gas):
        g = float(gas) if gas is not None and math.isfinite(gas) else None
        f = g*hhv/1e6 if g is not None and hhv is not None else None
        return (g, f, f*price if f is not None and price is not None else None,
                f*ef/1000 if f is not None and ef is not None else None)
    meter_uncert = _number(config, "gas_meter_uncertainty_fraction", .01, strictly_positive=False)
    sum_rate = lambda rate, mask: float((d.loc[mask, rate]*d.loc[mask, "duration_h"]).sum(min_count=1))
    obs_gas = sum_rate("gas_scfh", d.included)
    exp_gas = sum_rate("expected_gas_scfh", d.included)
    gap = units(obs_gas-exp_gas)
    factor_rss = lambda duration, actual: math.hypot(
        abs(actual)*meter_uncert, 1.96*scale_gas*math.sqrt(max(0.0, duration)*min(max(nominal_h, 1.), max(duration, 1e-9))))
    uncertainty = units(factor_rss(h, obs_gas)) if h else (None,)*4
    observed = units(obs_gas)
    expected = units(exp_gas)
    annual = units(gap[0]*scale_factor) if gap[0] is not None and scale_factor is not None else (None,)*4
    rows = []
    quant_ids = {"excess_air", "economizer", "condensate", "blowdown", "combined"}
    change = np.r_[True, code[1:] != code[:-1]]
    starts = np.flatnonzero(change)
    episodes = []
    for lo, hi in zip(starts, np.r_[starts[1:], len(d)]):
        k = code[lo]
        if not k:
            continue
        if episodes and episodes[-1][0] == k:
            _, blocks = episodes[-1]
            last_hi = blocks[-1][1]
            idle_h = (d.timestamp.iloc[lo]-d.timestamp.iloc[last_hi-1]).total_seconds()/3600
            if idle_h <= bridge_h:
                blocks.append((lo,hi))
                continue
        episodes.append((k, [(lo,hi)]))
    # Ordinary load swings are corroboration, not separate opportunity notices.
    # Show the strongest sustained matched-load example and retain all intervals in Parquet.
    normal = [(blocks, max(abs(d.iloc[lo:hi][load_col].median()-ref_median) for lo,hi in blocks))
              for k,blocks in episodes if k == "normal_load"]
    best_normal = max(normal,key=lambda p:p[1])[0] if normal else []
    for k,blocks in episodes:
        if k == "normal_load" and blocks != best_normal:
            continue
        ix = np.concatenate([np.arange(lo,hi) for lo,hi in blocks])
        seg = d.iloc[ix]
        event_hours = float(seg.duration_h.sum())
        event_gas = float((seg.excess_gas_scfh*seg.duration_h).sum(min_count=1))
        event_obs = float((seg.gas_scfh*seg.duration_h).sum())
        u = factor_rss(event_hours,event_obs)
        quant = k in quant_ids and event_gas > u and not (k == "condensate" and basis != "net")
        g,f,c,e = units(event_gas) if quant else (None,)*4
        ag,af,ac,ae = units(g*scale_factor) if g is not None and scale_factor is not None else (None,)*4
        ev,alt,nxt = TEXT[k]
        readings = {}
        for key in ("dry_o2_pct", "stack_f", "econ_recovery_mmbtu_h", "makeup_fraction",
                    "deaerator_fraction", "blowdown_fraction"):
            if key in trend_sources and key in expected_signals:
                a = _median(trend_sources[key].iloc[ix])
                n = _median(expected_signals[key].iloc[ix])
                if a is not None and n is not None:
                    readings[key] = {"actual": a, "normal": n}
        readings["gas_scfh"] = {"actual": _median(seg.gas_scfh), "normal": _median(seg.expected_gas_scfh)}
        if seg.reference_gas_scfh.notna().any():
            readings["reference_gas_scfh"] = {"actual": _median(seg.reference_gas_scfh)}
        readings["load_klb_h"] = {"actual": _median(seg[load_col]),
                                  "normal": float(ref_median) if math.isfinite(ref_median) else None,
                                  "low": _median(ref_values.quantile([0])) if len(ref_values) else None,
                                  "high": _median(ref_values.quantile([1])) if len(ref_values) else None}
        first, last = seg.timestamp.iloc[0], seg.timestamp.iloc[-1]
        window = (f"on {first:%b} {first.day}" if first.date() == last.date()
                  else f"between {first:%b} {first.day} and {last:%b} {last.day}")
        root_cause, action = describe(k, readings, config.get("tag_map", {}), window)
        nxt = action
        if k == "combined":
            overlapping = [x for x in signs if signs[x].iloc[ix].any()]
            ev += " Evidence: " + ", ".join(overlapping) + "."
        if k in quant_ids or k == "performance_lead":
            evidence_channels = {
                "excess_air": ("dry_o2_pct","stack_f"),
                "economizer": ("econ_recovery_mmbtu_h","stack_f"),
                "condensate": ("makeup_fraction","deaerator_fraction"),
                "blowdown": ("blowdown_fraction",),
                "combined": ("dry_o2_pct","econ_recovery_mmbtu_h","stack_f"),
                "performance_lead": ("dry_o2_pct","econ_recovery_mmbtu_h","makeup_fraction","blowdown_fraction"),
            }[k]
            values = []
            for label in evidence_channels:
                series = seg[f"delta_{label}"].dropna()
                if not len(series):
                    continue
                val = series.median()
                if label in {"makeup_fraction","deaerator_fraction","blowdown_fraction"}:
                    values.append(label.replace("_"," ") + f" {val*100:+.2f} percentage points")
                else:
                    name,unit = {"dry_o2_pct": ("dry O₂","percentage points"),
                                 "stack_f": ("stack temperature","°F"),
                                 "econ_recovery_mmbtu_h": ("economizer duty","MMBtu/h")}[label]
                    values.append(f"{name} {val:+.3g} {unit}")
            if values:
                ev += " Median deviations from matched references: " + ", ".join(values) + "."
        mech_f, mech_method = None, None
        if k in mech and quant:
            rate, mech_method = mech[k]
            if rate.iloc[ix].notna().mean() >= .9:
                mech_f = float((rate.iloc[ix]*seg.duration_h).sum(min_count=1))
            if mech_f is None or not math.isfinite(mech_f) or mech_f <= 0:
                mech_f, mech_method = None, None
        if k == "normal_load" and math.isfinite(ref_median):
            ev += f" This is one representative window: {seg[load_col].median():.1f} vs. {ref_median:.1f} klb/h (median load vs. baseline median)."
        if k == "meter_bias" and not seg.reference_gas_scfh.isna().all():
            diff = (seg.gas_scfh/seg.reference_gas_scfh - 1).abs().dropna().median()
            ev += f" Median meter disagreement: {100*diff:.1f}%."
        if len(blocks) > 1:
            ev += f" The ledger groups {len(blocks)} related segments; unsupported or missing intervals were not filled or valued."
        if k == "meter_bias" and seg.reference_gas_scfh.isna().all():
            ev = "Fuel-use estimate changed without corroborating changes in firing, combustion or heat recovery."
        rows.append(dict(code=k,start=seg.timestamp.iloc[0],end=seg.timestamp.iloc[-1]+pd.to_timedelta(round(seg.duration_h.iloc[-1]*3600,6),unit="s"),
                         status="quantified" if quant else ("normal" if k=="normal_load" else ("excluded" if k in {"meter_bias","unsupported_load"} else "lead")),
                         confidence="moderate" if quant else "screening only",
                         fuel_mmbtu=f,gas_scf=g,cost=c,co2_t=e,annual_fuel_mmbtu=af,
                         annual_gas_scf=ag,annual_cost=ac,annual_co2_t=ae,
                         uncertainty_fuel_mmbtu=(units(u)[1] if quant else None),
                         peak_fuel_mmbtu_h=(float(seg.excess_fuel_mmbtu_h.max()) if quant and hhv is not None else None),
                         mechanism_fuel_mmbtu=mech_f,mechanism_method=mech_method,
                         evidence=ev,alternative=alt,next_check=nxt,root_cause=root_cause,action=action,
                         readings=json.dumps(readings, allow_nan=False)))
    findings = pd.DataFrame(rows, columns=FINDING_COLUMNS).sort_values(
        ["fuel_mmbtu","start"], ascending=[False,True], na_position="last", kind="stable")
    quant_f = float(findings.fuel_mmbtu.dropna().sum()) if gap[1] is not None else None
    rate_ok = trusted & ~healthy & ~suspect_meter & d.duration_h.gt(0) & d.efficiency_hhv_pct.notna()
    efficiency = None
    efficiency_hours = float(d.loc[rate_ok,"duration_h"].sum())
    if rate_ok.any():
        efficiency = 100*sum_rate("steam_useful_mmbtu_h", rate_ok)/sum_rate("observed_fuel_mmbtu_h", rate_ok)
    if not rate_ok.any():
        notes.append("No usable common-basis steam/gas/feedwater record for a direct HHV efficiency estimate.")
    elif not wet:
        notes.append("Steam enthalpy assumes dry saturated steam; if carryover is possible, the direct efficiency may be biased.")
    report_steam = d.included if d.included.any() else (trusted & d.duration_h.gt(0) & ~healthy)
    valid_all_obs = trusted & d.duration_h.gt(0) & ~healthy & ~suspect_meter
    whole = units(sum_rate("gas_scfh", valid_all_obs))
    coverage = min(h/audit_span, 1.) if audit_span else 0.
    # Avoid presenting a small supported slice as representative of an entire year.
    annual_uncertainty = units(uncertainty[0]*scale_factor) if scale_factor is not None and uncertainty[0] is not None else (None,)*4
    if scale_factor is not None and coverage < float(config.get("min_annual_coverage", .75)):
        annual = annual_uncertainty = (None,)*4
        for k in ("annual_gas_scf","annual_fuel_mmbtu","annual_cost","annual_co2_t"):
            findings[k] = np.nan
        notes.append("Annual scenario withheld because the comparable fraction is below the configured coverage floor.")
    if gap[0] is not None and uncertainty[0] is not None and abs(gap[0]) <= uncertainty[0]:
        notes.append("Signed audit gap falls within the indicative meter/baseline uncertainty; it is not established recoverable savings.")
    gap_status = ("not_quantified" if gap[0] is None else
                  "not_above_uncertainty" if uncertainty[0] is not None and abs(gap[0]) <= uncertainty[0] else
                  "positive_signed_gap_not_all_recoverable" if gap[0] > 0 else "negative_signed_gap")
    summary = {"steam_basis":basis,"gap_status":gap_status, "efficiency_hhv_pct":efficiency, "efficiency_hours":efficiency_hours,
               "observed_fuel_mmbtu":observed[1],"expected_fuel_mmbtu":expected[1],
               "all_valid_observed_fuel_mmbtu":whole[1],"all_valid_observed_gas_scf":whole[0],
               "observed_gas_scf":observed[0],"expected_gas_scf":expected[0],
               "excess_gas_scf":gap[0],"excess_fuel_mmbtu":gap[1],"cost":gap[2],"co2_t":gap[3],
               "annual_gas_scf":annual[0],"annual_fuel_mmbtu":annual[1],"annual_cost":annual[2],"annual_co2_t":annual[3],
               "uncertainty_fuel_mmbtu":uncertainty[1],"uncertainty_gas_scf":uncertainty[0],
               "uncertainty_cost":uncertainty[2],"uncertainty_co2_t":uncertainty[3],
               "annual_uncertainty_gas_scf":annual_uncertainty[0],"annual_uncertainty_fuel_mmbtu":annual_uncertainty[1],
               "annual_uncertainty_cost":annual_uncertainty[2],"annual_uncertainty_co2_t":annual_uncertainty[3],
               "quantified_fuel_mmbtu":quant_f,"unexplained_fuel_mmbtu":gap[1]-quant_f if gap[1] is not None else None,
               "steam_klb":_finite_or_none(sum_rate("steam_klb_h",report_steam)),
               "net_steam_klb":_finite_or_none(sum_rate("net_steam_klb_h",report_steam)),
               "comparable_hours":h,"audit_span_hours":audit_span,"coverage_fraction":coverage,
               "annual_hours":ay,"baseline_hours":float(d.loc[health,"duration_h"].sum()),
               "baseline_holdout_rows":holdout_count,
               "baseline_holdout_median_abs_scfh":_finite_or_none(val_gas.dropna().abs().median()) if holdout_count else None,
               "first_timestamp":d.timestamp.iloc[0].isoformat(),"last_timestamp":d.timestamp.iloc[-1].isoformat(),
               "hhv_btu_scf":hhv,"price_per_mmbtu":price,"co2_kg_per_mmbtu":ef,"notes":notes}
    return d, findings.reset_index(drop=True), summary


def _median(values) -> float | None:
    values = pd.Series(values, dtype=float).dropna()
    return float(values.median()) if len(values) else None


def _finite_or_none(x):
    return float(x) if math.isfinite(x) else None

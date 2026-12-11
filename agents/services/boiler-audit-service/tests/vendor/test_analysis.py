import numpy as np
import pandas as pd
import pytest
from boiler_audit.analysis import analyze

CFG = dict(hhv_btu_scf=1026, price_per_mmbtu=4., co2_kg_per_mmbtu=53.06, annual_hours=6000)

def case(event="excess_air", n=240):
    t = np.arange(n)
    s = 30+8*np.sin(t/4)
    gas = 1000+1250*s
    base = t < n//2
    event_mask = (t >= n//2+12) & (t < n-12)
    loss = 3800*event_mask if event != "normal" else 0
    reference = gas if event == "meter_bias" else gas+loss
    d = pd.DataFrame(dict(timestamp=pd.date_range("2025-01-01",periods=n,freq="5min",tz="UTC"),
                          baseline=base,steam_klb_h=s,net_steam_klb_h=s*.95,steam_psig=150.,feedwater_f=220.,
                          feedwater_klb_h=s*1.04,gas_scfh=gas+loss,reference_gas_scfh=reference,
                          dry_o2_pct=3.,co_ppm=15.,stack_f=350.,
                          econ_gas_in_f=510.,econ_water_out_f=265.,
                          firing_pct=20+s,ambient_f=60.,
                          blowdown_klb_h=s*.04,
                          condensate_klb_h=s*.7, makeup_klb_h=s*.3, deaerator_steam_klb_h=s*.05))
    if event in {"excess_air","combined"}:
        d.loc[event_mask,"dry_o2_pct"] += 2
        d.loc[event_mask,"stack_f"] += 30
    if event in {"economizer","combined"}:
        d.loc[event_mask,"econ_water_out_f"] -= 20
        d.loc[event_mask,"stack_f"] += 35
    if event == "condensate":
        d.loc[event_mask,"condensate_klb_h"] *= .7
        d.loc[event_mask,"makeup_klb_h"] *= 1.7
        d.loc[event_mask,"deaerator_steam_klb_h"] *= 1.5
    if event == "blowdown":
        d.loc[event_mask,"blowdown_klb_h"] *= 2
    return d, event_mask

@pytest.mark.parametrize("root",["excess_air","economizer","condensate","blowdown","combined"])
def test_loss_classification_and_quantification(root):
    d, expected = case(root)
    intervals, findings, summary = analyze(d, CFG)
    expected_mmbtu = expected.sum()/12*3800*CFG["hhv_btu_scf"]/1e6
    q = findings[findings.status=="quantified"]
    assert list(q.code) == [root]
    assert q.fuel_mmbtu.sum() == pytest.approx(expected_mmbtu, rel=.15)
    assert summary["excess_fuel_mmbtu"] == pytest.approx(expected_mmbtu, rel=.03)
    assert summary["cost"] == pytest.approx(summary["excess_fuel_mmbtu"]*4)
    assert summary["co2_t"] == pytest.approx(summary["excess_fuel_mmbtu"]*.05306)
    assert summary["annual_fuel_mmbtu"] == pytest.approx(
        summary["excess_fuel_mmbtu"]*6000/summary["comparable_hours"])
    assert intervals.efficiency_hhv_pct.dropna().between(60,100).all()

def test_meter_bias_is_excluded_entirely():
    d, bad = case("meter_bias")
    intervals, findings, summary = analyze(d, CFG)
    assert not intervals.loc[bad,"included"].any()
    assert (findings.code=="meter_bias").any()
    assert not findings.fuel_mmbtu.notna().any()
    assert abs(summary["excess_fuel_mmbtu"]) < .2
    assert summary["annual_fuel_mmbtu"] is None

def test_normal_load_never_claims_savings():
    d,_ = case("normal")
    _, f,s = analyze(d, CFG)
    assert not f.fuel_mmbtu.notna().any()
    assert abs(s["excess_fuel_mmbtu"]) < s["uncertainty_fuel_mmbtu"]

def test_without_baseline_direct_efficiency_still_available():
    d,_ = case("normal")
    _, f,s = analyze(d.drop(columns="baseline"), CFG)
    assert s["efficiency_hhv_pct"] is not None
    assert s["excess_fuel_mmbtu"] is None
    assert f.fuel_mmbtu.notna().sum() == 0

def test_missing_hhv_leaves_only_standard_volume():
    d,_ = case()
    _,f,s = analyze(d, {"annual_hours":6000})
    assert s["excess_gas_scf"] > 0
    assert s["efficiency_hhv_pct"] is None
    assert s["excess_fuel_mmbtu"] is None
    assert s["co2_t"] is None
    assert f.gas_scf.notna().any()

def test_unsupported_load_and_timestamp_gap_are_not_integrated():
    d,bad = case()
    d.loc[bad,"net_steam_klb_h"] *= 2
    d["timestamp"] = d["timestamp"] + pd.to_timedelta(60*bad.astype(int),unit="h")
    intervals,f,s = analyze(d,CFG)
    assert not intervals.loc[intervals.net_steam_klb_h>40,"included"].any()
    assert (intervals.exclusion_reason=="gap_or_final_sample").any()
    assert s["coverage_fraction"] < .75
    assert s["annual_fuel_mmbtu"] is None
    assert (f.code=="unsupported_load").any()

def test_pressure_basis_and_no_negative_residual_clipping():
    d,mask = case("normal")
    d.loc[mask,"gas_scfh"] *= .98
    _,_,s = analyze(d,CFG)
    assert s["excess_fuel_mmbtu"] < 0
    assert s["efficiency_hhv_pct"] > 60

def test_fields_and_config_validation():
    d,_ = case()
    with pytest.raises(ValueError,match="timestamp"):
        analyze(d.drop(columns="timestamp"),CFG)
    with pytest.raises(ValueError,match="annual_hours"):
        analyze(d,{**CFG,"annual_hours":9000})

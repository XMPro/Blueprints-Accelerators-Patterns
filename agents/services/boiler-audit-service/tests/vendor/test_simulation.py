from pathlib import Path

import numpy as np
import pandas as pd
import pytest

from boiler_audit.simulation import CASES, DAY, TAGS, _drivers, _events, _physics, generate


def test_physical_balance_and_direction():
    hours = 2*DAY
    drivers = _drivers(7, hours)
    events = _events(7, 2)
    dirty, closure = _physics(drivers, events)
    clean, _ = _physics(drivers, [e for e in events if e.code == "normal_load"])
    assert float(np.max(np.abs(closure))) < 1e-5
    np.testing.assert_allclose(dirty["feedwater_klb_h"], dirty["steam_klb_h"] + dirty["blowdown_klb_h"])
    np.testing.assert_allclose(dirty["feedwater_klb_h"], dirty["makeup_klb_h"] + dirty["condensate_klb_h"] + dirty["deaerator_steam_klb_h"])
    for e in events:
        i = (e.start + e.stop) // 2
        if e.code in {"normal_load", "meter_bias"}:
            assert dirty["gas_scfh"][i] == clean["gas_scfh"][i]
        else:
            assert dirty["gas_scfh"][i] > clean["gas_scfh"][i]
        if e.code == "excess_air":
            assert dirty["dry_o2_pct"][i] > clean["dry_o2_pct"][i]
        if e.code == "economizer":
            assert dirty["econ_water_out_f"][i] < clean["econ_water_out_f"][i]
            assert dirty["stack_f"][i] > clean["stack_f"][i]
        if e.code == "condensate":
            assert dirty["feedwater_f"][i] == clean["feedwater_f"][i]
            assert dirty["deaerator_steam_klb_h"][i] > clean["deaerator_steam_klb_h"][i]
        if e.code == "blowdown":
            assert dirty["blowdown_klb_h"][i] > clean["blowdown_klb_h"][i]


def test_generate_files_quality_and_separate_truth(tmp_path: Path):
    meta = generate(tmp_path, 7, 2)
    data = pd.read_csv(tmp_path / "historian.csv", parse_dates=["timestamp"])
    truth = pd.read_csv(tmp_path / "truth/events.csv", parse_dates=["start", "end"])
    assert list(data) == ["timestamp", "baseline", *TAGS]
    assert len(data) == 2 * 24 * 60
    assert data.loc[data["baseline"] == 1, "timestamp"].max() < truth["start"].min()
    assert data["steam_klb_h"].isna().any()
    assert set(truth["root"]) == {case[0] for case in CASES}
    assert (truth["end"] > truth["start"]).all()
    assert truth.loc[truth["root"].isin(["normal_load", "meter_bias"]), "fuel_mmbtu"].eq(0.).all()
    assert truth.loc[~truth["root"].isin(["normal_load", "meter_bias"]), "fuel_mmbtu"].gt(0.).all()
    combined = truth[truth["root"] == "combined"].iloc[0]
    assert combined["fuel_mmbtu"] == pytest.approx(combined["standalone_air_mmbtu"] + combined["standalone_economizer_mmbtu"] + combined["interaction_mmbtu"])
    native = tmp_path / meta["irregular_export"]
    long = pd.read_parquet(native) if native.suffix == ".parquet" else pd.read_csv(native)
    assert set(long.columns) == {"timestamp", "tag", "value", "quality"}
    assert set(long["quality"]) == {0, 2}
    assert long.groupby("tag").size().nunique() > 1  # asymmetric retained timestamps
    assert not any("fault" in col for col in data.columns)
    assert (tmp_path / "PFD.svg").is_file()
    assert (tmp_path / "audit_config.json").is_file()

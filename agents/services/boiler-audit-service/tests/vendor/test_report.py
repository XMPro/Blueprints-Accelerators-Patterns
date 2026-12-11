from pathlib import Path

import pandas as pd
import pytest

from boiler_audit.cli import _config, _headline_lines, read_input
from boiler_audit.report import render_html, write_outputs


def test_report_headline_annual_and_evidence_escape():
    intervals = pd.DataFrame({
        "timestamp": pd.date_range("2026-01-01", periods=4, freq="h", tz="UTC"),
        "observed_fuel_mmbtu_h": [20., 21., 21., 22.],
        "expected_fuel_mmbtu_h": [19., 19., 19., 20.],
        "steam_klb_h": [13., 15., 14., 15.],
        "included": [True, True, False, True],
    })
    findings = pd.DataFrame([{
        "code": "economizer", "status": "quantified", "confidence": "medium",
        "evidence": "<iframe onload=x>", "cost": 400, "fuel_mmbtu": 100,
    }])
    result = render_html(intervals, findings, {
        "excess_fuel_mmbtu": 100, "cost": 400, "co2_t": 5.306, "coverage_fraction": 0.998,
        "first_timestamp": "2026-01-01T00:00:00Z", "last_timestamp": "2026-01-01T03:00:00Z",
        "annual_fuel_mmbtu": 3000, "annual_cost": 12000, "annual_co2_t": 159.18,
        "annual_hours": 6000,
    }, {"currency": "USD"})
    assert "Annual scenario" in result and "12,000" in result and "6,000 comparable" in result
    assert "99.8" in result and "2026-01-01T00:00:00Z" in result and ">400<" in result
    assert "<iframe" not in result and "&lt;iframe" in result
    assert "<svg" in result and "data-series=" in result
    assert "Reduced economizer heat recovery" in result


def test_report_does_not_invent_annualization():
    result = render_html(pd.DataFrame(), pd.DataFrame(), {}, {})
    assert "Annual scenario not estimated" in result
    assert "No opportunity was isolated" in result


def test_manager_first_with_rank_dates_actions_and_separate_meter_warning():
    rows = [
        dict(code="condensate", status="quantified", cost=200, fuel_mmbtu=50,
             start="2026-03-01T12:30:00Z", end="2026-03-02T09:15:00Z"),
        dict(code="combined", status="quantified", cost=500, fuel_mmbtu=125,
             evidence="Evidence: excess_air, economizer.", start="2026-03-05T12:30:00Z",
             end="2026-03-05T19:30:00Z"),
        dict(code="meter_bias", status="excluded", cost=100, fuel_mmbtu=25),
        dict(code="normal_load", status="normal"),
        dict(code="unsupported_load", status="excluded"),
    ]
    result = render_html(pd.DataFrame(), pd.DataFrame(rows), {}, {"currency":"USD"})
    before, appendix = result.split('<details class="appendix"', maxsplit=1)
    assert before.index("Annual scenario") < before.index("Issues to act on")
    assert before.index("Excess air and poor economizer recovery") < before.index("Reduced hot condensate return")
    assert all(label in before for label in ("Likely root cause", "Corrective action", "Mar 1 to Mar 2, 2026",
                                            "Mar 5, 2026, 12:30 to 19:30 UTC", "USD 500"))
    issue_area, meter_area = before.split("Verify before counting savings")
    assert "Possible gas-meter bias" not in issue_area and "Possible gas-meter bias" in meter_area
    assert "Not estimated" in meter_area and "USD 100" not in meter_area
    assert "Normal load change" not in before and "Normal load change" in appendix
    assert "Full-period trends" not in before and "Full-period trends" in appendix
    assert all(f'id="evidence-{i}"' in appendix for i in (100, 101, 102))


def test_combined_issue_never_invents_mechanisms_without_evidence():
    rows = pd.DataFrame([dict(code="combined", status="quantified", fuel_mmbtu=500)])
    result = render_html(pd.DataFrame(), rows, {}, {})
    main = result.split('<details class="appendix"', maxsplit=1)[0]
    assert "Multiple losses at the same time" in main
    assert "Excess air and poor economizer recovery" not in main
    assert "500.0 MMBtu" in main


def test_long_export_respects_bad_quality_and_does_not_fill(tmp_path: Path):
    data = tmp_path/"input.csv"
    data.write_text(
        "timestamp,tag,value,quality\n"
        "2026-01-01T00:00:00Z,gas,20,good\n"
        "2026-01-01T00:00:30Z,gas,30,bad\n"
        "2026-01-01T00:02:00Z,gas,25,good\n"
    )
    df = read_input(data, {"tag_map": {"gas_scfh": {"source": "gas", "source_unit": "scf/h"}},
                           "grid_minutes": 1, "good_quality": ["good"]})
    assert df["gas_scfh"].isna().tolist() == [True, True, False]
    assert df["gas_scfh"].iloc[2] == 25


def test_wide_explicit_units_and_baseline(tmp_path: Path):
    data = tmp_path/"input.csv"
    data.write_text("timestamp,steam\n2026-01-01 00:00,41000\n2026-01-02 00:00,32000\n")
    mapping = {"steam_klb_h": {"source": "steam", "source_unit": "lb/h", "scale": 0.001}}
    with pytest.raises(ValueError, match="Timezone-naive"):
        read_input(data, {"tag_map": mapping})
    converted = read_input(data, {"tag_map": mapping, "input_timezone": "UTC",
        "baseline_utc": ["2026-01-01T00:00:00Z", "2026-01-02T00:00:00Z"]})
    assert converted["steam_klb_h"].tolist() == [41, 32]
    assert converted["baseline"].tolist() == [1, 0]


def test_assumptions_not_filled_or_outside_range():
    assert _config(None, None, None, None) == {}
    with pytest.raises(ValueError, match="annual_hours"):
        _config(None, 30000, None, None)


def test_output_contract(tmp_path: Path):
    pytest.importorskip("pyarrow")
    df = pd.DataFrame({"timestamp": pd.date_range("2026-01-01", periods=2, freq="h", tz="UTC")})
    write_outputs(tmp_path, df, pd.DataFrame(columns=["code"]), {}, {})
    assert {p.name for p in tmp_path.iterdir()} == {
        "boiler_audit.html", "findings.csv", "interval_results.parquet", "run_record.json"}
    assert pd.read_parquet(tmp_path/"interval_results.parquet").equals(df)


def test_wide_keeps_quality_and_steam_state(tmp_path):
    p = tmp_path/"input.csv"
    p.write_text("timestamp,steam_f,feedwater_psig,quality,data_quality_good\n"
                 "2026-01-01T00:00:00Z,365,175,GOOD,False\n")
    actual = read_input(p, {})
    assert actual.loc[0,"steam_f"] == 365 and actual.loc[0,"feedwater_psig"] == 175
    assert actual.loc[0,"quality"] == "GOOD" and not actual.loc[0,"data_quality_good"]
    explicit = read_input(p, {"quality_column":"quality", "good_quality":["GOOD"]})
    assert explicit.loc[0,"quality"] and not explicit.loc[0,"data_quality_good"]


def test_terminal_summary_reports_both_periods():
    observed, annual = _headline_lines({
        "excess_gas_scf": 10000, "excess_fuel_mmbtu": 10.2, "cost": 40.8, "co2_t": .54,
        "annual_hours": 2000, "annual_gas_scf": 50000, "annual_fuel_mmbtu": 51,
        "annual_cost": 204, "annual_co2_t": 2.7,
    }, "USD")
    assert "10,000 scf" in observed and "41 USD" in observed and "0.5 metric tons direct CO₂" in observed
    assert "2,000 comparable hours" in annual and "50,000 scf" in annual and "204 USD" in annual

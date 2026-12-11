"""The I75 rows from a real audit run on the audit's own simulated boiler (five planted losses, a normal
load change and a biased gas meter, answer key in truth/events.csv), plus the SQL and the edge rules."""
import argparse
import csv
import datetime as dt
import json
from pathlib import Path

import pandas as pd
import pytest

from xm_boiler_audit import cli, sql, tables

HERE = Path(__file__).resolve().parent.parent
DEMO_CONFIG = HERE / "examples" / "demo-config.json"
SUBJECT = {"excess_air": "Excess air", "economizer": "Economizer fouling or bypass",
           "condensate": "Lost condensate return", "blowdown": "Excess blowdown", "combined": "Combined"}


def _run(tmp: Path, historian: Path, config: dict, name: str) -> dict:
    cfg = tmp / f"{name}.json"
    cfg.write_text(json.dumps(config))
    return cli.run(argparse.Namespace(
        input=historian, config=cfg, asset_id="BLR-SIM", audit_id=f"BA-SIM-{name}", out=tmp / name,
        write=False, annual_hours=None, price_per_mmbtu=None, hhv_btu_scf=None))


@pytest.fixture(scope="session")
def demo(tmp_path_factory):
    tmp = tmp_path_factory.mktemp("sim")
    assert cli.main(["simulate", "--out", str(tmp / "sim"), "--seed", "7"]) == 0
    truth = list(csv.DictReader(open(tmp / "sim" / "truth" / "events.csv")))
    rows = _run(tmp, tmp / "sim" / "historian.csv", json.loads(DEMO_CONFIG.read_text()), "full")
    return tmp, truth, rows


def _t(s):
    return pd.Timestamp(s).tz_convert("UTC").tz_localize(None).to_pydatetime()


def test_each_planted_loss_is_one_quantified_finding(demo):
    _, truth, rows = demo
    for ev in truth:
        if ev["root"] not in SUBJECT:
            continue
        lo, hi = _t(ev["start"]), _t(ev["end"])
        hits = [r for r in rows["findings"] if r["finding_kind"] == "Loss" and r["status"] == "Quantified"
                and r["subject"] == SUBJECT[ev["root"]] and r["period_start"] < hi and lo < r["period_end"]]
        assert len(hits) == 1, ev["root"]
        assert hits[0]["excess_mmbtu"] == pytest.approx(float(ev["fuel_mmbtu"]), rel=0.35)
        assert hits[0]["evidence"] and hits[0]["check_action"] and hits[0]["annual_cost"] > 0


def test_load_change_and_meter_bias_claim_no_saving(demo):
    _, truth, rows = demo
    f = rows["findings"]
    assert any(r["subject"] == "Load change" and r["status"] == "Normal" and r["excess_mmbtu"] is None for r in f)
    meter = next(e for e in truth if e["root"] == "meter_bias")
    lo, hi = _t(meter["start"]), _t(meter["end"])
    assert any(r["finding_kind"] == "Data problem" and r["subject"] == "Meter disagreement" and r["status"] == "Excluded" for r in f)
    assert not [r for r in f if r["status"] == "Quantified" and r["period_start"] < hi and lo < r["period_end"]]


def test_header_copies_the_audit_and_findings_add_up(demo):
    tmp, _, rows = demo
    s = json.loads((tmp / "full" / "run_record.json").read_text())["summary"]
    a = rows["audit"]
    assert a["excess_mmbtu"] == pytest.approx(s["excess_fuel_mmbtu"])
    assert a["annual_cost"] == pytest.approx(s["annual_cost"])
    assert a["currency"] == "USD" and a["co2_t_per_mmbtu"] == pytest.approx(0.05306)
    assert a["excluded_hours"] == pytest.approx(s["audit_span_hours"] - s["comparable_hours"])
    assert a["baseline_start"] < a["baseline_end"] and 70 < a["baseline_efficiency_pct"] < 95
    parts = [r["excess_mmbtu"] for r in rows["findings"] if r["finding_kind"] == "Loss"
             and (r["status"] == "Quantified" or r["subject"] == "Unexplained")]
    assert sum(parts) == pytest.approx(a["excess_mmbtu"], abs=0.01)


def test_capital_options_follow_the_drawing_review(demo):
    _, _, rows = demo
    cap = [r for r in rows["findings"] if r["finding_kind"] == "Capital option"]
    shown = [r for r in cap if r["status"] == "Not shown"]
    assert [r["priority"] for r in shown] == list(range(1, len(shown) + 1))
    assert all(r["status"] in ("Not shown", "Unclear") for r in cap)          # items Shown are not written
    assert not any("Feedwater economizer" in r["subject"] for r in cap)
    assert all(r["check_action"] for r in cap if r["status"] == "Unclear")
    blowdown = next(r for r in shown if r["subject"].startswith("Blowdown heat recovery"))
    assert blowdown["annual_cost"] > 0 and "Addresses the measured" in blowdown["evidence"]
    loss = next(r for r in rows["findings"] if r["finding_id"] == blowdown["overlaps_with"])
    assert loss["finding_kind"] == "Loss" and loss["subject"] == "Excess blowdown" and loss["status"] == "Quantified"
    assert blowdown["annual_cost"] == pytest.approx(loss["annual_cost"])                 # the same money, linked
    assert all(r["overlaps_with"] is None for r in shown if r["annual_cost"] is None)     # nothing measured, no link


def test_withheld_inputs_stay_empty(demo, tmp_path):
    tmp, _, _ = demo
    cfg = {k: v for k, v in json.loads(DEMO_CONFIG.read_text()).items() if k not in ("price_per_mmbtu", "annual_hours")}
    rows = _run(tmp_path, tmp / "sim" / "historian.csv", cfg, "noprice")
    a = rows["audit"]
    assert a["excess_cost"] is None and a["annual_cost"] is None and a["currency"] is None and a["gas_price"] is None
    assert a["excess_mmbtu"] is not None
    assert all(r["annual_cost"] is None for r in rows["findings"])


def test_sql_is_one_safe_rerunnable_script(demo):
    tmp, _, rows = demo
    text = (tmp / "full" / "i75_tables.sql").read_text()
    assert text.count("BEGIN TRANSACTION") == 1 and text.rstrip().endswith("COMMIT TRANSACTION;")
    assert "DELETE FROM dbo.IndBoilerAuditFinding WHERE audit_id = N'BA-SIM-full'" in text
    assert text.count("\n (N'BA-SIM-full-F") == len(rows["findings"])           # one VALUES row per finding
    assert "IF NOT EXISTS (SELECT 1 FROM dbo.IndEvent WHERE event_id = N'PC-BA-SIM-full')" in text


def test_quotes_are_escaped_and_long_text_is_cut():
    assert sql.lit("operator's note", "T") == "N'operator''s note'"
    assert sql.lit(None, "D") == "NULL" and sql.lit(1.23456, "D") == "1.2346"
    cut = tables._text("x" * 500)
    assert len(cut) == 400 and cut.endswith("...")
    bad = {"audit": {"audit_id": "A" * 101, "asset_id": "B"}, "findings": [], "event": {}}
    with pytest.raises(ValueError, match="holds 100"):
        tables.check(bad)


def test_missing_numbers_are_never_zero():
    assert tables._num("") is None and tables._num(float("nan")) is None and tables._num(None) is None
    assert tables._num("0") == 0.0

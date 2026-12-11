import pandas as pd
import pytest

from boiler_audit.capital import recommendations, validate
from boiler_audit.report import render_html

FINDINGS = pd.DataFrame([
    {"code": "blowdown", "status": "quantified", "fuel_mmbtu": 100.0, "cost": 400.0,
     "annual_fuel_mmbtu": 3000.0, "annual_cost": 12000.0},
    {"code": "excess_air", "status": "lead", "fuel_mmbtu": None, "cost": None},
    {"code": "meter_bias", "status": "excluded", "fuel_mmbtu": None, "cost": None},
])
REVIEW = {
    "source": "drawing 100-PID-001",
    "items": {
        "deaerator_vent_condenser": {"status": "not_shown"},
        "o2_trim": {"status": "not_shown", "evidence": "AT-301 <indicates only>"},
        "blowdown_heat_recovery": {"status": "not_shown"},
        "auto_blowdown": {"status": "not_shown"},
        "economizer": {"status": "present"},
        "fan_vfd": {"status": "unclear"},
    },
}


def test_validate_rejects_unknown_items_and_statuses():
    assert validate(None) is None
    with pytest.raises(ValueError, match="Unknown pid_review item"):
        validate({"items": {"solar_panels": {"status": "not_shown"}}})
    with pytest.raises(ValueError, match="needs a status"):
        validate({"items": {"o2_trim": {"status": "missing"}}})
    with pytest.raises(ValueError, match="additional"):
        validate({"items": {}, "additional": [{"why": "no title"}]})


def test_measured_losses_rank_first_and_unclear_is_not_recommended():
    result = recommendations(validate(REVIEW), FINDINGS)
    keys = [r["key"] for r in result["recommend"]]
    assert keys == ["blowdown_heat_recovery", "auto_blowdown", "o2_trim", "deaerator_vent_condenser"]
    assert [r["priority"] for r in result["recommend"]] == [1, 2, 3, 4]
    assert result["recommend"][0]["audit_support"]["annual_cost"] == 12000.0
    assert result["recommend"][2]["audit_support"]["fuel_mmbtu"] is None  # a lead only
    assert result["recommend"][3]["audit_support"] is None
    assert [i["key"] for i in result["present"]] == ["economizer"]
    assert [i["key"] for i in result["unclear"]] == ["fan_vfd"]


def _html(capital):
    intervals = pd.DataFrame({"timestamp": pd.date_range("2026-01-01", periods=3, freq="h", tz="UTC")})
    return render_html(intervals, FINDINGS, {}, {"currency": "USD", "capital_improvements": capital})


def test_report_lists_capital_after_issues_in_priority_order():
    html = _html(recommendations(REVIEW, FINDINGS))
    assert html.index("Issues to act on") < html.index("Capital improvements to consider")
    assert "<ol class='capital-list'>" in html and "In priority order" in html
    assert "Related blowdown loss: USD 12,000 a year." in html
    assert "same blowdown loss as item 1; do not add the two" in html
    assert "related excess air lead" in html
    assert "&lt;indicates only&gt;" in html and "<indicates only>" not in html
    assert "Could not tell from the drawings" in html and "Already on the drawings" in html


def test_report_without_review_says_no_drawings_were_reviewed():
    assert "No P&amp;IDs were reviewed" in _html(recommendations(None, FINDINGS))


def test_headline_dollars_and_annual_issue_impact():
    intervals = pd.DataFrame({"timestamp": pd.date_range("2026-01-01", periods=3, freq="h", tz="UTC")})
    findings = pd.DataFrame([{"code": "excess_air", "status": "quantified", "cost": 213.0,
                              "fuel_mmbtu": 50.7, "annual_cost": 7774.0, "annual_fuel_mmbtu": 1850.0,
                              "root_cause": "O₂ averaged 5.2% against a normal 3.0% for this load.",
                              "action": "Check AT-211 against a portable analyzer."}])
    html = render_html(intervals, findings, {"cost": 325.0, "annual_cost": 11844.0, "annual_co2_t": 149.6},
                       {"currency": "USD"})
    assert "Excess fuel cost per year" in html and "<p class='hero-value'>USD 11,844</p>" in html
    assert "USD 325 in the observed period" in html and "149.6 metric tons" in html
    assert "Annual impact" in html and "USD 7,774 / yr" in html and "Period impact" not in html
    assert "O₂ averaged 5.2% against a normal 3.0%" in html and "Check AT-211" in html
    assert "Too much air may be carrying" not in html
    no_hours = render_html(intervals, findings.drop(columns=["annual_cost", "annual_fuel_mmbtu"]),
                           {"cost": 325.0}, {"currency": "USD"})
    assert "Excess fuel cost in the observed period" in no_hours and "USD 213 in period" in no_hours

from boiler_audit.wording import describe

TAGS = {"dry_o2_pct": {"source": "AT-211", "source_unit": "percent dry"},
        "blowdown_klb_h": {"source": "FT-140", "source_unit": "klb/h"}}


def test_excess_air_cites_readings_and_site_tag():
    root, action = describe("excess_air", {"dry_o2_pct": {"actual": 5.21, "normal": 3.0},
                                           "stack_f": {"actual": 358.0, "normal": 330.0}}, TAGS, "on Oct 6")
    assert root.startswith("O₂ averaged 5.2% against a normal 3.0% for this load, and the stack ran 28 °F hotter")
    assert "AT-211" in action


def test_blowdown_meter_and_load_cases():
    root, action = describe("blowdown", {"blowdown_fraction": {"actual": .10, "normal": .04}}, TAGS,
                            "between Oct 9 and Oct 10")
    assert "Blowdown was 10.0% of steam flow against a normal 4.0%" in root
    assert "FT-140" in action and "between Oct 9 and Oct 10" in action
    root, _ = describe("meter_bias", {"gas_scfh": {"actual": 109.3, "normal": None},
                                      "reference_gas_scfh": {"actual": 100.0}}, {}, "")
    assert root == "The boiler gas meter read 9.3% higher than the check meter."
    root, action = describe("normal_load", {"load_klb_h": {"actual": 27.1, "normal": 33.0}}, {}, "")
    assert "27.1 klb/h against 33.0 klb/h" in root and action.startswith("No action needed")
    load = {"actual": 18.2, "normal": 33.0, "low": 22.2, "high": 43.4}
    root, _ = describe("unsupported_load", {"load_klb_h": load}, {}, "")
    assert "outside the 22.2–43.4 klb/h" in root
    root, _ = describe("unsupported_load", {"load_klb_h": {**load, "actual": 30.0}}, {}, "")
    assert "steam pressure or ambient temperature was outside" in root


def test_combined_sentence_and_missing_data_fallback():
    root, _ = describe("combined", {"dry_o2_pct": {"actual": 5.9, "normal": 3.0},
                                    "econ_recovery_mmbtu_h": {"actual": 1.21, "normal": 2.07},
                                    "stack_f": {"actual": 445, "normal": 330}}, {}, "")
    assert root.startswith("O₂ averaged 5.9% against a normal 3.0%, the economizer recovered 1.21 MMBtu/h")
    assert "and the stack ran 115 °F hotter than normal." in root
    root, _ = describe("excess_air", {}, {}, "")
    assert root == "The available readings do not establish a cause."

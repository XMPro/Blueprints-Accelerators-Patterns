"""Approved drawing reviews (propose-drawing-review) read from the database and turned into pid_review."""
import json

import pandas as pd
import pytest

from boiler_audit.capital import recommendations, validate
from xm_boiler_audit import drawing_review as dr

ITEMS = ("o2_trim=Not shown (AT-211 signals only indicator AI-211, sheet 1); "
         "blowdown_heat_recovery=Not shown (blowdown to BS-210 and drain; sheet 2); "
         "fan_vfd=Unclear (M-210 drive not marked; the electrical drawings would settle it); "
         "economizer=Shown (E-211, sheet 1); condensate_return=Shown")


def req(entry_id, items=ITEMS, doc="PID-BLR1-001", rev="C", asset="BLR-1"):
    return {"entry_id": entry_id, "revision": 1, "outcome_at": None,
            "parameters_json": json.dumps({"document_id": doc, "revision": rev, "asset_id": asset,
                                           "checklist_id": "CL-BOILER-ENERGY", "items": items})}


class FakeDb:
    """Answers the module's statements from lists; records receipts and applies them like the trigger."""

    def __init__(self, ready=(), confirmed=(), documents=None):
        self.ready, self.confirmed = list(ready), list(confirmed)
        self.documents = documents or {"PID-BLR1-001": "C"}
        self.receipts = []

    def query(self, statement, params=()):
        if statement == dr.READY:
            return self.ready
        if statement == dr.CONFIRMED:
            return self.confirmed
        if statement == dr.DOCUMENT:
            rev = self.documents.get(params[0])
            return [] if rev is None else [{"document_id": params[0], "revision": rev}]
        if statement == dr.LAST_RECEIPT:
            return [{"state": "APPLIED", "note": None}]
        raise AssertionError(statement)

    def execute(self, statement, params=()):
        assert statement == dr.RECEIPT
        self.receipts.append(params)


def test_parse_items_reads_status_and_evidence():
    items = dr.parse_items(ITEMS)
    assert items["o2_trim"] == {"status": "not_shown", "evidence": "AT-211 signals only indicator AI-211, sheet 1"}
    assert items["blowdown_heat_recovery"]["evidence"] == "blowdown to BS-210 and drain; sheet 2"   # ; inside brackets
    assert items["fan_vfd"]["status"] == "unclear"
    assert items["economizer"]["status"] == "present"
    assert items["condensate_return"] == {"status": "present", "evidence": ""}


def test_parse_items_accepts_case_and_underscores():
    assert dr.parse_items("O2_TRIM=not_shown;economizer = SHOWN")["o2_trim"]["status"] == "not_shown"


@pytest.mark.parametrize("text,problem", [
    ("o2_trim=Missing", "not Shown, Not shown or Unclear"),
    ("air_preheater=Shown", "unknown item air_preheater"),
    ("o2_trim=Shown; o2_trim=Unclear", "given twice"),
    ("o2 trim is shown", "is not key=Status"),
    ("", "no items"),
])
def test_parse_items_names_the_problem(text, problem):
    with pytest.raises(ValueError, match=problem):
        dr.parse_items(text)


def test_merge_takes_the_strongest_status_and_names_each_drawing():
    a = dr.from_request(req("R1", "o2_trim=Unclear (controls not drawn); economizer=Shown (E-211)"))
    b = dr.from_request(req("R2", "o2_trim=Not shown (AT-211 to AI-211 only)", doc="PID-BLR1-002"))
    review = dr.merge([a, b])
    assert review["items"]["o2_trim"]["status"] == "not_shown"
    assert review["items"]["o2_trim"]["evidence"] == (
        "PID-BLR1-002 rev C: AT-211 to AI-211 only. PID-BLR1-001 rev C (Unclear): controls not drawn.")
    assert review["items"]["economizer"] == {"status": "present", "evidence": "E-211."}
    assert review["source"] == ("drawing PID-BLR1-001 rev C (approved drawing review R1) and "
                                "drawing PID-BLR1-002 rev C (approved drawing review R2)")


def test_merged_review_drives_the_audits_capital_options():
    review, notes = dr.load(FakeDb(confirmed=[req("R1")]), "BLR-1")
    assert notes == []
    validate(review)
    caps = recommendations(review, pd.DataFrame())
    assert [c["key"] for c in caps["recommend"]] == ["o2_trim", "blowdown_heat_recovery"]
    assert [c["key"] for c in caps["unclear"]] == ["fan_vfd"]
    assert caps["source"].startswith("drawing PID-BLR1-001 rev C")


def test_missing_evidence_points_at_the_review():
    review = dr.merge([dr.from_request(req("R1", "economizer=Shown"))])
    assert review["items"]["economizer"]["evidence"] == "Shown in approved drawing review R1."


def test_confirm_ready_receipts_each_approved_review():
    db = FakeDb(ready=[req("R1"), req("R2", "o2_trim=Maybe"), req("R3", doc="PID-BLR1-001", rev="B"),
                       req("R4", asset="BLR-2")])
    out = {r["entry_id"]: r for r in db_confirm(db)}
    assert out["R1"]["receipt"] == "CONFIRMED"
    assert out["R1"]["detail"].endswith("2 Not shown, 1 Unclear, 2 Shown")
    assert out["R2"]["receipt"] == "FAILED" and "not Shown, Not shown or Unclear" in out["R2"]["detail"]
    assert out["R3"]["receipt"] == "FAILED" and "now at rev C; the review covers rev B" in out["R3"]["detail"]
    assert "R4" not in out   # another asset
    assert [(p[0], p[1], p[2]) for p in db.receipts] == [
        ("R1", "CONFIRMED", "pid_review PID-BLR1-001 rev C"), ("R2", "FAILED", "pid_review PID-BLR1-001 rev C"),
        ("R3", "FAILED", "pid_review PID-BLR1-001 rev B")]


def db_confirm(db):
    return dr.confirm_ready(db, "BLR-1")


def test_confirm_ready_dry_run_writes_nothing():
    db = FakeDb(ready=[req("R1")])
    assert dr.confirm_ready(db, dry_run=True)[0]["state"] == "not written"
    assert db.receipts == []


def test_load_uses_the_latest_review_of_the_current_revision():
    db = FakeDb(confirmed=[req("R1", "o2_trim=Unclear"), req("R2", "o2_trim=Not shown"),
                           req("R3", doc="PID-BLR1-002", rev="A"), req("R4", asset="BLR-2")],
                documents={"PID-BLR1-001": "C", "PID-BLR1-002": "B"})
    review, notes = dr.load(db, "BLR-1")
    assert review["items"]["o2_trim"]["status"] == "not_shown"   # R2 confirmed after R1
    assert review["source"] == "drawing PID-BLR1-001 rev C (approved drawing review R2)"
    assert notes == ["R3 left out: it covers PID-BLR1-002 rev A, the drawing is now at rev B and needs a new review"]


def test_load_with_no_review_gives_none():
    review, notes = dr.load(FakeDb(), "BLR-1")
    assert review is None
    assert notes == ["no confirmed drawing review for BLR-1: the audit lists no capital options"]

"""Approved drawing reviews from the agent database, turned into the audit's `pid_review`.

The Energy Drawing Review Agent (I76) proposes `propose-drawing-review` for one drawing revision. An
energy engineer approves it, and it then waits in dbo.vw_IndActionReady for the site integration. For
this action the service is that integration:

    confirm_ready   checks each approved review and writes a receipt to dbo.IndActionReceipt:
                    CONFIRMED when its items can be read and the drawing is still at the reviewed
                    revision, FAILED with the reason otherwise. The receipt trigger updates the request.
    load            builds the audit's pid_review from the confirmed reviews of an asset's drawings,
                    using only a review of each drawing's current revision.

The request's `items` parameter reads `key=Status (evidence); key=Status (evidence)`, with Status one of
Shown, Not shown or Unclear. The evidence in brackets is optional."""
from __future__ import annotations

import json
import re

from boiler_audit.capital import CATALOG

ACTION = "propose-drawing-review"
STATUS = {"shown": "present", "not shown": "not_shown", "unclear": "unclear"}
LABEL = {"present": "Shown", "not_shown": "Not shown", "unclear": "Unclear"}
# When two drawings disagree on an item: a drawing that shows it wins, then one that covers the area
# and shows it absent; Unclear only when no drawing says more.
RANK = {"present": 0, "not_shown": 1, "unclear": 2}
ITEM = re.compile(r"^([A-Za-z0-9_]+)\s*=\s*([A-Za-z_ ]+?)\s*(?:\((.*)\))?$", re.S)


def _split(text: str) -> list[str]:
    """Split on semicolons that are not inside brackets, so evidence may contain them."""
    parts, depth, cur = [], 0, []
    for ch in text:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth = max(depth - 1, 0)
        if ch == ";" and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    return [p.strip() for p in parts if p.strip()]


def parse_items(text: str | None) -> dict:
    """{key: {"status", "evidence"}} from the items parameter; ValueError naming every problem."""
    items, problems = {}, []
    for part in _split(text or ""):
        m = ITEM.match(part)
        if not m:
            problems.append(f"'{part[:60]}' is not key=Status")
            continue
        key, word, evidence = m.group(1).lower(), m.group(2).strip().lower().replace("_", " "), (m.group(3) or "").strip()
        if key not in CATALOG:
            problems.append(f"unknown item {key}")
        elif word not in STATUS:
            problems.append(f"{key} has status '{m.group(2).strip()}', not Shown, Not shown or Unclear")
        elif key in items:
            problems.append(f"{key} is given twice")
        else:
            items[key] = {"status": STATUS[word], "evidence": evidence}
    if not items and not problems:
        problems.append("no items")
    if problems:
        raise ValueError("; ".join(problems))
    return items


def from_request(req: dict) -> dict:
    """One approved request as {"entry_id", "document_id", "revision", "asset_id", "items"}."""
    p = json.loads(req["parameters_json"]) if isinstance(req["parameters_json"], str) else req["parameters_json"]
    return {"entry_id": req["entry_id"], "document_id": p.get("document_id"), "revision": p.get("revision"),
            "asset_id": p.get("asset_id"), "items": parse_items(p.get("items"))}


def merge(reviews: list[dict]) -> dict | None:
    """The audit's pid_review from one confirmed review per drawing. Each item takes the strongest
    status any drawing gives it; its evidence names every drawing that reviewed it, the deciding one first."""
    if not reviews:
        return None
    items: dict[str, dict] = {}
    for key in CATALOG:
        seen = [(r, r["items"][key]) for r in reviews if key in r["items"]]
        if not seen:
            continue
        seen.sort(key=lambda s: RANK[s[1]["status"]])
        notes = []
        for r, e in seen:
            what = e["evidence"] or f"{LABEL[e['status']]} in approved drawing review {r['entry_id']}"
            prefix = f"{r['document_id']} rev {r['revision']}"
            if e["status"] != seen[0][1]["status"]:
                prefix += f" ({LABEL[e['status']]})"
            notes.append(f"{prefix}: {what}" if len(seen) > 1 else what)
        items[key] = {"status": seen[0][1]["status"], "evidence": " ".join(n if n.endswith(".") else n + "." for n in notes)}
    source = " and ".join(f"drawing {r['document_id']} rev {r['revision']} (approved drawing review {r['entry_id']})" for r in reviews)
    return {"source": source, "items": items}


# ---------------------------------------------------------------- database

READY = ("SELECT entry_id, revision, parameters_json FROM dbo.vw_IndActionReady "
         "WHERE action_name = %s ORDER BY ready_utc, entry_id")
CONFIRMED = ("SELECT entry_id, revision, parameters_json, outcome_at FROM dbo.IndActionRequest "
             "WHERE action_name = %s AND status = 'CONFIRMED' ORDER BY outcome_at, entry_id")
DOCUMENT = "SELECT document_id, revision FROM dbo.IndDocument WHERE document_id = %s"
RECEIPT = "INSERT INTO dbo.IndActionReceipt (entry_id, receipt_type, external_ref, detail) VALUES (%s, %s, %s, %s)"
LAST_RECEIPT = "SELECT TOP 1 state, note FROM dbo.IndActionReceipt WHERE entry_id = %s ORDER BY receipt_id DESC"


def _current_revision(db, document_id) -> str | None:
    rows = db.query(DOCUMENT, (document_id,))
    return rows[0]["revision"] if rows else None


def confirm_ready(db, asset_id: str | None = None, dry_run: bool = False) -> list[dict]:
    """Receipt every approved drawing review waiting in vw_IndActionReady (for one asset if given).
    Returns one {"entry_id", "receipt", "detail", "state"} per request."""
    out = []
    for req in db.query(READY, (ACTION,)):
        try:
            p = json.loads(req["parameters_json"])
        except ValueError:
            p = {}
        if asset_id and p.get("asset_id") != asset_id:
            continue
        doc, rev = p.get("document_id"), p.get("revision")
        ref = f"pid_review {doc} rev {rev}"[:100]
        try:
            review = from_request(req)
            current = _current_revision(db, doc)
            if current is None:
                raise ValueError(f"drawing {doc} is not in dbo.IndDocument")
            if str(current) != str(rev):
                raise ValueError(f"drawing {doc} is now at rev {current}; the review covers rev {rev}")
            kinds = {}
            for e in review["items"].values():
                kinds[LABEL[e["status"]]] = kinds.get(LABEL[e["status"]], 0) + 1
            receipt = "CONFIRMED"
            detail = (f"Drawing review of {doc} rev {rev} for {p.get('asset_id')} recorded for the boiler audit: "
                      + ", ".join(f"{n} {k}" for k, n in kinds.items()))
        except ValueError as exc:
            receipt, detail = "FAILED", f"Drawing review not used: {exc}"
        detail = detail[:1000]
        state, note = "not written", None
        if not dry_run:
            db.execute(RECEIPT, (req["entry_id"], receipt, ref, detail))
            last = db.query(LAST_RECEIPT, (req["entry_id"],))
            if last:
                state, note = last[0]["state"], last[0]["note"]
        out.append({"entry_id": req["entry_id"], "receipt": receipt, "detail": detail, "state": state, "note": note})
    return out


def load(db, asset_id: str) -> tuple[dict | None, list[str]]:
    """(pid_review, notes) from the confirmed reviews of the asset's drawings. Per drawing, the latest
    confirmed review of its current revision; reviews of an earlier revision are left out and noted."""
    latest: dict[str, dict] = {}
    notes = []
    for req in db.query(CONFIRMED, (ACTION,)):
        try:
            review = from_request(req)
        except (ValueError, TypeError) as exc:
            notes.append(f"{req['entry_id']} left out: {exc}")
            continue
        if review["asset_id"] == asset_id:
            latest[review["document_id"]] = review   # ordered by outcome_at, so the last one wins
    used = []
    for doc, review in sorted(latest.items()):
        current = _current_revision(db, doc)
        if current is not None and str(current) != str(review["revision"]):
            notes.append(f"{review['entry_id']} left out: it covers {doc} rev {review['revision']}, "
                         f"the drawing is now at rev {current} and needs a new review")
            continue
        used.append(review)
    if not used:
        notes.append(f"no confirmed drawing review for {asset_id}: the audit lists no capital options")
    return merge(used), notes

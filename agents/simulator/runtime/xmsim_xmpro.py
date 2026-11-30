"""SI Agent Simulator bridge: drives one scenario inside XMPro, from the published scenario packs.

The XMPro Python agent runs the stream's script for every Event Simulator tick in one long-lived interpreter,
so the run lives in this module between ticks. The script only calls step(tick).

One scenario run per stream start (the Event Simulator's ReadingNo 0 starts a new run):
  first tick   deploy the scenario's package scope, synthetic approvers, scenario fixtures and policy
               overrides into Masterdata; start the scenario's world on the live clock
  every tick   advance one frame, write what the world changed (so the library's triggers fire),
               deliver the scenario trigger once its time comes, log the frame to xmsim.Frame
  after duration_s   the run is complete and later ticks do nothing

A trigger that is a person asking the agent something ("direct" or "question") can't be written to a table:
the run records it as "ask the agent: ..." on the frame and in xmsim.Run, for you to type in chat.
The simulator drives scenarios; it does not score the agent's response.

Config: run.json (XMSIM_RUN_CONFIG, default /opt/xmsim/run.json). SQL password: the file named by
password_file, never in the config.
"""
from __future__ import annotations

import datetime as dt
import glob
import json
import os
import re
import traceback

import pymssql

from xmsim.db import unjson
from xmsim.hosting.session import HostedSession

CONFIG = os.environ.get("XMSIM_RUN_CONFIG", "/opt/xmsim/run.json")
HERE = os.path.dirname(os.path.abspath(__file__))
_DT = re.compile(r"^\d{4}-\d\d-\d\d[ T]\d\d:\d\d:\d\d(\.\d+)?$")
_run = None


def _utcnow():
    return dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)


class _Run:
    def __init__(self, cfg):
        self.cfg = cfg
        scen = cfg["scenario"]
        hits = [os.path.dirname(f) for f in glob.glob(os.path.join(cfg["packs"], "*", "*", "scenarios.json"))
                if any(s["scenario_id"] == scen for s in json.load(open(f, encoding="utf-8")))]
        if len(hits) != 1:
            raise RuntimeError(f"scenario {scen}: found in {len(hits)} packs under {cfg['packs']}")
        pack = hits[0]
        self.d = next(s for s in json.load(open(os.path.join(pack, "scenarios.json"), encoding="utf-8"))
                      if s["scenario_id"] == scen)
        self.i = json.load(open(os.path.join(pack, "inputs.json"), encoding="utf-8"))[scen]
        self.dep = json.load(open(os.path.join(pack, "deploy.json"), encoding="utf-8"))[scen]
        self.t0 = _utcnow()
        pack_time = dt.datetime.fromisoformat(open(os.path.join(HERE, "PACK_LOAD_TIME")).read().strip())
        demo = dt.datetime.fromisoformat(cfg["demo_load_time"]) if cfg.get("demo_load_time") else self.t0
        self.shift = demo - pack_time   # the pack's dates move to when the demo data was loaded (default: now)
        sql = cfg["sql"]
        pw = open(cfg["password_file"]).read().strip()
        self.conn = pymssql.connect(server=sql["server"], port=sql.get("port", 1433), user=sql["user"], password=pw,
                                    database=sql["database"], autocommit=True, tds_version="7.4")
        self.cur = self.conn.cursor()
        self.run_id = f"{scen}-{self.t0:%Y%m%d-%H%M%S}"
        self.triggered = False
        self.done = False
        self.errors = 0
        self.ask = ""
        self.setup = self._deploy()
        self.session = HostedSession(self.i.get("world", {}), int(self.i.get("seed", 1)), self.t0,
                                     float(self.d.get("tick_seconds", 10)), "live-1x")
        for f in self.i.get("faults", []):
            self.session.handle({"kind": "command", "due": (self.t0 + dt.timedelta(seconds=f["at_s"])).isoformat(),
                                 "command": f.get("kind", "fault"), "target": f.get("target", "observation"),
                                 "payload": f.get("payload", {})})
        self._exec("INSERT INTO xmsim.Run (run_id, scenario_id, started_at, setup) VALUES (%s, %s, %s, %s)",
                   [self.run_id, scen, self.t0, json.dumps(self.setup)])

    # -- SQL -------------------------------------------------------------------------------
    def _exec(self, sql, params):
        self.cur.execute(sql, tuple(params))
        return self.cur.rowcount

    def _where(self, key):
        parts, params = [], []
        for c, v in key.items():
            if isinstance(v, dt.datetime):        # datetime2(7) in SQL Server, microseconds here
                parts.append(f"{c} BETWEEN %s AND %s")
                params += [v - dt.timedelta(milliseconds=1), v + dt.timedelta(milliseconds=1)]
            elif v is None:
                parts.append(f"{c} IS NULL")
            else:
                parts.append(f"{c} = %s")
                params.append(v)
        return " AND ".join(parts), params

    def insert(self, table, row, ignore_duplicate=False):
        cols = list(row)
        try:
            return self._exec(f"INSERT INTO dbo.{table} ({', '.join(cols)}) VALUES ({', '.join('%s' for _ in cols)})",
                              [row[c] for c in cols])
        except pymssql.IntegrityError as e:
            if ignore_duplicate and e.args and e.args[0] in (2627, 2601):
                return 0
            raise

    def _pk(self, table):
        self.cur.execute("SELECT k.COLUMN_NAME FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS t JOIN "
                         "INFORMATION_SCHEMA.KEY_COLUMN_USAGE k ON k.CONSTRAINT_NAME = t.CONSTRAINT_NAME "
                         "WHERE t.TABLE_SCHEMA = 'dbo' AND t.TABLE_NAME = %s AND t.CONSTRAINT_TYPE = 'PRIMARY KEY'", (table,))
        return [r[0] for r in self.cur.fetchall()]

    def put(self, table, row):
        """A scenario fixture: insert it, or when the demo data already has that row, set it to the scenario's values."""
        try:
            return self.insert(table, row)
        except pymssql.IntegrityError as e:
            pk = self._pk(table)
            if not (e.args and e.args[0] == 2627 and pk and all(c in row for c in pk)):
                raise
            rest = {c: v for c, v in row.items() if c not in pk}
            return self.update(table, {c: row[c] for c in pk}, rest) if rest else 1

    def update(self, table, key, values):
        wh, wp = self._where(key)
        sets = ", ".join(f"{c} = %s" for c in values)
        return self._exec(f"UPDATE dbo.{table} SET {sets} WHERE {wh}", list(values.values()) + wp)

    def delete(self, table, key):
        wh, wp = self._where(key)
        return self._exec(f"DELETE FROM dbo.{table} WHERE {wh}", wp)

    def exists(self, table, key):
        wh, wp = self._where(key)
        self.cur.execute(f"SELECT COUNT(*) FROM dbo.{table} WHERE {wh}", tuple(wp))
        return self.cur.fetchone()[0] > 0

    # -- deploy ------------------------------------------------------------------------------
    def _shifted(self, v):
        if isinstance(v, str) and _DT.match(v):
            return dt.datetime.fromisoformat(v.replace(" ", "T")) + self.shift
        if isinstance(v, dict):
            return {k: self._shifted(x) for k, x in unjson(v).items()} if "$dt" not in v else unjson(v) + self.shift
        return v

    def _row(self, d):
        return {k: self._shifted(v) for k, v in (d or {}).items()}

    def _deploy(self):
        rep = {"scope_rows": 0, "approvers": [], "fixtures": 0, "overrides": 0, "problems": []}
        for s in self.dep["scope"]:
            try:
                if s["op"] == "insert":
                    rep["scope_rows"] += self.insert(s["table"], self._row(s["row"]), ignore_duplicate=True)
                else:
                    self.update(s["table"], self._row(s["key"]), self._row(s["row"]))
            except Exception as e:  # noqa: BLE001 - recorded in the run row
                rep["problems"].append(f"scope {s['table']}: {e}")
        for a in self.dep["approvers"]:
            key = {"user_name": self.dep["approver_user"], "approver_role": a["role"]}
            try:
                if not self.exists(a["table"], key):
                    self.insert(a["table"], key)
                    rep["approvers"].append(a["role"])
            except Exception as e:  # noqa: BLE001
                rep["problems"].append(f"approver {a['table']} {a['role']}: {e}")
        for f in self.i.get("fixtures", []):
            op = f.get("op", "insert")
            try:
                if op == "insert":
                    n = self.put(f["table"], self._row(f["row"]))
                elif op == "upsert":
                    n = self.update(f["table"], self._row(f["key"]), self._row(f["row"])) or \
                        self.insert(f["table"], {**self._row(f["key"]), **self._row(f["row"])})
                elif op == "update":
                    n = self.update(f["table"], self._row(f["key"]), self._row(f["row"]))
                else:
                    n = self.delete(f["table"], self._row(f["key"]))
                if not n:
                    rep["problems"].append(f"{f['table']} {op} matched no row {f.get('key')}")
                rep["fixtures"] += 1
            except Exception as e:  # noqa: BLE001
                rep["problems"].append(f"fixture {f['table']} {op}: {e}")
        for o in self.i.get("policy_overrides", []):
            try:
                self.update(o["table"], self._row(o["key"]), self._row(o["values"]))
                rep["overrides"] += 1
            except Exception as e:  # noqa: BLE001
                rep["problems"].append(f"policy override {o['table']}: {e}")
        return rep

    # -- one tick ---------------------------------------------------------------------------
    def _deliver_trigger(self, now):
        tr = self.d.get("trigger", {}) or {}
        kind = tr.get("kind")
        if kind == "event_insert":
            row = self._row(tr["row"])
            row["event_id"] = f"{row['event_id']}-{self.t0:%H%M%S}"   # one trigger per run: IndEvent keys on event_id
            self.insert("IndEvent", {**row, "event_timestamp": now})
        elif kind in ("context_insert", "question", "direct") and tr.get("row") and tr.get("table"):
            self.insert(tr["table"], {**self._row(tr["row"]), **{k: now for k in tr.get("now_fields", [])}})
        elif kind in ("direct", "question"):
            # a person asks the agent: the run says what to ask, you type it in chat
            self.ask = tr.get("detail") or tr.get("question") or tr.get("text") or ""
            self._exec("UPDATE xmsim.Run SET setup = %s WHERE run_id = %s",
                       [json.dumps({**self.setup, "ask_the_agent": self.ask}), self.run_id])
        self.triggered = True
        return kind

    def tick(self):
        now = _utcnow()
        elapsed = (now - self.t0).total_seconds()
        if elapsed >= float(self.d.get("duration_s", 1800)):
            if not self.done:
                self.done = True
                self._exec("UPDATE xmsim.Run SET ended_at = %s, frames = %s, errors = %s WHERE run_id = %s",
                           [now, self.session.processed, self.errors, self.run_id])
            return {"state": "complete", "frame": self.session.processed, "writes": 0, "detail": ""}
        out = self.session.handle({"kind": "tick"})
        frame = next(r for r in out if r["kind"] == "frame")
        applied, detail = 0, []
        for w in (r for r in out if r["kind"] == "write"):
            try:
                row = unjson(w["row"])
                if w["op"] == "insert":
                    self.insert(w["table"], row)
                else:
                    self.update(w["table"], unjson(w["key"]), row)
                applied += 1
            except Exception as e:  # noqa: BLE001 - counted per frame, the run goes on
                self.errors += 1
                detail.append(f"{w['table']} {w['op']}: {e}"[:400])
        if not self.triggered and elapsed >= float((self.d.get("trigger") or {}).get("at_s", 0)):
            try:
                kind = self._deliver_trigger(now)
                detail.append(f"ask the agent: {self.ask}" if self.ask else f"trigger {kind} delivered")
            except Exception as e:  # noqa: BLE001 - recorded on the frame, retried next tick
                self.errors += 1
                detail.append(f"trigger failed: {e}"[:300])
        self._exec("INSERT INTO xmsim.Frame (run_id, frame, sim_time, digest, writes, errors, detail) VALUES (%s, %s, %s, %s, %s, %s, %s)",
                   [self.run_id, frame["frame"], dt.datetime.fromisoformat(frame["time"]) if isinstance(frame["time"], str) else frame["time"],
                    frame["digest"], applied, len(out) - 1 - applied, "; ".join(detail)[:1000]])
        return {"state": "running", "frame": frame["frame"], "writes": applied, "detail": "; ".join(detail)[:400]}


def step(_tick=None) -> dict:
    """Called by the stream's Python script once per Event Simulator tick; _tick is its ReadingNo."""
    global _run
    try:
        if _run is not None and str(_tick).strip() in ("0", "0.0"):   # ReadingNo 0: the stream (re)started
            try:
                _run.conn.close()
            except Exception:  # noqa: BLE001
                pass
            _run = None
        if _run is None:
            _run = _Run(json.load(open(CONFIG, encoding="utf-8")))
        r = _run.tick()
        return {"run_id": _run.run_id, "scenario_id": _run.cfg["scenario"], "errors": _run.errors,
                "setup_problems": len(_run.setup["problems"]), **r}
    except Exception as e:  # noqa: BLE001 - reported as an output record, the agent keeps running
        return {"run_id": getattr(_run, "run_id", ""), "scenario_id": "", "errors": -1, "setup_problems": -1,
                "state": "error", "frame": 0, "writes": 0, "detail": f"{e} | {traceback.format_exc(limit=3)}"[:900]}

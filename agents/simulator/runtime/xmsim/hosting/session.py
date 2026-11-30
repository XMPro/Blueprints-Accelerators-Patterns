"""Hosting-independent session: the only surface the XMPro wrappers call.

The engine stays independent of its XMPro form (design 1.10 decision 3, 2.13). Both candidate forms, a custom
Stream Host agent and a Meta Agent block with a packaged module, wrap this class and nothing else:

  in   records from the stream:  {"kind": "tick"} | {"kind": "command", ...} (executor effects, faults) |
                                  {"kind": "control", "envelope": {...}} | {"kind": "checkpoint"} | {"kind": "restore", "blob": ...}
  out  records to the stream:    {"kind": "write", "table", "op", "row", "key", "writer", "frame"} for the SQL write blocks
                                  (one route per writer: observation, external, service), {"kind": "frame", ...} summaries,
                                  {"kind": "checkpoint", "blob"}, {"kind": "control_reply", ...}, {"kind": "error", ...}

The session holds no database connection: frames leave as write records for the standard SQL write blocks
(AllowTriggers=true), so package triggers derive events in SQL Server exactly as in production.
"""
from __future__ import annotations

import datetime as dt
import json
import time

from ..clock import SimClock
from ..db import jsonable, unjson
from ..engine import Engine, Rng
from ..models import MODEL_CLASSES
from ..observation import ObservationLayer


class _NullDb:
    """Receives frame commits inside the session; the real writes go out as records."""

    def __init__(self):
        self.tables = {}

    def insert(self, *a, **k):
        return None

    def update(self, *a, **k):
        return []

    def select(self, *a, **k):
        return []

    def snapshot(self):
        return {}

    def restore(self, s):
        pass


class HostedSession:
    VERSION = "1.0.0"

    def __init__(self, world: dict, seed: int, epoch: dt.datetime, tick_seconds: float = 1.0, mode: str = "live-1x", wall=time.monotonic):
        self.clock = SimClock(epoch, mode, wall=wall)
        models, alarm = [], None
        for mid, cfg in world.items():
            m = MODEL_CLASSES[mid](cfg, Rng(seed, mid))
            if mid == "M6":
                alarm = m
            else:
                models.append(m)
        alarm = alarm or MODEL_CLASSES["M6"]({}, Rng(seed, "M6"))
        self.engine = Engine(models, ObservationLayer(), _NullDb(), self.clock, seed, tick_seconds, alarm_model=alarm)
        self.processed = 0
        self.order_log: list = []          # (seq, kind) in the order records were handled: serialization evidence

    def handle(self, rec: dict) -> list:
        self.processed += 1
        self.order_log.append((self.processed, rec.get("kind")))
        k = rec.get("kind")
        if k == "tick":
            fr = self.engine.tick()
            out = [{"kind": "write", "table": w.table, "op": w.op, "row": jsonable(w.row), "key": jsonable(w.key), "writer": w.writer,
                    "frame": fr.number, "sample_time": w.sample_time, "available_time": w.available_time} for w in fr.writes]
            out.append({"kind": "frame", "frame": fr.number, "time": fr.time, "digest": fr.digest(), "writes": len(fr.writes)})
            return out
        if k == "command":
            due = dt.datetime.fromisoformat(rec["due"]) if rec.get("due") else self.clock.now()
            c = self.engine.schedule(due, rec["command"], rec["target"], unjson(rec.get("payload", {})), rec.get("source", "executor"))
            return [{"kind": "command_ack", "seq": c.seq, "due": c.due}]
        if k == "checkpoint":
            cp = self.engine.checkpoint()
            cp.pop("db", None)
            return [{"kind": "checkpoint", "blob": json.dumps(cp, default=str)}]
        if k == "restore":
            cp = json.loads(rec["blob"])
            cp["db"] = {}
            self.engine.restore(cp)
            return [{"kind": "restored", "frames": cp["frames"]}]
        return [{"kind": "error", "error": f"unknown record kind {k}"}]

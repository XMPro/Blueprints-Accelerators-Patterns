"""Observation layer between true state and written values (design 2.6).

Sensor faults affect only observations, never true state:
  bias       value + offset
  drift      value + rate x hours since the fault started
  freeze     value, sample timestamp and quality held at the moment the fault started, so a
             stale-value check must catch it (the timestamp does not move)
  flatline   value held but timestamps keep moving (a stuck transmitter)
  dropout    no new rows at all; this is not the same as missing data
  delay      delayed analyzer: the row carries its sample time and becomes available later
Missing data is tested with a fixture that lacks a required record, not with a fault (SIM-02).
"""
from __future__ import annotations

import datetime as dt
from dataclasses import dataclass, field

from .db import jsonable, unjson
from .engine import Write

FAULTS = ("bias", "drift", "freeze", "flatline", "dropout", "delay")


@dataclass
class Sample:
    sensor: str               # fault target, e.g. "P-101/DE bearing velocity" or a tag id
    table: str
    op: str                   # insert | update
    row: dict
    key: dict | None = None
    value_field: str | None = None
    time_field: str | None = None
    quality_field: str | None = None
    owner_model: str = ""
    writer: str = "observation"


class ObservationLayer:
    def __init__(self):
        self.faults: dict[str, dict] = {}
        self.pending: list = []          # delayed rows: (available_iso, Write)
        self.last: dict[str, dict] = {}  # last emitted row per sensor (for freeze)
        self.acks: set = set()           # condition IDs whose fault changed at least one sample (B11-02)

    def ingest(self, cmd, now):
        p = cmd.payload
        if cmd.kind == "fault":
            if p["type"] not in FAULTS:
                raise ValueError(f"unknown fault {p['type']}")
            self.faults[p["sensor"]] = {"type": p["type"], "params": p.get("params", {}), "since": now.isoformat(),
                                        "held": None, "condition_id": p.get("condition_id")}
        elif cmd.kind == "clear_fault":
            self.faults.pop(p["sensor"], None)

    def apply(self, samples: list, now: dt.datetime) -> list:
        out = []
        for s in samples:
            f = self.faults.get(s.sensor)
            row = dict(s.row)
            available = now
            if f:
                t = f["type"]
                prm = f["params"]
                if f.get("condition_id"):
                    self.acks.add(f["condition_id"])
                if t == "dropout":
                    continue
                if s.value_field and row.get(s.value_field) is not None:
                    if t == "bias":
                        row[s.value_field] = row[s.value_field] + prm.get("offset", 0.0)
                    elif t == "drift":
                        hours = (now - dt.datetime.fromisoformat(f["since"])).total_seconds() / 3600.0
                        row[s.value_field] = row[s.value_field] + prm.get("rate_per_hour", 0.0) * hours
                if t in ("freeze", "flatline"):
                    if f["held"] is None:
                        f["held"] = jsonable({k: row.get(k) for k in (s.value_field, s.time_field, s.quality_field) if k})
                    held = unjson(f["held"])
                    if s.value_field:
                        row[s.value_field] = held.get(s.value_field)
                    if t == "freeze":
                        if s.time_field:
                            row[s.time_field] = held.get(s.time_field)
                        if s.quality_field:
                            row[s.quality_field] = held.get(s.quality_field)
                        if s.op == "update" and s.key and self.last.get(s.sensor) == jsonable(row):
                            continue   # nothing new to write: the held row stays as it was
                if t == "delay":
                    available = now + dt.timedelta(seconds=prm.get("seconds", 0))
            w = Write(s.table, s.op, row, s.key, s.owner_model,
                      sample_time=(row.get(s.time_field).isoformat() if s.time_field and isinstance(row.get(s.time_field), dt.datetime) else now.isoformat()),
                      available_time=available.isoformat(), writer=s.writer)
            self.last[s.sensor] = jsonable(row)
            if available > now:
                self.pending.append((available.isoformat(), w))
            else:
                out.append(w)
        due = [w for a, w in self.pending if a <= now.isoformat()]
        self.pending = [(a, w) for a, w in self.pending if a > now.isoformat()]
        return out + due

    def state(self):
        return {"faults": self.faults, "pending": [(a, w.to_json()) for a, w in self.pending], "last": self.last}

    def load_state(self, st):
        self.faults = st["faults"]
        self.pending = [(a, Write.from_json(w)) for a, w in st["pending"]]
        self.last = st["last"]

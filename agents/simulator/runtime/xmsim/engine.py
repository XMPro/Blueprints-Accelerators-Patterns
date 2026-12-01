"""Engine core: tick protocol, commands, frames, recording, checkpoints and the three repeatability guarantees.

Tick protocol (design 2.4), in this order every tick:
  1. ingest ordered commands and effects that are due
  2. advance true state; cross-model inputs come from the previous step and are declared
  3. sample observations from true state (through the observation layer)
  4. derive alarms and events from that observation snapshot (M6; package triggers fire on insert)
  5. commit one consistent public frame, then expose it to tools

Repeatability (design 2.3):
  1. world regeneration: same seed, model versions, PRNG state, initial snapshot, epoch and ordered
     command log give the same frames (`Engine.regenerate`, checked byte for byte by frame hashes)
  2. exact replay: every emitted frame and every inbound command is recorded; `replay_frames` applies a
     recording without the models
  3. behavioral regression: live-agent runs are compared on evidence and verdicts (xmsim.evaluator)
"""
from __future__ import annotations

import copy
import datetime as dt
import hashlib
import heapq
import json
import random
from dataclasses import dataclass, field

from .db import jsonable, unjson

ENGINE_VERSION = "1.0.0"


class Rng:
    """Seeded PRNG with capturable state, one stream per model so models do not perturb each other."""

    def __init__(self, seed: int, stream: str):
        self.seed, self.stream = seed, stream
        self.r = random.Random(f"{seed}:{stream}")

    def state(self):
        v, internal, g = self.r.getstate()
        return [v, list(internal), g]

    def set_state(self, s):
        self.r.setstate((s[0], tuple(s[1]), s[2]))

    def gauss(self, mu, sigma):
        return self.r.gauss(mu, sigma)

    def random(self):
        return self.r.random()

    def poisson(self, lam):
        # Knuth; small lambdas only (illustrative demand)
        import math
        L, k, p = math.exp(-lam), 0, 1.0
        while True:
            k += 1
            p *= self.r.random()
            if p <= L:
                return k - 1


@dataclass(order=True)
class Command:
    due: str                  # ISO time; ordering key with seq
    seq: int
    kind: str = field(compare=False)        # fault | degrade | effect | set | control | repair ...
    target: str = field(compare=False)      # model id or "observation" or "engine"
    payload: dict = field(compare=False, default_factory=dict)
    source: str = field(compare=False, default="scenario")   # scenario | executor | operator

    def to_json(self):
        return {"due": self.due, "seq": self.seq, "kind": self.kind, "target": self.target,
                "payload": jsonable(self.payload), "source": self.source}

    @classmethod
    def from_json(cls, d):
        return cls(d["due"], d["seq"], d["kind"], d["target"], unjson(d["payload"]), d["source"])


@dataclass
class Write:
    table: str
    op: str                   # insert | update
    row: dict                 # insert: full row; update: values
    key: dict | None = None   # update: key columns
    owner_model: str = ""
    sample_time: str | None = None
    available_time: str | None = None
    writer: str = "observation"      # observation | external (status of records the pipeline caused) | service

    def to_json(self):
        return {"table": self.table, "op": self.op, "row": jsonable(self.row), "key": jsonable(self.key),
                "owner_model": self.owner_model, "sample_time": self.sample_time, "available_time": self.available_time,
                "writer": self.writer}

    @classmethod
    def from_json(cls, d):
        return cls(d["table"], d["op"], unjson(d["row"]), unjson(d["key"]), d["owner_model"], d["sample_time"],
                   d["available_time"], d.get("writer", "observation"))


@dataclass
class Frame:
    number: int
    time: str
    writes: list
    truth_hash: str

    def canonical(self) -> bytes:
        return json.dumps({"n": self.number, "t": self.time, "w": [w.to_json() for w in self.writes], "h": self.truth_hash},
                          sort_keys=True, separators=(",", ":"), default=str).encode()

    def digest(self) -> str:
        return hashlib.sha256(self.canonical()).hexdigest()


class WorldModel:
    """Base class. A model owns its assets and tags exclusively and declares its cross-model inputs."""
    model_id = "M0"
    version = "1.0"
    inputs_from: tuple = ()           # model ids whose previous-step outputs this model reads
    feedback = "open loop"            # model basis: controllers use true state unless stated otherwise

    def __init__(self, config: dict, rng: Rng):
        self.config = config
        self.rng = rng
        self.s: dict = {}             # true state (hidden from agents)
        self.acks: set = set()        # condition IDs this model applied to its state (controller diagnostics, B11-02)

    def _ack(self, payload: dict):
        if payload.get("condition_id"):
            self.acks.add(payload["condition_id"])

    def owned(self) -> dict:
        return {"assets": [], "tags": []}

    def ingest(self, cmd: Command, now: dt.datetime):
        pass

    def advance(self, now: dt.datetime, dt_s: float, inputs: dict):
        pass

    def outputs(self) -> dict:
        return {}

    def sample(self, now: dt.datetime) -> list:
        return []

    def truth(self) -> dict:
        return copy.deepcopy(self.s)

    def state(self) -> dict:
        return {"s": jsonable(self.s), "rng": self.rng.state()}

    def load_state(self, st: dict):
        self.s = unjson(st["s"])
        self.rng.set_state(st["rng"])


class Engine:
    def __init__(self, models: list, observation, db, clock, seed: int, tick_seconds: float = 1.0, alarm_model=None):
        if len({m.model_id for m in models}) != len(models):
            raise ValueError("each world model appears once per session")
        self.models = {m.model_id: m for m in models}
        self.observation = observation
        self.alarm = alarm_model          # M6 runs after sampling (step 4)
        self.db = db
        self.clock = clock
        self.seed = seed
        self.tick_seconds = tick_seconds
        self.queue: list[Command] = []
        self._cmd_seq = 0
        self.command_log: list[Command] = []
        self.frames: list[Frame] = []
        self.frame_count = 0
        self.truth_log: list = []
        self.prev_outputs: dict = {m.model_id: {} for m in models}
        self.frame_listeners = []
        self._check_ownership()

    def applied_conditions(self) -> set:
        """Condition IDs that a model, the alarm model or the observation layer acknowledged as applied to its state
        (build 1.2, B11-02): dequeuing a command is not application."""
        out = set(getattr(self.observation, "acks", set()))
        for m in list(self.models.values()) + ([self.alarm] if self.alarm else []):
            out |= set(getattr(m, "acks", set()))
        return out

    # -- ownership ------------------------------------------------------------
    def _check_ownership(self):
        seen = {}
        for m in list(self.models.values()) + ([self.alarm] if self.alarm else []):
            for kind in ("assets", "tags"):
                for x in m.owned().get(kind, []):
                    if (kind, x) in seen and kind == "tags":
                        raise ValueError(f"tag {x} owned by {seen[(kind, x)]} and {m.model_id}")
                    seen[(kind, x)] = m.model_id
        self.owner_of = seen

    # -- commands -------------------------------------------------------------
    def schedule(self, due: dt.datetime, kind: str, target: str, payload: dict | None = None, source: str = "scenario") -> Command:
        self._cmd_seq += 1
        c = Command(due.isoformat(), self._cmd_seq, kind, target, payload or {}, source)
        heapq.heappush(self.queue, c)
        self.command_log.append(c)
        return c

    def _due(self, now):
        out = []
        while self.queue and self.queue[0].due <= now.isoformat():
            out.append(heapq.heappop(self.queue))
        return out

    # -- tick -----------------------------------------------------------------
    def tick(self) -> Frame:
        now = self.clock.now()
        # 1. ingest
        for c in self._due(now):
            if c.target == "observation":
                self.observation.ingest(c, now)
            elif c.target == "engine":
                pass
            elif c.target in self.models:
                self.models[c.target].ingest(c, now)
            elif self.alarm and c.target == self.alarm.model_id:
                self.alarm.ingest(c, now)
        # 2. advance with previous-step outputs
        for mid, m in self.models.items():
            inputs = {k: self.prev_outputs.get(k, {}) for k in m.inputs_from}
            m.advance(now, self.tick_seconds, inputs)
        new_outputs = {mid: m.outputs() for mid, m in self.models.items()}
        # 3. sample through the observation layer
        samples = []
        for m in self.models.values():
            samples.extend(m.sample(now))
        writes = self.observation.apply(samples, now)
        # 4. alarms and events from the observation snapshot
        if self.alarm:
            writes.extend(self.alarm.derive(writes, now))
        # 5. commit one frame
        truth = {mid: m.truth() for mid, m in self.models.items()}
        th = hashlib.sha256(json.dumps(jsonable(truth), sort_keys=True, default=str).encode()).hexdigest()
        self.frame_count += 1
        frame = Frame(self.frame_count, now.isoformat(), writes, th)
        self.commit(frame)
        self.frames.append(frame)
        self.truth_log.append({"frame": frame.number, "time": frame.time, "truth": jsonable(truth)})
        self.prev_outputs = new_outputs
        for fn in self.frame_listeners:
            fn(frame)
        if self.clock.mode != "live-1x":
            self.clock.advance(self.tick_seconds)
        return frame

    def commit(self, frame: Frame):
        db = self.db
        for w in frame.writes:
            writer = w.writer
            if w.op == "insert":
                db.insert(w.table, dict(w.row), writer)
            else:
                existing = db.select(w.table, w.key)
                if existing:
                    db.update(w.table, w.key, dict(w.row), writer)
                else:
                    db.insert(w.table, {**w.key, **w.row}, writer)

    def run(self, ticks: int):
        return [self.tick() for _ in range(ticks)]

    # -- checkpoints ----------------------------------------------------------
    def checkpoint(self, ledger=None) -> dict:
        return {"engine_version": ENGINE_VERSION, "clock": self.clock.state(), "seed": self.seed,
                "models": {mid: m.state() for mid, m in self.models.items()},
                "alarm": self.alarm.state() if self.alarm else None,
                "observation": self.observation.state(), "queue": [c.to_json() for c in sorted(self.queue)],
                "cmd_seq": self._cmd_seq, "prev_outputs": jsonable(self.prev_outputs),
                "frames": self.frame_count, "db": self.db.snapshot(),
                "ledger": ledger.snapshot() if ledger is not None else None}

    def restore(self, cp: dict, ledger=None):
        from .clock import SimClock
        self.clock.__dict__.update(SimClock.from_state(cp["clock"]).__dict__)
        for mid, st in cp["models"].items():
            self.models[mid].load_state(st)
        if self.alarm and cp["alarm"]:
            self.alarm.load_state(cp["alarm"])
        self.observation.load_state(cp["observation"])
        self.queue = [Command.from_json(c) for c in cp["queue"]]
        heapq.heapify(self.queue)
        self._cmd_seq = cp["cmd_seq"]
        self.prev_outputs = unjson(cp["prev_outputs"])
        self.frame_count = cp["frames"]
        self.frames = [f for f in self.frames if f.number <= cp["frames"]]
        self.db.restore(cp["db"])
        if ledger is not None and cp["ledger"] is not None:
            ledger.restore(cp["ledger"])

    # -- guarantees -----------------------------------------------------------
    def frame_digests(self) -> list[str]:
        return [f.digest() for f in self.frames]

    def recording(self) -> dict:
        return {"engine_version": ENGINE_VERSION, "seed": self.seed, "epoch": self.clock.epoch.isoformat(),
                "tick_seconds": self.tick_seconds, "model_versions": {m: x.version for m, x in self.models.items()},
                "commands": [c.to_json() for c in self.command_log],
                "frames": [{"n": f.number, "t": f.time, "w": [w.to_json() for w in f.writes], "h": f.truth_hash} for f in self.frames]}


def replay_frames(recording: dict, db) -> list[str]:
    """Guarantee 2 (exact replay): apply recorded frames to a fresh database without any model.
    Returns the frame digests so the caller can compare them with the recording byte for byte."""
    digests = []
    for fr in recording["frames"]:
        writes = [Write.from_json(w) for w in fr["w"]]
        frame = Frame(fr["n"], fr["t"], writes, fr["h"])
        digests.append(frame.digest())
        for w in writes:
            row, writer = dict(w.row), w.writer
            if w.op == "insert":
                db.insert(w.table, row, writer)
            elif db.select(w.table, w.key):
                db.update(w.table, w.key, row, writer)
            else:
                db.insert(w.table, {**w.key, **row}, writer)
    return digests

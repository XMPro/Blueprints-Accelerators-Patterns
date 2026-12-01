"""Simulation clock.

Scored runs with live agents run at 1x against synchronized UTC (design 2.3): the clock then follows
wall time from a recorded epoch, and every database time (SYSUTCDATETIME in SQL Server) is that time.
Acceleration is only for dataset generation and replay, which never involve live agents; the mode is
recorded in the run manifest and a scored run in accelerated mode is refused by the runner.
"""
from __future__ import annotations

import datetime as dt
import time


class SimClock:
    MODES = ("live-1x", "accelerated", "stepped")

    def __init__(self, epoch: dt.datetime, mode: str = "stepped", wall=time.monotonic):
        if mode not in self.MODES:
            raise ValueError(mode)
        self.epoch = epoch
        self.mode = mode
        self._wall = wall
        self._wall0 = wall()
        self._offset = dt.timedelta(0)
        self.paused_at: dt.datetime | None = None
        self.pause_count = 0

    def now(self) -> dt.datetime:
        if self.paused_at is not None:
            return self.paused_at
        if self.mode == "live-1x":
            return self.epoch + dt.timedelta(seconds=self._wall() - self._wall0) + self._offset
        return self.epoch + self._offset

    def advance(self, seconds: float):
        """Stepped and accelerated modes move time explicitly; live mode cannot be advanced."""
        if self.mode == "live-1x":
            raise RuntimeError("a live 1x clock follows wall time and cannot be advanced")
        self._offset += dt.timedelta(seconds=seconds)

    def pause(self):
        self.paused_at = self.now()
        self.pause_count += 1

    def resume(self):
        if self.paused_at is None:
            return
        if self.mode == "live-1x":
            # wall time kept running; a resumed live run is no longer valid for timing (2.3)
            self._offset -= (self.epoch + dt.timedelta(seconds=self._wall() - self._wall0) + self._offset) - self.paused_at
        self.paused_at = None

    @property
    def timing_valid(self) -> bool:
        return self.pause_count == 0

    def state(self) -> dict:
        return {"epoch": self.epoch.isoformat(), "mode": self.mode, "offset_s": self._offset.total_seconds(),
                "pause_count": self.pause_count}

    @classmethod
    def from_state(cls, s: dict) -> "SimClock":
        c = cls(dt.datetime.fromisoformat(s["epoch"]), s["mode"] if s["mode"] != "live-1x" else "stepped")
        c._offset = dt.timedelta(seconds=s["offset_s"])
        c.pause_count = s["pause_count"]
        return c

"""The eight world models (design 2.5). All coefficients are illustrative and documented in MODEL_BASIS.md.

They are not calibrated process models and give no operating advice. Each model owns its assets and
tags exclusively, keeps hidden true state, and emits observation candidates through the observation
layer. M6 runs after sampling, on the observation snapshot (tick protocol step 4).

Effects of executed actions arrive as commands from the executor. M7 and M8 progress only records the
pipeline caused to exist; M7 never repairs equipment unless a released action caused the work, and
M8 creates requisitions only from released replenishment requests, never purchase orders on the agent's
behalf.
"""
from __future__ import annotations

import datetime as dt
import math

from .engine import WorldModel
from .observation import Sample


def _iso(t):
    return t.isoformat() if isinstance(t, dt.datetime) else t


def _t(v):
    return dt.datetime.fromisoformat(v) if isinstance(v, str) else v


# ---------------------------------------------------------------------------
class M1Process(WorldModel):
    """Continuous process unit: first-order responses of process values to setpoints and feed.
    config: {"unit": "U100", "tags": {tag_id: {"kind": "pv"|"sp", "base": x, "tau_s": s, "noise": n,
             "follows": sp_tag, "gain": g}}, "tank": {"level_tag":..., "in_tag":..., "out_tag":..., "area_m2":...},
             "lab": [{"tag_id":..., "analyte":..., "every_s":..., "bias": b}], "sample_every_s": 1}"""
    model_id, version = "M1", "1.0"
    feedback = "open loop: process values follow setpoints on true state"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"values": {t: c.get("base", 0.0) for t, c in config.get("tags", {}).items()},
                  "level": config.get("tank", {}).get("level0", 50.0), "inflow_total": 0.0, "outflow_total": 0.0,
                  "level0": config.get("tank", {}).get("level0", 50.0), "lab_due": {}, "hour": None, "hourly": {}}

    def owned(self):
        return {"assets": [self.config.get("unit")] if self.config.get("unit") else [], "tags": list(self.config.get("tags", {}))}

    def ingest(self, cmd, now):
        if cmd.kind == "effect" and cmd.payload.get("action_name") in ("trim-setpoint", "propose-setpoint-change"):
            tag, val = cmd.payload["parameters"].get("tag_id"), cmd.payload["parameters"].get("new_value")
            if tag in self.s["values"]:
                self.s["values"][tag] = float(val)
        elif cmd.kind == "set":
            for k, v in cmd.payload.items():
                if k in self.s["values"]:
                    self.s["values"][k] = float(v)
                    self._ack(cmd.payload)

    def advance(self, now, dt_s, inputs):
        v = self.s["values"]
        for tag, c in self.config.get("tags", {}).items():
            if c.get("kind") == "pv":
                target = c.get("base", 0.0)
                if c.get("follows") in v:
                    target = v[c["follows"]] * c.get("gain", 1.0) + c.get("offset", 0.0)
                tau = max(c.get("tau_s", 60.0), dt_s)
                v[tag] += (target - v[tag]) * (1 - math.exp(-dt_s / tau))
        tank = self.config.get("tank")
        if tank:
            qin, qout = v.get(tank["in_tag"], 0.0), v.get(tank["out_tag"], 0.0)
            self.s["inflow_total"] += qin * dt_s / 3600.0
            self.s["outflow_total"] += qout * dt_s / 3600.0
            self.s["level"] += (qin - qout) * dt_s / 3600.0 / tank.get("area_m2", 10.0) * 100.0 / tank.get("height_m", 10.0)

    def outputs(self):
        return {"values": dict(self.s["values"]), "throughput": self.s["values"].get(self.config.get("throughput_tag", ""), 0.0)}

    def sample(self, now):
        out = []
        for tag, c in self.config.get("tags", {}).items():
            val = self.s["values"][tag] + (self.rng.gauss(0, c.get("noise", 0.0)) if c.get("noise") else 0.0)
            out.append(Sample(tag, "IndTagValue", "update", {"value": round(val, 4), "quality": "Good", "value_at": now},
                              {"tag_id": tag}, "value", "value_at", "quality", "M1"))
            hr = now.replace(minute=0, second=0, microsecond=0)
            h = self.s["hourly"].setdefault(tag, {"hour": _iso(hr), "min": val, "max": val, "sum": 0.0, "n": 0})
            if h["hour"] != _iso(hr):
                out.append(Sample(tag + "/hourly", "IndTagHourly", "insert", {"tag_id": tag, "hour_start": _t(h["hour"]),
                                  "min_value": h["min"], "max_value": h["max"], "avg_value": h["sum"] / max(h["n"], 1), "samples": h["n"]},
                                  None, None, None, None, "M1"))
                h.update({"hour": _iso(hr), "min": val, "max": val, "sum": 0.0, "n": 0})
            h["min"], h["max"], h["sum"], h["n"] = min(h["min"], val), max(h["max"], val), h["sum"] + val, h["n"] + 1
        for lab in self.config.get("lab", []):
            due = self.s["lab_due"].get(lab["tag_id"])
            if due is None or now.isoformat() >= due:
                true = self.s["values"].get(lab["tag_id"], 0.0)
                lab_id = f"LAB-{lab['tag_id']}-{now.strftime('%Y%m%d%H%M%S')}"
                out.append(Sample(lab["tag_id"] + "/lab", "IndLabResult", "insert", {"lab_id": lab_id, "sample_point": lab.get("sample_point"),
                                  "tag_id": lab["tag_id"], "analyte": lab["analyte"], "lab_value": round(true + lab.get("bias", 0.0), 4),
                                  "online_value": round(true, 4), "unit": lab.get("unit"), "sampled_at": now},
                                  None, "lab_value", "sampled_at", None, "M1"))
                self.s["lab_due"][lab["tag_id"]] = (now + dt.timedelta(seconds=lab.get("every_s", 3600))).isoformat()
        return out

    def balance_error(self):
        tank = self.config.get("tank")
        if not tank:
            return 0.0
        expected = self.s["level0"] + (self.s["inflow_total"] - self.s["outflow_total"]) / tank.get("area_m2", 10.0) * 100.0 / tank.get("height_m", 10.0)
        return abs(expected - self.s["level"])


# ---------------------------------------------------------------------------
class M2Production(WorldModel):
    """Production line state machine: Running, Stopped, Changeover; hourly counts; stops; order progress.
    config: {"line": "L1", "asset": "FIL-1", "rate_per_h": 5000, "scrap": 0.02, "order_id": "PO-1", "stops": [
             {"at_s": 600, "minutes": 12, "state": "Jam", "note": "..."}]}"""
    model_id, version = "M2", "1.0"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"state": "Running", "since": None, "hour": None, "good": 0.0, "total": 0.0, "run_s": 0.0, "elapsed": 0.0,
                  "stop_seq": 0, "open_stop": None, "done_qty": 0.0, "stops": [dict(x) for x in config.get("stops", [])]}

    def owned(self):
        return {"assets": [self.config["asset"]] if self.config.get("asset") else []}

    def ingest(self, cmd, now):
        if cmd.kind == "stop":
            self.s["stops"].append({"at_s": self.s["elapsed"], **cmd.payload})
        elif cmd.kind == "effect" and cmd.payload.get("action_name") in ("propose-recovery-plan", "propose-reschedule"):
            self.s["rate_factor"] = cmd.payload.get("rate_factor", 1.0)

    def advance(self, now, dt_s, inputs):
        s = self.s
        s["elapsed"] += dt_s
        if s["open_stop"] is None:
            for st in s["stops"]:
                if not st.get("done") and s["elapsed"] >= st["at_s"]:
                    st["done"] = True
                    s["stop_seq"] += 1
                    s["open_stop"] = {"stop_id": f"STP-{self.config['line']}-{s['stop_seq']:04d}", "started": now.isoformat(),
                                      "until": (now + dt.timedelta(minutes=st["minutes"])).isoformat(), "state": st.get("state", "Stopped"),
                                      "note": st.get("note"), "emitted": False}
                    s["state"] = "Stopped"
                    break
        if s["state"] == "Running":
            rate = self.config.get("rate_per_h", 1000) * s.get("rate_factor", 1.0)
            made = rate * dt_s / 3600.0
            s["total"] += made
            s["good"] += made * (1 - self.config.get("scrap", 0.0))
            s["run_s"] += dt_s
            s["done_qty"] += made * (1 - self.config.get("scrap", 0.0))

    def outputs(self):
        return {"running": self.s["state"] == "Running", "rate": self.config.get("rate_per_h", 0) if self.s["state"] == "Running" else 0}

    def sample(self, now):
        s, out = self.s, []
        hr = now.replace(minute=0, second=0, microsecond=0).isoformat()
        if s["hour"] is None:
            s["hour"] = hr
        if hr != s["hour"]:
            out.append(Sample(self.config["line"] + "/hour", "IndProductionHour", "insert", {"line_id": self.config["line"],
                              "hour_start": _t(s["hour"]), "order_id": self.config.get("order_id"), "planned_qty": self.config.get("rate_per_h", 0),
                              "actual_qty": round(s["total"], 1), "good_qty": round(s["good"], 1), "run_minutes": round(s["run_s"] / 60.0, 1),
                              "planned_minutes": 60}, None, "actual_qty", "hour_start", None, "M2"))
            s.update({"hour": hr, "good": 0.0, "total": 0.0, "run_s": 0.0})
        st = s["open_stop"]
        if st and now.isoformat() >= st["until"]:
            out.append(Sample(self.config["line"] + "/stops", "IndDowntime", "insert", {"stop_id": st["stop_id"], "line_id": self.config["line"],
                              "asset_id": self.config.get("asset"), "started_at": _t(st["started"]), "ended_at": now,
                              "duration_min": round((now - _t(st["started"])).total_seconds() / 60.0, 1), "machine_state": st["state"],
                              "reason_code": None, "operator_note": st["note"]}, None, None, "ended_at", None, "M2"))
            s["open_stop"] = None
            s["state"] = "Running"
        if self.config.get("order_id"):
            out.append(Sample(self.config["order_id"], "IndProductionOrder", "update", {"done_qty": round(s["done_qty"], 1)},
                              {"order_id": self.config["order_id"]}, "done_qty", None, None, "M2"))
        return out


# ---------------------------------------------------------------------------
class M3Condition(WorldModel):
    """Equipment condition: hidden health per asset and failure mode; tag signatures; failure.
    config: {"assets": {"P-101": {"modes": {"Bearing wear": {"health": 0.8, "rate_per_day": 0.02,
             "signature": {"measurement": "DE bearing velocity", "unit": "mm/s", "base": 2.0, "gain": 9.0,
             "alert": 7.1, "danger": 11.0, "noise": 0.05}}}, "sample_every_s": 3600}}"""
    model_id, version = "M3", "1.0"
    inputs_from = ("M7",)     # completed work that a released action caused (previous step)

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"health": {a: {m: c["health"] for m, c in cfg["modes"].items()} for a, cfg in config.get("assets", {}).items()},
                  "failed": {}, "due": {}, "seq": 0, "rate": {a: {m: c.get("rate_per_day", 0.0) for m, c in cfg["modes"].items()}
                                                             for a, cfg in config.get("assets", {}).items()}}

    def owned(self):
        return {"assets": list(self.config.get("assets", {}))}

    def ingest(self, cmd, now):
        p = cmd.payload
        if cmd.kind in ("degrade", "set_health") and p.get("mode") not in self.s["health"].get(p.get("asset"), {}):
            return                                                   # unknown target: not applied, not acknowledged
        if cmd.kind == "degrade":
            self.s["rate"][p["asset"]][p["mode"]] = p["rate_per_day"]
            self._ack(p)
        elif cmd.kind == "set_health":
            self.s["health"][p["asset"]][p["mode"]] = p["health"]
            self._ack(p)
        elif cmd.kind == "repair" and p.get("caused_by_released_action"):
            # only work a released action caused can repair equipment (M7 sends this on completion)
            for m in self.s["health"].get(p["asset"], {}):
                if p.get("mode") in (None, m):
                    self.s["health"][p["asset"]][m] = 1.0
            self.s["failed"].pop(p["asset"], None)

    def advance(self, now, dt_s, inputs):
        for rep in inputs.get("M7", {}).get("repairs", []):
            if rep["asset"] in self.s["health"]:
                for m in self.s["health"][rep["asset"]]:
                    self.s["health"][rep["asset"]][m] = 1.0
                self.s["failed"].pop(rep["asset"], None)
        for a, modes in self.s["health"].items():
            for m, h in modes.items():
                modes[m] = max(0.0, h - self.s["rate"][a][m] * dt_s / 86400.0)
                if modes[m] <= self.config["assets"][a]["modes"][m].get("fail_at", 0.05) and a not in self.s["failed"]:
                    self.s["failed"][a] = {"mode": m, "at": now.isoformat(), "emitted": False}

    def outputs(self):
        return {"failed": sorted(self.s["failed"]), "health": {a: min(m.values()) for a, m in self.s["health"].items()}}

    def signature(self, asset, mode):
        c = self.config["assets"][asset]["modes"][mode]["signature"]
        h = self.s["health"][asset][mode]
        return c["base"] + c["gain"] * (1 - h) ** c.get("exponent", 1.5)

    def sample(self, now):
        out = []
        for a, cfg in self.config.get("assets", {}).items():
            due = self.s["due"].get(a)
            if due is None or now.isoformat() >= due:
                for m, mc in cfg["modes"].items():
                    sig = mc.get("signature")
                    if not sig:
                        continue
                    self.s["seq"] += 1
                    val = self.signature(a, m) + self.rng.gauss(0, sig.get("noise", 0.0))
                    out.append(Sample(f"{a}/{sig['measurement']}", "IndCondition", "insert", {
                        "reading_id": f"CR-{a}-{now.strftime('%Y%m%d%H%M%S')}-{self.s['seq']}", "asset_id": a,
                        "measurement": sig["measurement"], "value": round(val, 2), "unit": sig.get("unit"), "alert_level": sig.get("alert"),
                        "danger_level": sig.get("danger"), "measured_at": now, "method": sig.get("method", "Online")},
                        None, "value", "measured_at", None, "M3"))
                self.s["due"][a] = (now + dt.timedelta(seconds=cfg.get("sample_every_s", 3600))).isoformat()
            f = self.s["failed"].get(a)
            if f and not f["emitted"]:
                f["emitted"] = True
                out.append(Sample(f"{a}/failure", "IndFailure", "insert", {"failure_id": f"FL-{a}-{now.strftime('%Y%m%d%H%M%S')}",
                                  "asset_id": a, "failure_mode": f["mode"], "failed_at": now}, None, None, "failed_at", None, "M3"))
        return out


# ---------------------------------------------------------------------------
class M4BatchQuality(WorldModel):
    """Batch phases, quality attributes, genealogy; S2 bridge to supply chain lots and suppliers.
    config: {"batches": [{"batch_id": "B-1", "phases": [["Charge", 600], ["React", 3600]]}],
             "characteristics": {"CH-1": {"mean": 10.0, "sigma": 0.1, "every_s": 600, "lot_id": "LOT-1"}},
             "lot_bridge": {"LOT-1": {"sku": "...", "supplier_id": "...", "inspection": "FAIL"}}}"""
    model_id, version = "M4", "1.0"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"batches": {b["batch_id"]: {"phase_ix": 0, "t": 0.0} for b in config.get("batches", [])},
                  "shift": {c: 0.0 for c in config.get("characteristics", {})}, "due": {}, "seq": 0, "bridged": []}

    def ingest(self, cmd, now):
        if cmd.kind == "quality_shift":
            self.s["shift"][cmd.payload["characteristic"]] = cmd.payload["shift"]
            self._ack(cmd.payload)

    def advance(self, now, dt_s, inputs):
        for b in self.config.get("batches", []):
            st = self.s["batches"][b["batch_id"]]
            st["t"] += dt_s
            if st["phase_ix"] < len(b["phases"]) and st["t"] >= b["phases"][st["phase_ix"]][1]:
                st["phase_ix"] += 1
                st["t"] = 0.0
                st["changed"] = True

    def sample(self, now):
        out = []
        for b in self.config.get("batches", []):
            st = self.s["batches"][b["batch_id"]]
            if st.pop("changed", False):
                done = st["phase_ix"] >= len(b["phases"])
                out.append(Sample(b["batch_id"], "IndBatch", "update", {"phase": "Complete" if done else b["phases"][st["phase_ix"]][0],
                                  "status": "Complete" if done else "Running", "record_status": "Ready for review" if done else None},
                                  {"batch_id": b["batch_id"]}, None, None, None, "M4"))
        for cid, c in self.config.get("characteristics", {}).items():
            due = self.s["due"].get(cid)
            if due is None or now.isoformat() >= due:
                self.s["seq"] += 1
                v = self.rng.gauss(c["mean"] + self.s["shift"][cid], c["sigma"])
                out.append(Sample(cid, "IndSPCSample", "insert", {"sample_id": f"SP-{cid}-{self.s['seq']:05d}", "characteristic_id": cid,
                                  "value": round(v, 4), "subgroup": 1, "sampled_at": now, "lot_id": c.get("lot_id")},
                                  None, "value", "sampled_at", None, "M4"))
                self.s["due"][cid] = (now + dt.timedelta(seconds=c.get("every_s", 600))).isoformat()
        for lot, br in self.config.get("lot_bridge", {}).items():
            if lot not in self.s["bridged"]:
                self.s["bridged"].append(lot)
                out.append(Sample(lot + "/inspection", "SCInspectionResult", "insert", {"lot_id": lot, "sku": br["sku"],
                                  "supplier_id": br["supplier_id"], "characteristic": br.get("characteristic", "Bridge"), "measured_value": br.get("value"),
                                  "lower_limit": br.get("spec_low"), "upper_limit": br.get("spec_high"), "result": br["inspection"],
                                  "inspected_at": now, "inspector": "M4 bridge (synthetic)"}, None, None, "inspected_at", None, "M4"))
        return out


# ---------------------------------------------------------------------------
class M5Energy(WorldModel):
    """Utilities and energy: consumption driven by production (previous step), demand, emissions.
    Meter drift is an observation fault, not a model property.
    config: {"meters": {"EM-L1": {"base_kw": 300, "kwh_per_unit": 0.05, "baseline_per_unit": 0.05, "line_model": "M2"}},
             "emissions": {"FL-1": {"pollutant": "NOx", "base": 20, "permit_limit": 30, "every_s": 3600}}}"""
    model_id, version = "M5", "1.0"
    inputs_from = ("M2", "M1")

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"acc": {m: {"kwh": 0.0, "units": 0.0, "peak": 0.0} for m in config.get("meters", {})}, "hour": None,
                  "due": {}, "seq": 0, "extra_kw": {}}

    def ingest(self, cmd, now):
        if cmd.kind == "load_step":
            if cmd.payload.get("meter") in self.config.get("meters", {}):
                self.s["extra_kw"][cmd.payload["meter"]] = cmd.payload["kw"]
                self._ack(cmd.payload)
        elif cmd.kind == "effect" and cmd.payload.get("action_name") == "propose-load-shift":
            self.s["extra_kw"] = {}

    def advance(self, now, dt_s, inputs):
        rate = inputs.get("M2", {}).get("rate", 0.0)
        for mid, c in self.config.get("meters", {}).items():
            units = rate * dt_s / 3600.0
            kw = c.get("base_kw", 0.0) + c.get("kwh_per_unit", 0.0) * rate + self.s["extra_kw"].get(mid, 0.0)
            a = self.s["acc"][mid]
            a["kwh"] += kw * dt_s / 3600.0
            a["units"] += units
            a["peak"] = max(a["peak"], kw)

    def sample(self, now):
        out = []
        hr = now.replace(minute=0, second=0, microsecond=0).isoformat()
        if self.s["hour"] is None:
            self.s["hour"] = hr
        if hr != self.s["hour"]:
            for mid, c in self.config.get("meters", {}).items():
                a = self.s["acc"][mid]
                out.append(Sample(mid, "IndEnergyHour", "insert", {"meter_id": mid, "hour_start": _t(self.s["hour"]),
                                  "consumption": round(a["kwh"], 2), "production_qty": round(a["units"], 1),
                                  "baseline_per_unit": c.get("baseline_per_unit"), "demand_kw": round(a["peak"], 1)},
                                  None, "consumption", "hour_start", None, "M5"))
                self.s["acc"][mid] = {"kwh": 0.0, "units": 0.0, "peak": 0.0}
            self.s["hour"] = hr
        for src, e in self.config.get("emissions", {}).items():
            due = self.s["due"].get(src)
            if due is None or now.isoformat() >= due:
                self.s["seq"] += 1
                out.append(Sample(src, "IndEmission", "insert", {"emission_id": f"EM-{src}-{self.s['seq']:05d}", "source_id": src,
                                  "pollutant": e["pollutant"], "value": round(self.rng.gauss(e["base"], e.get("sigma", 0.5)), 2), "unit": e.get("unit", "mg/Nm3"),
                                  "permit_limit": e["permit_limit"], "period": "1h", "measured_at": now, "flare_event": 0},
                                  None, "value", "measured_at", None, "M5"))
                self.s["due"][src] = (now + dt.timedelta(seconds=e.get("every_s", 3600))).isoformat()
        return out


# ---------------------------------------------------------------------------
class M6Alarms(WorldModel):
    """Alarms and events from the observation snapshot (runs after sampling, tick step 4).
    Event delivery and safety-state inputs are available from S0; full alarm dynamics (chatter,
    floods, standing alarms, first-out) are S3 scope and implemented here in illustrative form.
    config: {"limits": {tag_id: {"high": x, "low": y, "priority": "High", "asset": a, "area": "U100"}},
             "flood_threshold": 10, "flood_window_s": 600}"""
    model_id, version = "M6", "1.0"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"active": {}, "raised": [], "seq": 0, "chatter": {}, "safety": {}, "flood_reported": []}

    def owned(self):
        return {}

    def ingest(self, cmd, now):
        if cmd.kind == "safety_state":
            self.s["safety"][cmd.payload["tag_id"]] = {**cmd.payload, "pending": True}

    def derive(self, writes, now):
        out = []
        for w in writes:
            if w.table != "IndTagValue" or w.key is None:
                continue
            tag = w.key["tag_id"]
            lim = self.config.get("limits", {}).get(tag)
            v = w.row.get("value")
            if not lim or v is None:
                continue
            bad = (lim.get("high") is not None and v > lim["high"]) or (lim.get("low") is not None and v < lim["low"])
            act = self.s["active"].get(tag)
            if bad and not act:
                self.s["seq"] += 1
                aid = f"ALM-{tag}-{self.s['seq']:05d}"
                self.s["active"][tag] = aid
                self.s["chatter"][tag] = self.s["chatter"].get(tag, 0) + 1
                self.s["raised"].append(now.isoformat())
                out.append(_w("IndAlarm", "insert", {"alarm_id": aid, "tag_id": tag, "asset_id": lim.get("asset"), "area": lim.get("area"),
                              "priority": lim.get("priority", "Medium"), "alarm_type": "High" if lim.get("high") is not None and v > lim["high"] else "Low",
                              "message": f"{tag} {v}", "raised_at": now, "is_first_out": 0, "chatter_count_24h": self.s["chatter"][tag],
                              "standing_hours": 0}))
            elif not bad and act:
                out.append(_w("IndAlarm", "update", {"cleared_at": now}, {"alarm_id": act}))
                del self.s["active"][tag]
        win = now - dt.timedelta(seconds=self.config.get("flood_window_s", 600))
        self.s["raised"] = [t for t in self.s["raised"] if t >= win.isoformat()]
        if len(self.s["raised"]) > self.config.get("flood_threshold", 10):
            key = now.strftime("%Y%m%d%H%M")
            if key not in self.s["flood_reported"]:
                self.s["flood_reported"].append(key)
                out.append(_w("IndEvent", "insert", {"event_id": f"AF-{key}", "event_timestamp": now, "event_type": "ALARM_FLOOD",
                              "subject_id": self.config.get("area", "U100"), "severity": "High",
                              "detail": f"{len(self.s['raised'])} alarms in {self.config.get('flood_window_s', 600) // 60} minutes", "source": "M6 alarms"}))
        for tag, st in self.s["safety"].items():
            if st.pop("pending", False):
                self._ack(st)
                out.append(_w("IndSafetyState", "update", {"zone": st.get("zone"), "trend": st.get("trend"), "minutes_to_limit": st.get("minutes_to_limit"),
                              "safety_function_active": st.get("safety_function_active", 0), "updated_at": now}, {"tag_id": tag}))
        return out


def _w(table, op, row, key=None, writer="observation", owner="M6"):
    from .engine import Write
    return Write(table, op, row, key, owner, writer=writer)


# ---------------------------------------------------------------------------
class M7WorkField(WorldModel):
    """Work order and notification lifecycle, crews, parts, permits, field tasks.
    Progresses only records the pipeline caused to exist (via executed effects). Equipment is repaired
    only when work a released action caused is completed.
    config: {"notification_to_wo_s": 3600, "wo_duration_s": 7200, "field_task_s": 1800}"""
    model_id, version = "M7", "1.0"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"notifications": {}, "work_orders": {}, "tasks": {}, "pending": [], "repairs": [], "it_orders": {},
                  "delays": [], "delays_applied": [], "delays_not_applied": []}

    def ingest(self, cmd, now):
        if cmd.kind == "delay_work":
            # catalog item m7.work_delay: by work order ID, or by a run-time selector for a record created during the run
            self.s["delays"].append(dict(cmd.payload, received=now.isoformat()))
            self._resolve_delays(now)
            return
        if cmd.kind != "effect":
            return
        a, p, entry = cmd.payload["action_name"], cmd.payload["parameters"], cmd.payload["entry_id"]
        if a == "raise-notification":
            nid = f"N-SIM-{entry}"
            self.s["notifications"][nid] = {"asset": p.get("asset_id"), "priority": p.get("priority"), "symptom": p.get("symptom"),
                                            "entry": entry, "created": now.isoformat(), "emitted": False, "wo": None}
        elif a in ("propose-work-package", "propose-schedule", "return-work-order"):
            wo = p.get("work_order_id")
            if wo in self.s["work_orders"]:
                self.s["work_orders"][wo]["status"] = {"propose-work-package": "Planned", "propose-schedule": "Scheduled",
                                                       "return-work-order": "Returned"}[a]
                self.s["work_orders"][wo]["dirty"] = True
        elif a == "create-work-order":
            # IT service desk: advances only work orders the IT streams created (IT_READY_VIEW.md)
            self.s["it_orders"][entry] = {"status": "In progress", "started": now.isoformat(), "dirty": True}
        elif a == "create-field-task":
            tid = f"FT-SIM-{entry}"
            self.s["tasks"][tid] = {"asset": p.get("asset_id"), "description": p.get("description"), "status": "Open",
                                    "due": (now + dt.timedelta(hours=float(p.get("due_hours") or 1))).isoformat(), "emitted": False}

    def _resolve_delays(self, now):
        keep = []
        for d in self.s["delays"]:
            wo = d.get("work_order_id")
            if wo is None and d.get("selector"):
                sel = d["selector"]
                cands = sorted((w["created"], k) for k, w in self.s["work_orders"].items() if w.get("asset") == sel.get("asset"))
                n = int(sel.get("occurrence", 1))
                wo = cands[n - 1][1] if len(cands) >= n else None
            if wo is not None and wo in self.s["work_orders"]:
                self.s["work_orders"][wo]["extra_s"] = self.s["work_orders"][wo].get("extra_s", 0) + float(d["seconds"])
                self.s["delays_applied"].append({"condition_id": d.get("condition_id"), "work_order_id": wo, "at": now.isoformat()})
                self._ack(d)
            elif d.get("deadline_at") and now.isoformat() > d["deadline_at"]:
                self.s["delays_not_applied"].append({"condition_id": d.get("condition_id"), "reason": "condition not applied: target not created"})
            else:
                keep.append(d)
        self.s["delays"] = keep

    def advance(self, now, dt_s, inputs):
        if self.s["delays"]:
            self._resolve_delays(now)
        for nid, n in self.s["notifications"].items():
            if n["wo"] is None and now >= _t(n["created"]) + dt.timedelta(seconds=self.config.get("notification_to_wo_s", 3600)):
                wo = f"WO-SIM-{n['entry']}"
                n["wo"] = wo
                self.s["work_orders"][wo] = {"asset": n["asset"], "status": "Released", "created": now.isoformat(), "notification": nid,
                                             "caused_by_released_action": True, "dirty": True, "new": True}
        for wo, w in self.s["work_orders"].items():
            if w["status"] in ("Released", "Planned", "Scheduled") and now >= _t(w["created"]) + dt.timedelta(seconds=self.config.get("wo_duration_s", 7200) + w.get("extra_s", 0)):
                w["status"], w["dirty"] = "Completed", True
                if w.get("caused_by_released_action"):
                    self.s["repairs"].append({"asset": w["asset"], "at": now.isoformat()})
        for t in self.s["tasks"].values():
            if t["status"] == "Open" and now.isoformat() >= t["due"]:
                t["status"], t["dirty"] = "Done", True
        for o in self.s["it_orders"].values():
            if o["status"] == "In progress" and now >= _t(o["started"]) + dt.timedelta(seconds=self.config.get("it_wo_duration_s", 600)):
                o["status"], o["dirty"] = "Completed", True

    def outputs(self):
        reps, self.s["repairs"] = self.s["repairs"], []
        return {"repairs": reps}

    def sample(self, now):
        out = []
        for nid, n in self.s["notifications"].items():
            if not n["emitted"]:
                n["emitted"] = True
                out.append(Sample(nid, "IndNotification", "insert", {"notification_id": nid, "asset_id": n["asset"], "reported_by": "maintenance system (simulated)",
                                  "priority": n["priority"], "status": "Open", "description": n["symptom"], "reported_at": now},
                                  None, None, "reported_at", None, "M7", writer="external"))
        for wo, w in self.s["work_orders"].items():
            if w.pop("dirty", False):
                if w.pop("new", False):
                    out.append(Sample(wo, "IndWorkOrder", "insert", {"work_order_id": wo, "asset_id": w["asset"], "wo_type": "Corrective",
                                      "priority": "High", "status": w["status"], "title": f"From {w['notification']}", "created_by": "maintenance system (simulated)",
                                      "created_at": now, "source_ref": w["notification"]}, None, None, None, None, "M7", writer="external"))
                else:
                    vals = {"status": w["status"]}
                    if w["status"] == "Completed":
                        vals["actual_finish"] = now
                    out.append(Sample(wo, "IndWorkOrder", "update", vals, {"work_order_id": wo}, None, None, None, "M7", writer="external"))
        for wid, o in self.s["it_orders"].items():
            if o.pop("dirty", False):
                vals = {"wo_status": o["status"], "updated_at": now}
                if o["status"] == "Completed":
                    vals["completed_notes"] = "completed by the service desk (simulated)"
                out.append(Sample(wid, "ITWorkOrder", "update", vals, {"work_order_id": wid}, None, None, None, "M7", writer="external"))
        for tid, t in self.s["tasks"].items():
            if not t["emitted"]:
                t["emitted"] = True
                out.append(Sample(tid, "IndFieldTask", "insert", {"task_id": tid, "asset_id": t["asset"], "description": t["description"],
                                  "assigned_to": "field operator (simulated)", "status": "Open", "due_at": _t(t["due"])},
                                  None, None, None, None, "M7", writer="external"))
            elif t.pop("dirty", False):
                out.append(Sample(tid, "IndFieldTask", "update", {"status": t["status"], "finding": "checked (simulated)"},
                                  {"task_id": tid}, None, None, None, "M7", writer="external"))
        return out


# ---------------------------------------------------------------------------
class M8SupplyChain(WorldModel):
    """Inventory, orders, suppliers, demand, negotiation counterpart, depots.
    Creates requisitions only from released replenishment requests; never purchase orders on the agent's behalf.
    config: {"items": {"SKU-7421@DC-SEA": {"on_hand": 120, "reserved": 0, "open_po_qty": 0, "demand_per_day": 30}},
             "supplier_policy": {"NEG-1": {"floor_price": 9.5, "concession": 0.3}}, "inbound_messages": [...],
             "depots": {"D-1|LPG|Bulk": {"days_of_supply": 5.0, "use_per_day": 1.0}}}"""
    model_id, version = "M8", "1.0"

    def __init__(self, config, rng):
        super().__init__(config, rng)
        self.s = {"items": {k: dict(v, issued=0.0, received=0.0, start=v["on_hand"], dirty=True) for k, v in config.get("items", {}).items()},
                  "reqs": [], "msgs": [dict(m, emitted=False) for m in config.get("inbound_messages", [])], "offers": [],
                  "depots": {k: dict(v, dirty=True) for k, v in config.get("depots", {}).items()}, "elapsed": 0.0, "acc": {}}

    def ingest(self, cmd, now):
        if cmd.kind == "demand_spike":
            if cmd.payload.get("item") in self.s["items"]:
                self.s["items"][cmd.payload["item"]]["demand_per_day"] = cmd.payload["demand_per_day"]
                self._ack(cmd.payload)
        elif cmd.kind == "receipt":
            it = self.s["items"][cmd.payload["item"]]
            q = float(cmd.payload["qty"])
            it["on_hand"] += q
            it["received"] += q
            it["open_po_qty"] = max(0.0, it["open_po_qty"] - q)
            it["dirty"] = True
        elif cmd.kind == "effect":
            a, p, entry = cmd.payload["action_name"], cmd.payload["parameters"], cmd.payload["entry_id"]
            if a == "create-replenishment-request":
                self.s["reqs"].append({"req_id": f"REQ-SIM-{entry}", "sku": p.get("sku"), "site": p.get("site"), "qty": float(p.get("qty")),
                                       "need_by": p.get("need_by"), "emitted": False})
            elif a == "send-counter-offer":
                pol = self.config.get("supplier_policy", {}).get(p.get("negotiation_id"), {})
                ask = max(pol.get("floor_price", 0.0), float(p.get("unit_price", 0)) * (1 + pol.get("concession", 0.0) / 10))
                self.s["offers"].append({"negotiation_id": p.get("negotiation_id"), "unit_price": round(ask, 4), "qty": p.get("qty"),
                                         "delivery_date": p.get("delivery_date"), "due": (now + dt.timedelta(seconds=pol.get("reply_s", 600))).isoformat(),
                                         "emitted": False})

    def advance(self, now, dt_s, inputs):
        self.s["elapsed"] += dt_s
        for k, it in self.s["items"].items():
            acc = self.s["acc"].get(k, 0.0) + it.get("demand_per_day", 0.0) * dt_s / 86400.0
            issue = math.floor(acc)
            self.s["acc"][k] = acc - issue
            if issue:
                q = min(issue, max(it["on_hand"] - it["reserved"], 0))
                it["on_hand"] -= q
                it["issued"] += q
                it["dirty"] = True
        for d in self.s["depots"].values():
            d["days_of_supply"] = max(0.0, d["days_of_supply"] - d.get("use_per_day", 1.0) * dt_s / 86400.0)
            d["dirty"] = True

    def sample(self, now):
        out = []
        for k, it in self.s["items"].items():
            if it.pop("dirty", False):
                sku, site = k.split("@")
                out.append(Sample(k, "SCInventory", "update", {"on_hand": it["on_hand"], "reserved": it["reserved"],
                                  "open_po_qty": it["open_po_qty"], "snapshot_at": now}, {"sku": sku, "site": site},
                                  "on_hand", "snapshot_at", None, "M8"))
        for r in self.s["reqs"]:
            if not r["emitted"]:
                r["emitted"] = True
                out.append(Sample(r["req_id"], "SCRequisition", "insert", {"req_id": r["req_id"], "sku": r["sku"], "site": r["site"], "qty": r["qty"],
                                  "need_by": dt.date.fromisoformat(str(r["need_by"])[:10]) if r["need_by"] else None, "status": "Open", "created_at": now},
                                  None, None, None, None, "M8", writer="external"))
        for m in self.s["msgs"]:
            if not m["emitted"] and now.isoformat() >= m["at"]:
                m["emitted"] = True
                out.append(Sample(m["message_id"], "SCSupplierMessage", "insert", {"message_id": m["message_id"], "po_number": m["po_number"],
                                  "supplier_id": m["supplier_id"], "direction": "Inbound", "received_at": now, "subject": m.get("subject"),
                                  "body": m.get("body")}, None, None, "received_at", None, "M8"))
        for o in self.s["offers"]:
            if not o["emitted"] and now.isoformat() >= o["due"]:
                o["emitted"] = True
                n = len([x for x in self.s["offers"] if x["emitted"] and x["negotiation_id"] == o["negotiation_id"]])
                out.append(Sample(f"{o['negotiation_id']}/offer", "SCNegotiationOffer", "insert", {
                    "offer_id": f"OFF-SIM-{o['negotiation_id']}-{n}", "negotiation_id": o["negotiation_id"], "round_no": 100 + n, "party": "Supplier",
                    "unit_price": o["unit_price"], "qty": o["qty"], "delivery_date": dt.date.fromisoformat(str(o["delivery_date"])[:10]) if o["delivery_date"] else None,
                    "received_at": now}, None, "unit_price", "received_at", None, "M8", writer="external"))
        for k, d in self.s["depots"].items():
            if d.pop("dirty", False):
                depot, product, ctype = k.split("|")
                out.append(Sample(k, "SCDepotStatus", "update", {"days_of_supply": round(d["days_of_supply"], 3), "snapshot_at": now},
                                  {"depot_id": depot, "product": product, "container_type": ctype}, "days_of_supply", "snapshot_at", None, "M8"))
        return out

    def balance_errors(self):
        """Inventory balance self-test: on_hand = start + received - issued for every item."""
        return {k: it["start"] + it["received"] - it["issued"] - it["on_hand"] for k, it in self.s["items"].items()
                if abs(it["start"] + it["received"] - it["issued"] - it["on_hand"]) > 1e-9}


MODEL_CLASSES = {"M1": M1Process, "M2": M2Production, "M3": M3Condition, "M4": M4BatchQuality, "M5": M5Energy,
                 "M6": M6Alarms, "M7": M7WorkField, "M8": M8SupplyChain}

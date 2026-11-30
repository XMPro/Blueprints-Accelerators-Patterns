"""Isolated test database port.

`MemoryDatabase` is the offline stand-in for the isolated SQL Server test database of the reference
XMPro environment. It enforces the foundation DDL's tables, columns and primary keys, the field
ownership contract, and records every write (who, when, what) for the evidence chain. Package
triggers and procedures are attached by the pipeline double (xmsim.pipeline); in the reference
environment they are the library's own T-SQL.

`TsqlWriter` renders the same writes as parameterized T-SQL for the simulator's SQL Write blocks
(AllowTriggers=true) in XMPro. It is generated and unit-checked for shape only: it has not been run
against SQL Server here.
"""
from __future__ import annotations

import copy
import datetime as dt
import json
import uuid
from dataclasses import dataclass, field

from .ownership import Contract


class DbError(Exception):
    pass


class OwnershipError(DbError):
    pass


def jsonable(v):
    if isinstance(v, dt.datetime):
        return {"$dt": v.isoformat()}
    if isinstance(v, dt.date):
        return {"$d": v.isoformat()}
    if isinstance(v, dict):
        return {k: jsonable(x) for k, x in v.items()}
    if isinstance(v, (list, tuple)):
        return [jsonable(x) for x in v]
    return v


def unjson(v):
    if isinstance(v, dict):
        if "$dt" in v:
            return dt.datetime.fromisoformat(v["$dt"])
        if "$d" in v:
            return dt.date.fromisoformat(v["$d"])
        return {k: unjson(x) for k, x in v.items()}
    if isinstance(v, list):
        return [unjson(x) for x in v]
    return v


@dataclass
class WriteRecord:
    seq: int
    at: str
    writer: str
    table: str
    op: str
    key: tuple
    columns: tuple
    stage: str


class MemoryDatabase:
    def __init__(self, schema: dict, clock, contract: Contract | None = None, strict: bool = True):
        self.schema = schema
        self.clock = clock
        self.contract = contract
        self.strict = strict
        self.stage = "bootstrap"
        self.tables: dict[str, dict] = {t: {} for t in schema}
        self.identity: dict[str, int] = {}
        self.after_insert: dict[str, list] = {}
        self.after_update: dict[str, list] = {}
        self.log: list[WriteRecord] = []
        self.denied: dict[str, set] = {}       # principal -> tables it may not read (offline access model)
        self._seq = 0
        self._trigger_depth = 0

    # -- schema helpers -----------------------------------------------------
    def _t(self, table):
        if table not in self.schema:
            raise DbError(f"unknown table {table}")
        return self.schema[table]

    def _key(self, table, row):
        t = self._t(table)
        return tuple(row.get(k) for k in t.key)

    def _default(self, col):
        d = col.default
        if d is None:
            return None
        d = d.strip("()") if d.startswith("(") and d.endswith(")") and d.count("(") == 1 else d
        u = d.upper()
        if u.startswith("SYSUTCDATETIME"):
            return self.clock.now()
        if u.startswith("NEWID"):
            return str(uuid.uuid4())
        if d.startswith("'"):
            return d.strip("'")
        try:
            return int(d)
        except ValueError:
            try:
                return float(d)
            except ValueError:
                return None

    def _computed(self, table, row):
        for c in self._t(table).columns.values():
            if c.computed:
                a, _, b = c.computed.partition("-")
                try:
                    row[c.name] = (row.get(a.strip()) or 0) - (row.get(b.strip()) or 0)
                except TypeError:
                    row[c.name] = None

    # -- writes -------------------------------------------------------------
    def _record(self, writer, table, op, key, columns):
        self._seq += 1
        self.log.append(WriteRecord(self._seq, self.clock.now().isoformat(), writer, table, op, key, tuple(columns), self.stage))

    def _own(self, writer, table, columns, op):
        if self.contract is None or self._trigger_depth > 0 and writer == "pipeline":
            return
        v = self.contract.check(writer, table, columns, op, self.stage)
        if v and self.strict:
            raise OwnershipError(v.reason + f" (writer {writer})")

    def insert(self, table: str, row: dict, writer: str) -> dict:
        t = self._t(table)
        unknown = [c for c in row if c not in t.columns]
        if unknown:
            raise DbError(f"{table}: unknown columns {unknown}")
        self._own(writer, table, [c for c in row] or ["*"], "insert")
        full = {}
        for c in t.columns.values():
            if c.name in row:
                full[c.name] = row[c.name]
            elif c.identity:
                self.identity[table] = self.identity.get(table, 0) + 1
                full[c.name] = self.identity[table]
            else:
                full[c.name] = self._default(c)
            if full[c.name] is None and not c.nullable and not c.computed:
                raise DbError(f"{table}.{c.name} cannot be NULL")
        self._computed(table, full)
        key = self._key(table, full)
        if key in self.tables[table]:
            raise DbError(f"{table}: duplicate key {key}")
        self.tables[table][key] = full
        self._record(writer, table, "insert", key, row.keys())
        self._fire(self.after_insert, table, [full], writer)
        return full

    def update(self, table: str, where, values: dict, writer: str) -> list[dict]:
        t = self._t(table)
        unknown = [c for c in values if c not in t.columns]
        if unknown:
            raise DbError(f"{table}: unknown columns {unknown}")
        rows = self.select(table, where)
        if not rows:
            return []
        self._own(writer, table, list(values), "update")
        changed = []
        for r in rows:
            old = dict(r)
            r.update(values)
            self._computed(table, r)
            changed.append((old, r))
            self._record(writer, table, "update", self._key(table, r), values.keys())
        self._fire(self.after_update, table, changed, writer)
        return [r for _, r in changed]

    def delete(self, table: str, where, writer: str) -> int:
        rows = self.select(table, where)
        self._own(writer, table, ["*"], "update")
        for r in rows:
            k = self._key(table, r)
            del self.tables[table][k]
            self._record(writer, table, "delete", k, ())
        return len(rows)

    def _fire(self, hooks, table, payload, writer):
        for fn in hooks.get(table, []):
            self._trigger_depth += 1
            try:
                fn(self, payload, writer)
            finally:
                self._trigger_depth -= 1

    def on_insert(self, table, fn):
        self.after_insert.setdefault(table, []).append(fn)

    def on_update(self, table, fn):
        self.after_update.setdefault(table, []).append(fn)

    # -- reads --------------------------------------------------------------
    def select(self, table: str, where=None) -> list[dict]:
        rows = self.tables[self._t(table).name].values()
        if where is None:
            return list(rows)
        if callable(where):
            return [r for r in rows if where(r)]
        return [r for r in rows if all(r.get(k) == v for k, v in where.items())]

    def get(self, table: str, **key) -> dict | None:
        rs = self.select(table, key)
        return rs[0] if rs else None

    def exists(self, table, where=None) -> bool:
        return bool(self.select(table, where))

    # -- snapshots ----------------------------------------------------------
    def snapshot(self) -> dict:
        return {"tables": {t: [jsonable(r) for r in rows.values()] for t, rows in self.tables.items() if rows},
                "identity": dict(self.identity), "seq": self._seq, "stage": self.stage}

    def restore(self, snap: dict):
        self.tables = {t: {} for t in self.schema}
        for t, rows in snap["tables"].items():
            for r in rows:
                r = unjson(r)
                self.tables[t][self._key(t, r)] = r
        self.identity = dict(snap["identity"])
        self._seq = snap["seq"]
        self.stage = snap["stage"]

    def content_hash(self, tables=None) -> str:
        import hashlib
        h = hashlib.sha256()
        for t in sorted(tables or self.tables):
            for r in sorted(self.tables[t].values(), key=lambda r: json.dumps(jsonable(self._key(t, r)), default=str)):
                h.update(json.dumps(jsonable(r), sort_keys=True, default=str).encode())
        return h.hexdigest()


class TsqlWriter:
    """Parameterized T-SQL for the simulator's SQL Write blocks in XMPro (shape only; not executed here)."""

    @staticmethod
    def insert(table: str, row: dict) -> tuple[str, list]:
        cols = list(row)
        sql = f"INSERT INTO dbo.{table} ({', '.join(cols)}) VALUES ({', '.join('?' for _ in cols)});"
        return sql, [row[c] for c in cols]

    @staticmethod
    def update(table: str, key: dict, values: dict) -> tuple[str, list]:
        sets = ", ".join(f"{c} = ?" for c in values)
        wh = " AND ".join(f"{c} = ?" for c in key)
        return f"UPDATE dbo.{table} SET {sets} WHERE {wh};", list(values.values()) + list(key.values())

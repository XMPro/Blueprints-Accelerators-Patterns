"""Command line for the boiler audit service.

    xm-boiler-audit run <historian.csv|.parquet> --config <audit.json> --asset-id BLR-1 --out <folder> [--write] [--review-from-db]
    xm-boiler-audit reviews [--asset-id BLR-1] [--dry-run]
    xm-boiler-audit simulate --out <folder> --seed 7

`run` runs the boiler audit unchanged (its HTML report, findings.csv, interval_results.parquet and
run_record.json), then writes the I75 rows as i75_tables.sql and i75_rows.json. With --write it also
runs the SQL on the agent database (connection from XM_SQL_* environment variables). With
--review-from-db the drawing review comes from the confirmed drawing reviews in the database instead of
the configuration (with --write, the asset's approved reviews are confirmed first).
`reviews` confirms approved drawing reviews (propose-drawing-review) waiting for the site integration.
`simulate` writes the audit's simulated 90-day boiler with its answer key in truth/."""
from __future__ import annotations

import argparse
from pathlib import Path

from boiler_audit import __version__ as AUDIT_VERSION
from boiler_audit import cli as audit_cli

from . import __version__, drawing_review, sql, tables


def _review_from_db(asset_id: str, confirm: bool) -> dict | None:
    db = sql.Db()
    try:
        if confirm:
            _print_receipts(drawing_review.confirm_ready(db, asset_id))
        review, notes = drawing_review.load(db, asset_id)
    finally:
        db.close()
    for n in notes:
        print(f"Drawing review: {n}")
    if review:
        print(f"Drawing review: {review['source']}, {len(review['items'])} items")
    return review


def _print_receipts(results: list[dict]) -> None:
    for r in results:
        line = f"{r['entry_id']}: {r['receipt']} ({r['state']}) {r['detail']}"
        print(line + (f" [{r['note']}]" if r.get("note") else ""))


def run(args: argparse.Namespace) -> dict:
    from boiler_audit.analysis import analyze
    from boiler_audit.capital import recommendations, validate
    from boiler_audit.report import write_outputs

    # The same steps as the audit's own `audit` command, so its outputs are unchanged.
    config = audit_cli._config(args.config, args.annual_hours, args.price_per_mmbtu, args.hhv_btu_scf)
    if getattr(args, "review_from_db", False):   # the approved review replaces any in the configuration
        config["pid_review"] = _review_from_db(args.asset_id, confirm=args.write)
    review = validate(config.get("pid_review"))
    data = audit_cli.read_input(args.input, config)
    for k in ("hhv_btu_scf", "price_per_mmbtu", "co2_kg_per_mmbtu", "annual_hours"):
        config.setdefault(k, None)   # unsupplied inputs stay missing, never defaulted
    record = audit_cli._inputs(args.input, config, data)
    intervals, findings, summary = analyze(data, config)
    record["capital_improvements"] = recommendations(review, findings)
    write_outputs(args.out, intervals, findings, summary, record)

    record["summary"] = summary
    last = summary.get("last_timestamp", "")[:10].replace("-", "")
    audit_id = args.audit_id or f"BA-{args.asset_id}-{last}"
    rows = tables.build(record, findings, intervals, asset_id=args.asset_id, audit_id=audit_id,
                        calculated_at=sql.utc_now(), method_ref=f"boiler-audit {AUDIT_VERSION}; xm-boiler-audit {__version__}")
    script = sql.render(rows)
    (args.out / "i75_tables.sql").write_text(script, encoding="utf-8")
    (args.out / "i75_rows.json").write_text(tables.to_json(rows), encoding="utf-8")
    if args.write:
        sql.write(script)
    a = rows["audit"]
    kinds = {}
    for r in rows["findings"]:
        kinds[r["finding_kind"]] = kinds.get(r["finding_kind"], 0) + 1
    print(f"Audit {audit_id} for {args.asset_id}: excess {a['excess_mmbtu'] if a['excess_mmbtu'] is not None else 'not calculated'} MMBtu, "
          f"uncertainty {a['uncertainty_mmbtu']}; findings {kinds}")
    print(f"Rows: {args.out / 'i75_tables.sql'}" + (" (written to the database)" if args.write else ""))
    return rows


def main(argv: list[str] | None = None) -> int:
    import sys
    argv = list(sys.argv[1:] if argv is None else argv)
    if argv[:1] == ["simulate"]:   # passed through unchanged to the audit's simulator
        return audit_cli.main(argv)
    p = argparse.ArgumentParser(prog="xm-boiler-audit", description=__doc__.split("\n\n")[0])
    sub = p.add_subparsers(dest="command", required=True)
    r = sub.add_parser("run", help="run an audit and write the I75 rows")
    r.add_argument("input", type=Path, help="historian export, CSV or Parquet")
    r.add_argument("--config", type=Path, required=True, help="audit configuration JSON (tag map, baseline, gas basis, drawing review)")
    r.add_argument("--asset-id", required=True, help="the boiler's asset ID in dbo.IndAsset, e.g. BLR-1")
    r.add_argument("--audit-id", help="audit ID (default BA-<asset>-<last date>)")
    r.add_argument("--out", type=Path, required=True, help="output folder")
    r.add_argument("--write", action="store_true", help="also run the SQL on the agent database (XM_SQL_* variables)")
    r.add_argument("--review-from-db", action="store_true",
                   help="take the drawing review from the confirmed drawing reviews in the database, not the configuration")
    r.add_argument("--annual-hours", type=float)
    r.add_argument("--price-per-mmbtu", type=float)
    r.add_argument("--hhv-btu-scf", type=float)
    v = sub.add_parser("reviews", help="confirm approved drawing reviews waiting for the site integration")
    v.add_argument("--asset-id", help="only this asset's reviews")
    v.add_argument("--dry-run", action="store_true", help="check and print, write no receipt")
    sub.add_parser("simulate", help="write the simulated 90-day boiler and its answer key (options: --out, --seed)")
    args = p.parse_args(argv)
    if args.command == "reviews":
        db = sql.Db()
        try:
            results = drawing_review.confirm_ready(db, args.asset_id, args.dry_run)
        finally:
            db.close()
        _print_receipts(results)
        print(f"{len(results)} approved drawing review(s) " + ("checked" if args.dry_run else "receipted"))
        return 0
    run(args)
    return 0

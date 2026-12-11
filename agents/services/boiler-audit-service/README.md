# Boiler audit service

Runs an efficiency audit of one fired steam boiler from a historian export and writes the two tables the **Boiler Efficiency Audit Advisor (I75)** reads, plus the `PERFORMANCE_CALC` event that starts it. It is the "boiler audit service" named in `BOILER_AUDIT_CONTRACT.md` in the industrial foundation.

The audit itself is Scott Duncan's [Boiler Energy Efficiency Audit](https://github.com/ScottDuncanAI/Boiler-Energy-Efficiency-Audit), an open-source, tested boiler audit (MIT; see [NOTICE.md](NOTICE.md)), used unchanged. This service adds two things: it turns the audit's outputs into the I75 rows, and it feeds the audit the drawing review the energy engineer approved for the **Energy Drawing Review Agent (I76)**. It copies figures and calculates none of its own; a figure the audit withheld stays empty.

## How it fits

```
I76 propose-drawing-review, approved ──> xm-boiler-audit reviews ──> CONFIRMED receipt
                                                                          │
historian export + audit.json ──> boiler audit (unchanged) <── pid_review ┘ (with --review-from-db)
                                         │
                                         └──> report, findings, intervals, run record
                                                                    │
                                              xm_boiler_audit ──────┘
                                                    │
                       dbo.IndBoilerAudit, dbo.IndBoilerAuditFinding, dbo.IndEvent (PERFORMANCE_CALC)
                                                    │
                       Boiler Audit Lookup (78), Boiler Audit Finding Lookup (79) ──> I75 report and checks
```

## Run it

Python 3.11 or later.

```bash
pip install ".[sql]"
xm-boiler-audit run historian.csv --config audit.json --asset-id BLR-1 --out out/
```

`out/` gets the audit's own outputs (`boiler_audit.html`, `findings.csv`, `interval_results.parquet`, `run_record.json`) and two more:

| File | What it is |
|---|---|
| `i75_tables.sql` | One T-SQL script: replaces the rows for this audit ID in one transaction and writes the event once. Safe to re-run |
| `i75_rows.json` | The same rows as JSON, for a site that loads them another way |

Add `--write` to run the script on the agent database as well. The connection comes from the environment, so no password is on a command line: `XM_SQL_SERVER`, `XM_SQL_PORT` (default 1433), `XM_SQL_DATABASE`, `XM_SQL_USER`, `XM_SQL_PASSWORD`. The audit ID defaults to `BA-<asset>-<last date>`; set `--audit-id` to choose it.

The asset ID must exist in `dbo.IndAsset`, or Boiler Audit Lookup cannot find the audit by boiler.

### In a container

```bash
docker build -t xm-boiler-audit .
docker run --rm -v "$PWD/data:/data" -e XM_SQL_SERVER -e XM_SQL_DATABASE -e XM_SQL_USER -e XM_SQL_PASSWORD \
  xm-boiler-audit run /data/historian.csv --config /data/audit.json --asset-id BLR-1 --out /data/out --write
```

Run it on a schedule that matches the audit period (for example monthly over the last 90 days), from whatever scheduler the site uses. A run publishes nothing on its own: I75 picks up the event.

## Configuration

`audit.json` is the audit's own configuration: the tag map with units, the baseline (healthy) period, the gas heating value, price, CO2 factor and operating hours, and the drawing review. The reference is [docs/audit/configuration.md](docs/audit/configuration.md); the drawing review checklist is [docs/audit/pid_review.md](docs/audit/pid_review.md). Start from [examples/site-config.example.json](examples/site-config.example.json). Leave out the price, CO2 factor or operating hours if the site does not know them: the figures that need them are then left empty, never guessed, and I75 says which input is missing.

The drawing review comes from one of two places. With `--review-from-db` it is the approved I76 review, described in the next section, and it replaces any `pid_review` in the configuration. Without it, a person enters `pid_review` in the configuration. The service does not read drawings.

## Drawing review from the database

The Energy Drawing Review Agent (I76) proposes `propose-drawing-review` for one drawing revision. An energy engineer approves it, and it then waits in `dbo.vw_IndActionReady` for the site integration. For this action the service is that integration.

```bash
xm-boiler-audit reviews [--asset-id BLR-1] [--dry-run]
```

`reviews` checks each approved drawing review and writes a receipt to `dbo.IndActionReceipt`, the same table Stream 53 writes. The receipt trigger then updates the request, writes the audit row and tells the agent:

| Receipt | When |
|---|---|
| `CONFIRMED` | The items read as `key=Status (evidence)` with known keys and statuses, and the drawing in `dbo.IndDocument` is still at the reviewed revision |
| `FAILED` | Anything else, with the reason in the detail, for example an unknown status or a drawing revised since the review |

Run it on a short schedule (every 15 minutes, say), so an approval is confirmed well within the outcome timeout. `--dry-run` prints what it would write.

```bash
xm-boiler-audit run historian.csv --config audit.json --asset-id BLR-1 --out out/ --review-from-db [--write]
```

`--review-from-db` builds `pid_review` from the confirmed reviews of the asset's drawings. With `--write`, the asset's approved reviews are confirmed first.

| Rule | Detail |
|---|---|
| Statuses | Shown, Not shown and Unclear become `present`, `not_shown` and `unclear` |
| Evidence | The text in brackets after each status; without it, the evidence points at the review |
| One review per drawing | The latest confirmed review, and only if it covers the drawing's current revision. An earlier revision's review is left out and the run says so |
| Several drawings | Each item takes the strongest status any drawing gives it: Shown, then Not shown, then Unclear. Its evidence names every drawing that reviewed it |
| No review | No capital options, and the run says so. The configuration's `pid_review` is not used as a fallback |

`source` names each drawing, revision and review, so the report reads "From a review of drawing PID-BLR1-001 rev C (approved drawing review ...)".

## What it writes

| Audit output | I75 row |
|---|---|
| Run record summary | One `IndBoilerAudit` row: period, efficiency, excess gas and energy, uncertainty, cost, CO2, hours compared and left out, annual scenario, and the assumptions used |
| Interval results, baseline intervals | `baseline_start`, `baseline_end` and `baseline_efficiency_pct` (heat to steam over fuel, over the baseline intervals) |
| Findings: excess air, economizer, condensate, blowdown, combined, performance lead, load change | `Loss` rows, status `Quantified`, `Lead` or `Normal`, with the readings, the site instrument from the tag map, the check and the other explanations |
| Findings: load outside the baseline range, meter bias | `Data problem` rows, status `Excluded`, never valued |
| Gap minus quantified losses | One `Loss` row `Unexplained`: `Not established` when smaller than the audit's uncertainty, otherwise `Lead` |
| Capital improvements: recommended, unclear | `Capital option` rows, `Not shown` in priority order with the measured loss each addresses (`overlaps_with` names that loss: the same money, never added to it), or `Unclear` with a site check. Items the drawings show are not written |
| Losses that run at the same time | `overlaps_with` set, so they are never added |

## Tests

```bash
pip install ".[dev]"
pytest
```

`tests/test_drawing_review.py` checks the reading of approved reviews against a stand-in database: parsing, merging across drawings, the receipts, a revised drawing and the capital options that follow. `tests/test_tables.py` runs the audit on its own simulated 90-day boiler (five planted losses, a normal load change and a biased gas meter, with the answer key kept apart) and checks the rows: each planted loss is one quantified finding within 35% of the planted size, the load change and meter bias claim no saving, the parts add up to the headline, withheld inputs stay empty, the capital options follow the drawing review, and the SQL is one re-runnable script. `tests/vendor/` are the audit's own tests.

## Limits

- One natural-gas boiler in steady operation per audit. How closely the audit sized the planted losses on the simulated boiler is in [docs/audit/validation.md](docs/audit/validation.md).
- The result is only as good as the baseline period the site names as normal.
- Findings are leads for qualified site staff to check, not confirmed causes. Annual figures are scenarios, not forecasts.
- Not yet run inside an XMPro install or against a site's historian. Reading approved drawing reviews has been run on SQL Server 2022 against approved requests written directly, not yet through an approval in XMPro.

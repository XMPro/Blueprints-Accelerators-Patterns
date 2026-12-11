# Tags and configuration

The audit reads one JSON configuration file. It tells the scripts which historian column is which measurement, what units it is in, which period was healthy, and the gas, price and emissions basis. Start from [`site-tag-map.example.json`](site-tag-map.example.json) for site data, or [`demo-config.json`](demo-config.json) for the simulated boiler.

## Tags the audit understands

Only the first three are required. Every extra tag adds evidence; a missing tag means the checks that need it are skipped, never guessed.

| Tag | Unit | What it is |
|---|---|---|
| `timestamp` | text with offset, or set `input_timezone` | Sample time |
| `gas_scfh` | scf/h | Boiler gas flow at standard conditions |
| `steam_klb_h` | klb/h | Gross steam at the boiler outlet |
| `net_steam_klb_h` | klb/h | Steam delivered to the plant, after the deaerator's own use |
| `steam_psig` | psig | Steam pressure (needed for efficiency) |
| `steam_f` | degF | Steam temperature, only for superheated steam |
| `feedwater_f` | degF | Feedwater temperature before the economizer |
| `feedwater_psig` | psig | Feedwater pressure (otherwise steam pressure + 20 psi) |
| `feedwater_klb_h` | klb/h | Feedwater flow into the economizer |
| `reference_gas_scfh` | scf/h | A second, independent gas meter on the same basis |
| `dry_o2_pct` | percent dry | Flue gas O₂ |
| `co_ppm` | ppm | Flue gas CO |
| `firing_pct` | percent | Firing rate or demand |
| `stack_f` | degF | Flue gas temperature after the economizer |
| `econ_gas_in_f` | degF | Flue gas temperature into the economizer |
| `econ_water_out_f` | degF | Water temperature out of the economizer |
| `condensate_klb_h`, `condensate_f` | klb/h, degF | Condensate return to the deaerator |
| `makeup_klb_h`, `makeup_f` | klb/h, degF | Makeup water to the deaerator |
| `deaerator_steam_klb_h` | klb/h | Steam used by the deaerator |
| `blowdown_klb_h` | klb/h | Continuous blowdown |
| `ambient_f` | degF | Ambient air temperature |
| `baseline` | 1/0 | Optional column marking the healthy period |
| `quality`, `data_quality_good` | good/ok/1/true | Optional historian quality flags |

## Mapping site tags

Map each site column to an audit tag in `tag_map`. `source_unit` is required. If it differs from the unit above, give a `scale` (and `offset` if needed; offset is added after scale):

```json
"tag_map": {
  "steam_klb_h": {"source": "FT-101", "source_unit": "lb/h", "scale": 0.001},
  "gas_scfh":    {"source": "FI-201", "source_unit": "scf/h"}
}
```

A single site signal cannot be mapped to two roles. Columns already named like the table above are read without mapping.

## Settings

| Key | Default | Meaning |
|---|---|---|
| `input_format` | detected | `wide` (one column per tag) or `long` (tag, value rows) |
| `timestamp_column` | `timestamp` | Name of the time column |
| `input_timezone` | none | IANA zone, e.g. `America/Chicago`, for timestamps without an offset |
| `tag_column`, `value_column` | `tag`, `value` | Long format only |
| `grid_minutes` | none | Long format only: grid spacing, 1–60. The last value in each bucket is used; nothing is interpolated or carried across gaps |
| `quality_column`, `good_quality` | none | Quality column and the list of values that count as good |
| `baseline_utc` | none | `[start, end]` of the healthy period, end exclusive. Use either this or a `baseline` column |
| `baseline_windows` | none | Several healthy periods, as a list of `[start, end]` pairs |
| `hhv_btu_scf` | none | Gas higher heating value, on the same standard basis as the gas meter. Without it, only gas volume is reported |
| `price_per_mmbtu`, `currency` | none | Marginal gas price per HHV MMBtu (no fixed charges). Without it, cost is withheld |
| `co2_kg_per_mmbtu` | none | Direct combustion CO₂ factor. Without it, CO₂ is withheld |
| `annual_hours` | none | Comparable operating hours per year for the annual scenario (max 8,784). Without it, annual figures are withheld |
| `steam_basis` | `net` if net steam is ≥90% present, else `gross` | Load used for the healthy-fuel model |
| `superheated` | false | Set true and map `steam_f` for superheated steam |
| `atmospheric_psia` | 14.696 | Converts gauge to absolute pressure |
| `feedwater_pressure_margin_psi` | 20 | Added to steam pressure when feedwater pressure is not mapped |
| `max_gap_hours` | 3 × sample spacing | Longer gaps count as zero hours |
| `minimum_event_hours` | 0.5 | Shortest meter or data episode reported |
| `minimum_loss_episode_hours` | 2 | Shortest loss episode reported |
| `evidence_bridge_hours` | 2 | Short breaks bridged inside one loss episode |
| `minimum_fuel_gap_fraction` | 0.012 | Smallest fuel gap, as a fraction of expected fuel, treated as real |
| `minimum_stack_change_f` | 3 | Smallest stack temperature change that counts as evidence |
| `meter_disagreement_fraction` | 0.035 | Primary vs reference gas meter disagreement that excludes an interval |
| `mass_closure_fraction` | 0.07 | Feedwater vs steam + blowdown mismatch that raises a warning |
| `gas_meter_uncertainty_fraction` | 0.01 | Systematic gas meter allowance in the uncertainty |
| `min_annual_coverage` | 0.75 | Share of the period that must be comparable before an annual figure is given |
| `allow_methane_stack_proxy` | false | Adds a rough excess-air cross-check based on pure methane combustion |
| `pid_review` | none | P&ID review for the **Capital improvements to consider** list. Format and checklist in [`pid_review.md`](pid_review.md) |

`--annual-hours`, `--price-per-mmbtu` and `--hhv-btu-scf` on the command line override the file.

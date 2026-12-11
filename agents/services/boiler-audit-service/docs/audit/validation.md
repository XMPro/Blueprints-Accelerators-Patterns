# Simulated validation

This is a synthetic engineering test, not plant performance. The analyst process received the documented 1-minute historian export and configuration. It did not read the event truth table. The scores were computed afterward by replaying each incident with the same demand and ambient conditions and without the injected fault. Seed 7 was used during development. Seed 29 was a separate, fresh draw of the same scenario families, not a test of novel fault types.

| Case | Development seed 7 fuel error | Holdout seed 29 fuel error |
| --- | ---: | ---: |
| Excess combustion air | 3.2% | 12.8% |
| Economizer degradation | 0.9% | 11.8% |
| Reduced condensate return | 1.1% | 17.1% |
| Excess blowdown | 1.8% | 31.7% |
| Combined air and economizer episodes | 0.4% | 21.4% |

Each loss mechanism was identified on both seeds. Neither the deliberate load change nor the fuel-meter bias was assigned a quantified opportunity, and no unmatched positive opportunity was reported in the score. A small unsupported portion of a real event can be excluded; a candidate event's reported interval need not match the injected endpoints exactly.

Quantity error is the absolute error in signed, integrated fuel over each **true event window**, using only included audit intervals, divided by true excess fuel. That isolates value-estimation accuracy from event-window detection; it is not the error in each report-card total. The holdout passed the detection test but met the proposed 15% quantitative gate on only two of four isolated cases. The combined event also exceeded 15%. Treat dollar and CO₂ values as screening estimates until the measurements and reference period have been validated at the site.

The example headline uses 6,000 comparable annual hours, USD 4/MMBtu HHV, and 53.06 kg CO₂/MMBtu HHV. Annual values project the observed signed gap rate across those hours. They assume the observed operating mix and loss persistence repeat, so they are not guaranteed savings. The headline gap can include an unexplained portion; do not treat it as entirely recoverable.

Use the scripts to produce a fresh file. Freeze the audit before scoring:

```sh
python <skill dir>/scripts/simulate.py --out output/holdout --seed 29
mkdir -p output/analyst
cp output/holdout/historian.csv output/holdout/audit_config.json output/analyst/
python <skill dir>/scripts/run_audit.py output/analyst/historian.csv --config output/analyst/audit_config.json --out output/holdout-audit
python <skill dir>/scripts/score_demo.py output/holdout/truth/events.csv output/holdout-audit
```

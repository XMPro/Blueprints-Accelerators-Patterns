# P&ID review for capital improvements

Read the boiler's P&IDs (or PFDs) and record whether each item below is on the drawings. The audit script turns the result into the numbered **Capital improvements to consider** list, placed after the issues in the report. Items that match a loss the audit measured go first, largest annual cost first, with that loss in dollars per year. The rest follow in the checklist's order below, which puts fuel savings before electricity savings.

## Statuses

| Status | Use when |
|---|---|
| `present` | The drawing clearly shows it |
| `not_shown` | The drawing covers that part of the system in enough detail, and the item is not there |
| `unclear` | That part of the system is not drawn, is cut off, is illegible, or the drawing says it omits that kind of detail |

Only `not_shown` items become recommendations. A drawing that leaves out controls or motors cannot show that an O₂ trim or a VFD is missing; mark those `unclear`. Leave an item out entirely if the drawings don't cover that area at all and nothing can be said.

Add a short `evidence` note for every item: what you saw, with tag numbers where possible, e.g. `"AT-301 O₂ analyzer indicates only; no signal line to the burner controller."`

## Checklist

| Key | Item | What to look for on the drawings |
|---|---|---|
| `o2_trim` | O₂ trim control | An O₂ analyzer (AT/AE) in the flue gas with a signal line to a controller (AIC, or a function block on the burner management or combustion controller) that adjusts the air damper, fan speed or fuel. An analyzer with only an indicator or recorder (AI, AR) is not trim. |
| `combustion_controls` | Parallel positioning or cross-limited combustion control | Separate actuators on the fuel valve and the air damper or fan, each with its own signal, or a cross-limiting / ratio block (FFC, FY with high/low select). A single jackshaft or mechanical linkage between fuel and air is the item being replaced. |
| `economizer` | Feedwater economizer | A heat exchanger in the flue gas path heating boiler feedwater, usually between the boiler outlet and the stack. |
| `condensing_economizer` | Condensing economizer or stack makeup water heater | A second heat exchanger after the economizer that heats cold water (makeup, process water) and has a condensate drain. Only recommend it if the drawings show a cold water stream it could heat. |
| `condensate_return` | Condensate return to the deaerator | Condensate return lines from the plant to the deaerator or a condensate receiver and pump. Mark `not_shown` if the deaerator is fed only by makeup. |
| `blowdown_heat_recovery` | Blowdown heat recovery | A flash tank on the continuous blowdown line, with flash steam to the deaerator, and a blowdown heat exchanger preheating makeup. Blowdown piped straight to a drain or blowdown separator is `not_shown`. |
| `auto_blowdown` | Automatic blowdown control | A conductivity element (AE/CE) on the boiler water or blowdown line with a controller and a modulating or on/off valve on the continuous blowdown. A manual globe valve only is `not_shown`. |
| `deaerator_vent_condenser` | Deaerator vent condenser | A small exchanger on the deaerator vent, usually cooled by incoming makeup water. |
| `fan_vfd` | VFD on the combustion air fan | A VFD, SC or "variable speed" symbol on the forced-draft fan motor, as opposed to a constant-speed motor with an inlet damper. |
| `feedwater_pump_vfd` | VFD on the feedwater pump | A VFD or speed controller on the boiler feed pump motor, as opposed to a control valve or a recirculation line throttling a constant-speed pump. |

Anything else worth suggesting that the checklist doesn't cover, such as a combustion air preheater, goes in `additional`. Use it sparingly and only for something the drawings clearly support.

## Format

Put the review in the audit configuration under `pid_review`:

```json
"pid_review": {
  "source": "B-2 boiler P&IDs, drawings 100-PID-001 and -002 rev C",
  "items": {
    "economizer": {"status": "present", "evidence": "E-201 on the flue gas outlet."},
    "o2_trim": {"status": "not_shown", "evidence": "AT-301 O₂ analyzer goes to an indicator only."},
    "blowdown_heat_recovery": {"status": "not_shown", "evidence": "Continuous blowdown piped to the blowdown separator."},
    "fan_vfd": {"status": "unclear", "evidence": "Fan motor shown without drive details."}
  },
  "additional": [
    {"title": "Combustion air preheater", "why": "Preheats burner air with stack heat.", "evidence": "No preheater; long hot stack run."}
  ]
}
```

`source` names the drawings, as it will read in the sentence "From a review of …".

## Large drawing sets

For a long drawing package, find the boiler house sheets first (ask the user for page numbers if unsure). If the `pid-to-kg` skill is installed and the user has already built a knowledge graph of the plant, its `summary.md` lists equipment, instruments and control loops, which is a quick way to answer most of the checklist. Still confirm anything you mark `not_shown` on the drawing itself.

## Limits

The review only says what the drawings show. It does not size equipment, estimate project cost, or check that an upgrade suits this boiler's water chemistry, fuel or space. Every item is a suggestion for a feasibility study, not a design recommendation.

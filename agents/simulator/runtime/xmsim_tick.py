tick = input()
import importlib
import xmsim_xmpro
if str(tick).strip() in ("0", "0.0"):
    xmsim_xmpro = importlib.reload(xmsim_xmpro)
r = xmsim_xmpro.step(tick)
run_id = r["run_id"]
scenario_id = r["scenario_id"]
state = r["state"]
frame = r["frame"]
writes = r["writes"]
errors = r["errors"]
setup_problems = r["setup_problems"]
detail = r["detail"]

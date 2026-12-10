# TennisBot — Working Memory

## Current Status (2026-12-10 08:09 PST)
- **Active Architecture:** **TennisBot V9-G3\* "Apex-Peak" (Simple — No Basket Lift)** on **`ExoRail-19`** (`3/4"` hollow square Al tube, `12` straight cuts, closed A-frame side truss).
- **Key Decisions Locked by User:**
  1. **No Basket Lift:** Removed telescoping Sky-Rail / kickstand / `GPIO 35` interlock (`6.76 N·m` slide binding). Simple 48–50 ball wire basket (`208×348×180 mm`) on 4 rail U-hooks (lift straight out).
  2. **Keep `ExoRail-19`:** Rejected 80/20 `1010` (`+$117–$207`, `+4.3 lb`, collides), `1515` (`2.7×` softer), and `2020` (`+546 g`, `+$21–$62`).
  3. **JSON-First Software Sim Loop:** Paused 3D print STL generation until software sims + final spec are approved.
- **Shipped to Software Team (`origin/main`):**
  - `protocol/hardware_v9_apex_peak.json` — complete enriched machine-readable hardware/physics/sensor/camera/dynamics contract.
  - `protocol/tennisbot_spec.json` — linked `hardware_profiles.v9_apex_peak_sim` (keeps `v8_8` default intact; `sync_spec.py --check` green).
  - `memory/handoffs/2026-12-10-hardware-v9-apex-peak-to-app.md` — updated No-Lift handoff.
- **Uncommitted Local Draft CAD (Paused per User):**
  - `cad/v9_apex_peak.scad`, `cad/export_v9_stls.sh`, `cad/stl_v9_apex_peak/`, `tools/check_cad_v9.py` stay local & uncommitted until software sim confirms dimensions and user approves final print freeze (Round 2 reviewer fixes `R2-B1..B7`, `R2-M1..M4` already mapped and ready to apply in 1 pass when approved).
- **ADHD Session Block:** Fresh 60-min block started `08:08 AM PST` → 50-min warning `08:58 AM`, forced 10-min break `09:08 AM`.

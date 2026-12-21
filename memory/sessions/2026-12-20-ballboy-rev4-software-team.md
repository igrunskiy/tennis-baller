# Session Handoff: Dedicated OP-COURT POCKET Rev 4 Software & Sim Team

- **Date:** 2026-12-20 (`2026-12-21 UTC`)
- **Context:** [`../handoffs/2026-12-20-ballboy-rev4-software-sim-handoff.md`](../handoffs/2026-12-20-ballboy-rev4-software-sim-handoff.md)
- **Team Roles Created:**
  - `ballboy-core-dev` — C++ core, firmware & spec alignment
  - `ballboy-vision-sim` — Rev 4 camera homography & visual-servoing sim
  - `ballboy-sweep-sim` — cross-net pickup physics & wind/battery ballistics sweep
  - `ballboy-replay-ui` — interactive HTML net-zone sprint replay
  - Adversarial Review Team: `tennis-expert`, `sim-realism-reviewer`, `replay-ux-reviewer`

## Summary of Work
1. **Core / Firmware / Spec Audit (`ballboy-core-dev`):**
   - Verified `ballboy/protocol/ballboy_spec.json`, generated C++/Dart headers, and core/firmware logic match Rev 4.
   - **Fixed real mismatch:** `ballboy/firmware/src/main.cpp` pickup tilt pulse updated from legacy Rev 1–3 `870 µs` (`-6°`) → `822 µs` (`-8°`).
   - Updated stale `600 RPM` / `0°` pickup comments in `main.cpp`, `ballboy_launcher_safety.h`, and `ballboy_brain.hpp` to `1150 RPM` / `-8°`.
   - All passed: `sync_ballboy_spec.py --check`, firmware `test_launcher_safety` (6/6), C++ `test_ballboy_brain` (1/1), Dart `ballboy_protocol_test`.
2. **Rev 4 Visual-Servoing Sim (`ballboy-vision-sim`):**
   - Added [`ballboy/sim/sim_visual_servoing.py`](../../ballboy/sim/sim_visual_servoing.py) and [`ballboy/sim/test_visual_servoing.py`](../../ballboy/sim/test_visual_servoing.py) (**6/6 PASS**).
   - Models `X=+68 mm, Z=260 mm` camera, `13.2 cm` optical near ground / `15.0 cm` blind-spot cutoff, `3 Hz → 15 Hz` switching (`140 ms` latency), Practice `>= 4.5 s` silence gating (`0` false darts), Match clicker double-tap & `< 2.0 m` player abort (`280 ms` / `0.113 m`), and blind-spot capture (`15/15`, max `0.64 mm` lateral error).
3. **Adversarial Review & v5 Fast Cross-Net Sprint (`ballboy-sweep-sim` + 3 Reviewers):**
   - After two strict adversarial review rounds and Founder direction (**"Focus on net pickup only, ignore back wall. Have it move FAST and get out fast. Faster and let it cross the courts not go back."**), upgraded [`ballboy/sim/sim_net_cluster_sweep.py`](../../ballboy/sim/sim_net_cluster_sweep.py) and [`ballboy/sim/test_net_cluster_sweep.py`](../../ballboy/sim/test_net_cluster_sweep.py) to **v5** (**6/6 PASS**):
     - Nonholonomic `200 Hz` diff-drive (exported at exact `20 Hz` clock) with real wheel-speed saturation, applied accel IR drop, turning current, forward-camera blind spot, continuous `p_dist`, wrapped `rth`, orthogonal Magnus force, net-cord reflection (`6.40 m` post width), honest height labels, and binary-searched close-roll (`±0.14 m`).
     - Both net-post aprons: `PARK_EAST (0.75, +6.85)` → `PARK_WEST (0.75, -6.85)` (zero U-turns!).
     - Sprint tuning: `2.80 m/s` (`~6.3 mph`) max speed, `5.0 m/s²` accel, `5.5 m/s²` brake, `6.5 rad/s` turn.
     - **`net_1ball_sprint`**: `6.05 s` cross time, `2.81 m/s` peak, `1` cleared, `0.0 mm` net snag.
     - **`net_3ball_sweep`**: `6.05 s` cross time, `2.81 m/s` peak, `3/3` cleared (sideline, sagging tape, wet dew), `0.0 mm` net snag.
     - **`net_abort_retreat`**: `4.75 s` clear time, `2.81 m/s` peak, hard-brake & retreat to safe post when player steps inside `2.0 m`.
     - Existing 300-run wind/battery sweep still passes (`95.0%` nominal, `100.0%` limp-home/cutoff).
4. **Interactive Net-Zone Cross-Sprint Replay (`ballboy-replay-ui`):**
   - Generated `ballboy_rev4_court_replay.html` (v5, full-width zoomed net strip showing both posts, `START`/`EXIT` rings, motion speed streaks, `Cross time` stopwatch, `0→6.3 mph` speed bar, tilting side-view mini BallBoy strip).

## Next Steps
- Validate `2.8 m/s` sprint motor/gear sizing on hardware (update `V_MAX` in `ballboy_spec.json` once bench-measured).
- Add `camera_x_mm` (`68.0`) and `intake_lip_mm` (`18.0`) keys to `ballboy/protocol/ballboy_spec.json` if desired.
- Wire bench calibration for open-loop `pinch_pct = -22` in `ballboy/firmware/src/main.cpp` once hardware arrives.

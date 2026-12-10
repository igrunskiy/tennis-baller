# Hardware → Software Handoff: TennisBot V9-G3* "Apex-Peak" (Simple No-Lift, Simulation-Ready JSON)

- **Date:** 2026-12-10 (Updated after user locked `ExoRail-19` & dropped basket lift)
- **Canonical Machine-Readable Spec:** `protocol/hardware_v9_apex_peak.json` (linked from `protocol/tennisbot_spec.json` under `hardware_profiles.v9_apex_peak_sim`)
- **Workflow Change (Zero STL Bottleneck):** Software team consumes **`protocol/hardware_v9_apex_peak.json`** directly for all physics sims (`sim_edge_physics.py`, `sim_fence_corner_physics.py`, `sim_multi_ball_edge.py`), `CameraPose.v9ApexPeak()`, and firmware/FSM updates. 3D print STLs are intentionally paused until sim + final hardware spec are approved.

## Key Changes Since Initial Hill-Climb Handoff
1. **Basket Lift REMOVED (User Physics Catch):**
   - Telescoping Sky-Rail, rear kickstand, and **`GPIO 35` basket/stand interlock (`telem_switch_mask` bit 3 = `8`) are REMOVED** (`6.76 N·m` cantilever moment caused `~10.3 kg` drawer-slide binding).
   - Replaced with a fixed low-CG **48–50 ball wire basket** (`208×348×180 mm`, `X = -298..+50`, `Y = ±104`, `Z = 15..195 mm`) resting on 4 rail U-hooks (manual top-handle lift-out).
   - **Action for Firmware/App:** Treat `basket_or_stand_open` (bit 3) as always-closed (`0`) in V9-G3* Simple unless an optional reed switch is wired. Update `default_basket_capacity` preset for V9 to `48` (max `50`).
2. **Frame Locked to `ExoRail-19` (`3/4"` Hollow Square Al) — Open Ball Throat:**
   - Closed-loop triangulated A-frame side truss (`12` straight cuts); `XBAR_NOSE` removed so the front `±43 mm` intake throat is 100% open.
   - Drive wheels at `X = -110 mm, Y = ±192 mm` (outer `±204 mm < ±206 mm` blade sweep); `Ø50 mm` sealed `608-2RS` casters at `(115, ±99.3 mm)`.
3. **Exact `HardwareVariant`, Dynamics, Blades, Camera & Sensors in JSON:**
   - **Camera (`CameraPose.v9ApexPeak()`):** Lens `(144.1, 0.0, 451.7) mm`, `pitch_down_deg = 15.0°`, **`intake_lateral_offset_m = 0.000`** (exact centerline), near ground blind zone `0.378 m` from lens (`0.244 m` ahead of `P1`).
   - **Front Sensors (Net Brow @ `(335, 0, 89) mm`, `yaw = 0°`):** Dedicated `Wire1` `VL53L0X` ToF (`0.03–1.20 m`) + `HLK-LD2410C` 24 GHz mmWave radar (`0.15–1.50 m`, bit 4 = `16`, detects flexible tennis net mesh).
   - **Breakaway HDPE Blades:** `L 32° / R 44°` stagger, `176 mm` length, `Z = 4..56 mm`, `max_tuck = 58°`, `KW11-3Z` NC fail-safe switches trigger at `>= 15°` tuck (bits 0 & 1).
   - **Mass / Inertia:** `3.50 kg` dry (`I_z = 0.072 kg·m²`) → `6.40 kg` full 50 balls (`I_z = 0.128 kg·m²`), `static_rear_tip_margin = 42°`.

## Requested From Software Team
1. Load `protocol/hardware_v9_apex_peak.json` into `tools/sim_edge_physics.py` / `tools/sim_multi_ball_edge.py` and confirm multi-ball wall/corner/post/net capture rate + zero corner wedge with the updated `deck_taper_pts_cad_m` & `no-lift` mass/CG.
2. Confirm `CameraPose.v9ApexPeak()` matches `(144.1, 0.0, 451.7) mm`, `intake_forward_offset_m = 0.1341`, `ramp_lip_forward_offset_m = 0.0579`, `intake_lateral_offset_m = 0.000`.
3. Flag any dimension tweaks needed (blade length/stagger, brow protrusion, sensor yaw, caster position, or mass/CG) **before** we freeze and export final 3D print STLs!

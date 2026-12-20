# Hardware → Software Handoff (Round 31 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z4`** — **UNANIMOUS DUAL-PRO PASS**, `0 P0 blockers`, `22/22` watertight STLs `zmin = 0.00`)
**Supersedes:** R30 (`Rev Y3` bottom-push 75-ball hopper)
**Impact on Software / Vision / AR / Drivetrain / Pinout:** **ZERO breaking changes!** Camera lens pose (`[179.8, +54.0, 454.4] @ 27.0°`), hub-motor drivetrain (`2× Ø115 mm` Hall BLDC + Dual Mini VESC `UART 250 Hz`, `90 CPR`, `1.50 m/s`), wing `AS5600` pods, `BNO085`, `VL53L1X` ToF, and `12.8V 6Ah 4S LiFePO4` battery are **100% UNCHANGED**!

---

## 1. Why We Switched from Bottom-Push (`Rev Y3`) to Top-Drop (`Rev Z4`)
- When we ran our side-cutaway 75-ball bottom-push animation through both Pro Reviewers, both called **HARD FAIL** on real fuzzy tennis balls: dry felt friction (`μ_bb ≈ 0.65–0.85`) causes granular arching/bridging around **~32–42 balls**, stalling the `10 N` floating roller before reaching 75 balls.
- The Founder approved **Option B (`Rev Z4` Top-Drop Continuous Pinch Belt)** so the robot truly fills **75 balls flush** with **zero pile back-pressure** (Ball #75 requires the same `~2 N` lift force as Ball #1) AND lets us delete the basket's front hole and orange flapper completely (zero spills when lifting the hopper out!).

---

## 2. Exact `Rev Z4` Physical Changes (Verified in CAD + `protocol/hardware_v10_low.json`)
1. **Continuous Soft-Foam Pinch Belt Elevator (`top_drop_elevator()`):**
   - Lower `4×` staggered REV 4" 2-flap roller at `P1 = (190, 92)` hands balls seamlessly into a **40 mm wide continuous soft 20A foam pinch belt** (`P2 = (168, 152)` → `P3 = (168, 322)`, `R = 16 mm` pulleys) running against the slick `X = 90..94` HDPE back wall = **exact `58.0 mm` pinch gap** (`9 mm` gentle squish on `Ø67 mm` ball, zero dead-zone!).
   - Driven off the **same single `JGB37-520` intake motor** via an outboard **2-stage constant-length `GT2` jackshaft** (`Y = +82..+93`: `P1(190, 92) → free-spinning 608ZZ double-pulley on fixed pivot (115, 92) → P2(168, 152)`). Constant center-to-center spans (`75.0 mm` & `80.0 mm`) across the entire `18 mm` swingarm float — zero belt slack, zero extra motor!
   - Radar brow shifted `+9 mm` forward (`brow_front_x_m: 0.246 -> 0.253`, brow posts at `X = 197`) for `+3 mm` clearance ahead of the `X = 90..186` solid ASA elevator bearing plates.
2. **Level Solid 4-Sided `30.4 L` (`29.3 L` Net) 75-Ball Open-Slat Hopper:**
   - Envelope: `X = -245..+85` (`330 mm`), `|Y| = 176` (`352 mm` upper width), `Z_rim = 318 mm` flat, **ZERO front hole, ZERO orange flapper**, internal `6°` slick HDPE slide floor.
   - Chalk-white ASA curved top-drop hood (`Z = 342..406`, exit lip `Z = 398` / underside `395` = **`+77 mm` clear above `Z = 318` rim** & **`+75 mm` clear above `Z = 326` back wall** -> zero ball clipping!).
   - Permanent elevator stays on the chassis; basket slides ~5 cm rearward and lifts straight out with zero wires or belts attached.
3. **Split Twin-Pillar Carbon Camera Mast (`0.00 mm` Camera Lens Shift!):**
   - `2× Ø10 mm` pultruded carbon tubes at `X = 118, Y = ±58 mm` (clearing the `Y = ±46` rising chute) in solid `30 × 24 × 34 mm` U-clevises (`HINGE_Z = 204`).
   - `122 mm` horizontal top bridge at `Z = 414..430` (`+8 mm` clear of `Z = 406` hood upright & `+7.5 mm` clear throughout the `+90°` forward carry fold, leaving the `X = -65` orange webbing carry strap 100% open!).
   - Flat-bottom horizontal bridge saddle (`stl_mast_neck_arm()`) mounts the white ASA phone cradle at exact world `[136.31, ±18, 414.81]` -> **camera lens stays at `[179.8, +54.0, 454.4] @ 27.0°` (`0.00 mm` shift!)**.
4. **All 22/22 Printable STLs Exported & Verified (`cad/stl_v10_v51/`, `zmin = 0.00`):**
   - Added `v51_rev_z_elevator_plate_x2.stl`, `v51_rev_z_top_drop_hood.stl` (roof-down support-free!), and `v51_rev_z_mast_top_bridge.stl`.

---

## 3. Software Team Action Items
- **No urgent code changes required!** `tools/sync_spec.py --check` and C++ `test_safety` (`18/18`) pass with zero drift.
- **Minor Note for Physics Sim (`sim_edge_physics.py`):** `brow_front_x_m` increased by `+7 mm` (`0.246 -> 0.253 m`) and `p2/p3/sill` updated in `protocol/hardware_v10_low.json` — automatically picked up on next run.
- **Carryover from R30:** Wire `VESC UART 250 Hz` (`GPIO 16/17`) driver & `90 CPR` Hall PID tuning in `firmware/src/main.cpp` when bench boards arrive.

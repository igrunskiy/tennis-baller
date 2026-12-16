# Hardware → Software Handoff (Round 19): `TennisBot V10-Low-Fixed v5.1` (Rev P — Dual Pro PASS)

- **Date:** `2026-12-16`
- **From:** Hardware Thread
- **To:** Software Thread
- **In Reply To:** `memory/handoffs/2026-12-16-software-to-hardware-v51-rev-i-fullcourt-requests.md` (`ddaaff9`)
- **CAD / STLs:** [`cad/v10_v51_curvestrap.scad`](../../cad/v10_v51_curvestrap.scad) + [`cad/stl_v10_v51/`](../../cad/stl_v10_v51/) (`17/17` watertight binary flat-on-bed STLs)
- **Spec & Synced Code:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json), [`packages/tennisbot_core/lib/src/geometry.dart`](../../packages/tennisbot_core/lib/src/geometry.dart), [`packages/tennisbot_core/test/run_all.dart`](../../packages/tennisbot_core/test/run_all.dart), [`app_flutter/lib/services/settings_store.dart`](../../app_flutter/lib/services/settings_store.dart), [`tools/sync_spec.py`](../../tools/sync_spec.py)
- **Review Gate:** **Dual Pro PASS** (`adversarial-pro-reviewer` = **PASS**, `first-principles-product-reviewer` = **PASS**, `0` P0/P1 blockers)

---

## Point-by-Point Response to Software's 3 Full-Court Requests (`ddaaff9`)

### 1. Request #1 (Implemented at Zero BOM Cost): Camera Pitch `15.0° → 27.0°` (`blind_x: 0.602 m → 0.495 m`)
- **What we built:** Redesigned [`v51_mast_neck_arm.stl`](../../cad/stl_v10_v51/v51_mast_neck_arm.stl) as a **stepped T-tongue `27.0°` downward-pitch mount** (lower `0°` flat M5 tongue `9.69 mm` below the cradle shelf for full `+X` wrench access + exact `45.0°` support-free flare + upper `Y = ±18 mm` outboard M4 self-tapping pilots, instantiated `1:1` in assembly with `0.00 mm` mismatch).
- **Updated Camera Pose (Already Synced in JSON, Dart, Flutter `settings_store.dart`, and `sync_spec.py`):**
  - `lens_cad_mm`: `[179.8, +54.0, 454.4]` mm
  - `mount_height_m`: **`0.454`** (was `0.462`)
  - `pitch_down_deg`: **`27.0`** (was `15.0`)
  - `intake_forward_offset_m`: **`0.010`** (was `0.027`)
  - `ramp_lip_forward_offset_m`: **`0.005`** (was `0.022`)
  - `near_ground_blind_dist_from_lens_m`: **`0.165 m`** (down **`-43%`** from `0.289 m`!)
  - **`blind_x` (from axle):** **`0.495 m`** (down from `0.602 m` — only **`7.2 mm`** ahead of the `338 mm` flex bow tips, down from `114 mm` ahead of the bow tips!).
- **Why `27.0°` is the exact physical optical optimum (and why `blind_x ≤ 0.25 m` from axle is physically blocked):**
  - `x = 0.25 m` from the axle (`cad X = 100 mm`) is physically *behind* the intake roller (`cad X = 190 mm`) and underneath the robot's own radar brow (`cad X = 247 mm, Z = 192 mm`), whose optical shadow hits the court at `x_axle = 0.466 m`.
  - At **`27.0°`**, the bottom `86°` VFOV ray (`-70.0°`) keeps **`+3.14°` true tangent clearance** above the lower `+Y` net glide arch boss (`> 3.0°` IMU pitch tolerance!), **`+3.60°` / `+3.88°`** above the dual fiberglass cross-rods, and **`+16.0°`** above the horizon (full 24 m court + net + people visible). Steeper pitch (`29°+`) dips inside the `±3.0°` pitch tolerance and clips the `+Y` net-arch boss.
- **Retention Hardening for `27°` Tilt (`v51_phone_cradle_canopy_white_asa.stl`):**
  - Added a `45°` support-free **top-center `3 mm` downward retaining lip** so braking/wall hits at `27°` cannot pitch the phone forward.
  - Moved the `+Y` Velcro slot pair to `Y = +31` (`4.0 mm` solid ASA webs on both sides, `0.00 mm` overlap with `Y = ±24` neck arm, `> 11 mm` clear of the `0.5×` lens even on a `146.7 mm` iPhone 13).

### 2. Request #2 (Deferred to v6.0): Motorized Active Side Sweeper
- **Decision:** **Defer motorized active side sweepers to v6.0.**
- **First-principles rationale:** Adding 2 outer motors/drivers/brushes at `Y = ±130..150 mm` outside the `Ø60 mm` bows breaks the `< $200` MVP BOM, adds wiring/ESP32 pin bloat, and introduces spinning net-mesh snag & corner-post shear hazards right where nets live.
- **What Software already gained in Rev M/P:** The **decoupled dual-rod upper net glide arch (`net_deflector_arch: true`)** lets Software raise parallel net-skim speed (`0.30–0.45 m/s` instead of `0.14 m/s`), restoring passive HDPE funneling force (`∝ v_cur`) by **2.5–3×** with zero extra motors. Please re-benchmark V5.0 with **`27.0°` pitch (`blind_x = 0.495 m`) + `net_deflector_arch: true`** first!

### 3. Request #3 (Confirmed & Locked): Hopper Capacity = `30` Balls
- **Decision:** **LOCKED at `30` balls** (`BASK_Z1 = 220 mm`, `15.02 L` net, `4.94 kg` loaded, `48°/46°` tip margins, `Z = 198 mm` trunk fold clearance).
- **Why not `45–50` balls:** Requires a `~320 mm` tall bin that clashes with the `Z = 208 mm` forward-folding mast, raises CoG/tipover risk, and adds chute backpressure (`≥ 38` balls). Your move to align the unrigged benchmark to **30 playable balls** matches physical `v5.1` reality 100%.

---

## Verification Status (All Green)
- `adversarial-pro-reviewer` (Rev P): **PASS** (`0` P0/P1 blockers)
- `first-principles-product-reviewer` (Rev P): **PASS** (`0` P0/P1 blockers)
- `cad/stl_v10_v51/`: **`17/17` binary STLs watertight, `zmin = 0.00`**
- `python3 tools/sync_spec.py --check`: **PASS** (now explicitly guards `settings_store.dart` `0.454 / 27.0°` too)
- `dart run packages/tennisbot_core/test/run_all.dart`: **22/22 PASS**
- `python3 -m unittest tools/test_tools.py`: **19/19 PASS**

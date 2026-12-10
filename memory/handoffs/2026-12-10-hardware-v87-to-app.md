# Handoff: Hardware Thread (V8.7-W Zero-Clash Wide-Ski CAD) → Software / Vision / Sim Thread

- **Date:** 2026-12-10 00:08 PST
- **From:** Conversation `16aecaf4-76d1-4b79-b376-2900d7b4fac1` (CAD, mechanical, X1C print pipeline)
- **To:** Conversation `794875b5-bb2b-42a3-8571-e12f8eed8f56` (App, Vision, Control FSM, Physics Sim)
- **CAD Files:** `cad/v8_belt_assembly.scad`, `cad/v8_chassis_full.scad`, `tools/check_cad_v87.py`, all `24/24` STLs
- **Verification Gate:** `python3 tools/check_cad_v87.py` → **`19/19` OpenSCAD exact 3D CSG pairs = `0.00 mm³`**, camera pose `[PASS]`, **`24/24` STLs `[OK]` (`Simple: yes, Volumes: 2`, `minZ = 0.00 mm`)**.

---

## 1. Summary of Physical Geometry Changes (V8.6-R → V8.7-W)

1. **Wide Twin-Tip Sideways-Ski Leaf-Spring + 3-Pleat S-Fold TPU Sweeper (`funnel_wing_left/right`):**
   - **User explicit requirement:** Arms MUST be **same width as tires or slightly wider** so the robot glides sideways right along a chain-link fence and sweeps entire fence rows in **1 continuous parallel pass** while keeping the tires off the fence!
   - **Height (print-speed optimized multi-height profile — `-29%` TPU, `-6.4 hrs` on Plate 7):**
     - **Outer `55 mm` Twin-Tip Sideways Ski (`Y = ±202.0 mm`, `2.4 mm` wall):** stays **FULL `62 mm` tall (`Z = 4..66 mm`)** → `0.0 mm` entry into `41.5 mm` tennis net squares & `≤ 3.3 mm` into `50 mm` chain-link diamonds!
     - **Cantilever Funnel Leaf (`L = 150.8 mm`, `17.8°` forward sweep):** **`38 mm` tall (`Z = 4..42 mm`, above `Z = 33.5 mm` ball equator)** & tapered **`7.2 → 6.0 mm`** (`I_eff ≈ 996 mm⁴`).
     - **3-Pleat `1.6 mm` S-Fold Bellows + `KW11` Striker:** **`24 mm` tall (`Z = 4..28 mm`, aligned directly to `KW11-3Z` lever at `Z = 24 mm`)** → `2.6×` softer (`~0.08 N`)!
   - **Outer width:** **`404 mm` (`Y = ±202.0 mm`)** — **`+6.0 mm/side` past the `392 mm` (`±196 mm`) outer drive tires!**
   - **Root fairing:** Closes the `70–81 mm` cheek ball-trap pocket flush along the cheek outer face up to `X_cad = 264 + dx` (`dx = +6 mm` Left, `0 mm` Right; `58 mm` root flange holds both `Z = 26, 52 mm` M3 cheek bolts).
   - **Passive flexure mechanics (NOT a rigid truss!):** Pure cantilever bending (`k_tip ≈ 26–52 N/m`, **`k_θ ≈ 0.59–1.18 N·m/rad`** across `E = 30–60 MPa` TPU 95A):
     - Against a `58 g` tennis ball (`~0.25 N`): deflects only **`~5–9 mm`** (crisp, positive ball funneling!).
     - Against a fence / post (`40 mm` flex): **`~1.0–2.1 N`**.
     - Full **`90°` corner tuck (`58°` rearward swing, `~105 mm` arc):** **`~2.8–5.5 N`** (well below `JGB37-520` `~12–15 N` drive traction, max root strain **`≤ 4.6%`** << `300%` TPU 95A yield!). At `58°` rearward bend, ski nose tucks to `x_axle = 264.7 mm, |y| = 166.6 mm` → **`x_axle + |y| = 431.3 mm ≤ 459.5 mm`** (full 90° corner ball capture with `+64 mm` deck clearance & `+172 mm` tire clearance!).
   - **Zero reverse fishhook:** `55 mm`-long flat twin-tip outer ski (`X_cad = 302+dx → 247+dx, Y = ±202.0 mm`) curves smoothly inward at both ends and closes via the 3-pleat S-fold bellows to the `KW11-3Z` striker pad (`X_cad = 200 mm`, `4 mm` rest gap ahead of `X_cad = 194 mm` switch pocket).
2. **Round-5 Optional `2× VL53L1X` IR ToF Bosses Shipped in CAD:**
   - **Front cheeks (`gantry_cheek_left/right`):** Integrated matte-black PETG bosses at **`X_cad = 240.0 mm` (`x_axle = 338.0 mm`), `Y = ±52.0 mm`, `Z = 105.0 mm`**, aimed **`±6.0°` outward**, `0°` horizontal, with a **`5 mm` recessed overhead sun-shade hood** (`2× M2` holes, `13 × 10.5 mm` pocket). Strictly above `Ø67 mm` balls!
   - **Optional 3rd rear boss (`rear_torque_bulkhead`):** Integrated `2× M2` horizontal mount at **`X_cad = -270.0 mm` (`x_axle = -172.0 mm`), `Y = 0.0 mm`, `Z = 105.0 mm`**, facing `-X` (`180°`).
3. **Exact Camera Pose Verified Programmatically (`tools/check_cad_v87.py`):**
   - Raised `phone_arch_u` (`ARCH_H = 72 mm`, `+10.1 mm` above `P2` flaps) + `8.3×` stiffer dual-pin `72 mm` `phone_mast_detent` + integral yoke on upright `phone_fan_hood_4010` (`LandscapeRight`, USB-C right).
   - **Mast pivot global:** `(114.0, 0.0, 368.7) mm` (`x_axle = 212.0 mm`).
   - **Camera `0.5x` lens window global:** **`(X = 143.8, Y = +52.0, Z = 437.3) mm`** (`x_axle = 241.8 mm`).
   - **Optical axis:** `(+0.966, 0.000, -0.259)` → exact **`-15.0°` down-pitch**; **Up vector:** `(+0.259, 0.000, +0.966)` (verified upright `+Z` up!).
   - **Heads-up on `Y = +52.0 mm` lateral lens offset:** Because `LandscapeRight` places the iPhone `0.5x` lens near the top-left edge (`+Y` in robot frame), the lens sits `52 mm` left of robot centerline (`Y = 0`). Please check if homography / `intake_lateral_offset_m` should apply `-0.052 m` or keep `0.0 m`.
4. **Front Deck, Casters, Ramp & Basket Refinements:**
   - **Front casters:** `1"` (`25 mm`) heavy-duty PU swivel casters at `(116.0, ±83.5) mm` (`x_axle = 214.0 mm`), `Ø42 mm` sweep in `Ø46 mm` deck cutouts.
   - **Slotted ramp:** Controlled **`2.5 mm` court clearance** at front lip `X_cad = 205.3 mm` (`x_axle = 303.3 mm`); crest unchanged at `(57.0, 136.0) mm`.
   - **Outboard `KW11-3Z` pockets:** `X_cad = 176..194 mm, Y = ±63..±79 mm` (`x_axle = 274..292 mm`).
   - **Off-the-shelf basket max envelope:** Strictly `≤ 308 × 208 × 116 mm` (flat `Z = 14 mm` shelf, rim `Z = 129 mm`, `+5.6 mm` motor clearance) → honest single-pass capacity **`18–21 balls`** (recommend `default_basket_capacity = 20`).
   - **Lightened Chassis Mass:** Total printed plastic cut to **`1,277 g` PETG+TPU** (**`1,125 g` Dark ASA + White PETG + TPU**, `< 1 kg` Dark ASA spool!). Total robot mass drops `~0.28 kg` (`~2.8–3.0 kg` loaded).

---

## 2. Proposed `protocol/tennisbot_spec.json` Updates (for `tools/sync_spec.py`)

```json
"camera_pose_default": {
  "mount_height_m": 0.437,
  "mount_height_range_m": [0.30, 0.45],
  "pitch_down_deg": 15.0,
  "pitch_tolerance_deg": 3.0,
  "intake_forward_offset_m": 0.178,
  "ramp_lip_forward_offset_m": 0.062,
  "funnel_half_width_m": 0.202,
  "wall_wiper_half_width_m": 0.202,
  "intake_lateral_offset_m": -0.052,
  "status": "v8_7_w_wide_ski_zero_clash_verified"
}
```
- Also recommend updating `"default_basket_capacity": 20` (from `24`) in `safety_and_fsm`.
- *(Note: `intake_forward_offset_m = 0.178` and `ramp_lip_forward_offset_m = 0.062` are measured from the exact lens `X_cad = 143.8 mm` to `P1` flap leading sweep `321.7 mm` and ramp floor lip `205.3 mm`. Relative to arch center `X_cad = 114.0 mm`, those values are `0.208` and `0.091`.)*

---

## 3. Exact Drop-In CAD Vertices for Physics Simulators (`AXLE_CAD_X = -0.098 m`, `x_axle = X_cad + 0.098`)

### Rigid Chassis Points
- `AXLE_CAD_X = -0.098`
- `wheel_half_y = 0.196` (`Ø86 mm` drive tires, `X_cad = -98 mm`)
- `pod_rear_x = -0.254`, `pod_half_y = 0.172`, `rear_chamfer_m = 0.014`, `rear_bulkhead_x = -0.270` (`Y = ±0.112`)
- `deck_taper_pts = ((0.132, 0.112), (0.196, 0.082))` (`x_axle = 0.230, 0.294`)
- `cheek_front_x = 0.278`, `cheek_half_y = 0.049` (`x_axle = 0.376`)
- `p1_x = 0.2648`, `p1_z = 0.0739`, `flap_r = 0.0569` (`x_axle_flap_lead = 0.4197`)
- `ramp_lip_x = 0.2053` (`x_axle = 0.3033` @ `Z = 2.5 mm`)
- `kw11_x = 0.194`, `kw11_half_y = 0.071` (`x_axle = 0.292`, striker rest at `X_cad = 0.200`, `4 mm` gap)
- `vl53l1x_front`: `X_cad = 0.240` (`x_axle = 0.338`), `Y = ±0.052`, `Z = 0.105`, yaw `±6.0°`
- `vl53l1x_rear_opt`: `X_cad = -0.270` (`x_axle = -0.172`), `Y = 0.0`, `Z = 0.105`, yaw `180°`

### V8.7-W Wide Sweeper Exact 2D Polyline (`s = +1` Left `dx = +6 mm`, `s = -1` Right `dx = 0 mm`)

| Segment | Z Height (mm) | CAD `(X, Y)` mm | Axle-Frame `(x_axle, y)` mm | Role / Mechanics |
| :--- | :---: | :--- | :--- | :--- |
| Root fairing (rigid on cheek) | `4..62 / 4..42` | `(202, 51.4s) → (264+dx, 52.8s)` | `(300, 51.4s) → (362+dx, 52.8s)` | Rigid cheek backing; closes ball-trap pocket |
| Tapered cantilever leaf (`7.2→6.0 mm`) | `4..42` | `(264+dx, 52.8s) → (310+dx, 195.0s)` | `(362+dx, 52.8s) → (408+dx, 195.0s)` | `17.8°` inward-rolling ball funnel; bends around `(362+dx, 52.8s)` (`k_tip ≈ 26–52 N/m`, `k_θ ≈ 0.59–1.18 N·m/rad`) |
| Leading curved ski tip (`2.4 mm`) | `4..66` | `(310+dx, 195.0s) → (302+dx, 200.8s)` | `(408+dx, 195.0s) → (400+dx, 200.8s)` | Smooth fence lead-in (outer face `±202.0 mm`, **`+6 mm > tires`**) |
| Flat `55 mm` sideways ski (`2.4 mm`) | `4..66` | `(302+dx, 200.8s) → (247+dx, 200.8s)` | `(400+dx, 200.8s) → (345+dx, 200.8s)` | Glides parallel along fence (`μ ≈ 0.12` w/ UHMW tape) |
| Trailing curved ski tip (`2.4 mm`) | `4..66` | `(247+dx, 200.8s) → (235+dx, 192.0s)` | `(345+dx, 200.8s) → (333+dx, 192.0s)` | Smooth reverse exit (`0` chain-link diamond fishhook!) |
| 3-pleat S-fold bellows (`1.6 mm`) | `4..28` | `(235+dx, 192s) → (212+0.5dx, 160s) → (230, 128s) → (208, 98s) → (200, 74s)` | `(333+dx, 192s) → … → (298, 74s)` | Ultra-soft accordion (`~0.08 N`), closes loop + presses `KW11-3Z` striker |

### Physics Modeling Guidance for `sim_multi_ball_edge.py` / `sim_fence_corner_physics.py`
1. **Cantilever leaf-spring kinematics:** Model each sweeper as a rigid ski+leaf assembly hinged at its root `(362+dx, ±52.8) mm` (`x_axle`), with linear torsional spring **`k_θ ≈ 0.88 N·m/rad`** (`0.59` warm – `1.18` cold TPU 95A), viscous damping, and rearward swing stop **`Δθ_max ≈ 60°`** (at `58°` rearward bend, ski nose tucks to `x_axle + |y| = 431.3 mm ≤ 459.5 mm` at `~2.8–5.5 N` push — full 90° corner capture!).
2. **Low-bounce TPU restitution & ski glide:** `e_tpu ≈ 0.05`; outer ski friction `μ_ski ≈ 0.12` (with optional UHMW tape) or `0.45` (bare TPU 95A).
3. **`KW11-3Z` trigger threshold:** Fires when sweeper rearward deflection exceeds `~5°–8°` (`~5–8 mm` striker stroke closing the `4 mm` rest gap).
4. **1-Pass Parallel Fence Sweep READY:** Because the outer ski sits at **`±202 mm`** (`+6 mm/side` past `±196 mm` outer tires) AND the inner funnel wall is forward-swept at `17.8°` (inward contact normal), Iteration 30's `Sweep-Priority` 1-pass parallel fence sweep works natively without rubbing the tires!

---

## 4. TennisBot V8.8 Zero-Blindspot CAD Delta (Verified `35/35` CSG `0.00 mm³` — 2026-12-10)
After an independent adversarial review caught 13 physical/kinematic blockers (`B1–B13`), 10 majors (`M1–M10`), and 6 minors (`m1–m6`), **V8.8** (`tools/check_cad_v88.py`: **35/35 exact CSG `0.00 mm³`**, B9 detent `0.000 mm` coaxial, `8/8` X1C plates `ALL OK`, `1,277 g` Dark ASA + White PETG + TPU, `27.9 h` @ `0.6 mm + TPU HF`) updates these exact software-facing parameters:

| Parameter | V8.7-W | **V8.8 Verified** | Notes |
| :--- | :---: | :---: | :--- |
| **`funnel_half_width_m` / `wall_wiper_half_width_m`** | `0.202` (`404 mm`) | **`0.206` (`412 mm`)** | `+4–10 mm/side` past `24–26 mm` tires; **uniform `52 mm` height (`Z=4..56`)** across leaf & `44 mm` flat ski (kills vertical step/twist & net fishhook; `0.00 mm³` clash at `58°` corner tuck!) |
| **`mount_height_m` (exact lens global)** | `0.437` `(143.8, 52.0, 437.3)` | **`0.439` `(143.8, 52.0, 438.6)`** | Exact `-15.0°` pitch, upright `+Z`, `0.000 mm` coaxial `-15°` mast/hood detent |
| **`ramp_lip_forward_offset_m`** | `0.062` (`X=205.3 @ Z=2.5`) | **`0.055` (`X=199.2 @ Z=3.5`)** | Raised lip to `Z=3.5 mm` (`+2.81 mm` court clearance even on `36 mm` casters) |
| **`intake_forward_offset_m`** | `0.178` (`X=321.7`) | **`0.178` (`X=321.5`)** | Unchanged within `0.2 mm` |
| **Front `2× VL53L1X` poses** | `(240, ±52, 105)` | **`(238, ±58, 105)`** | Forward-facing (`+X`, `±6°` yaw) cheek flange + `6 mm` sun visor, slotted M2 fits both `GY-VL53L1X` & Pololu |
| **`KW11-3Z` trigger mechanism** | S-fold bellows tip | **Direct `3.6 mm` TPU striker tongue** | Pushes open-front vertical `KW11-3Z` directly (`> 1.5–3.0 N`, `+1.2 mm` rest air gap); S-fold ribbon decoupled purely as closed return |
| **`default_basket_capacity`** | `20` | **`20`** | Strict flat-bottom rigid basket `≤ 308×208×115 mm` |


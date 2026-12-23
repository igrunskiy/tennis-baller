# OP-COURT POCKET (`ballboy/`) — 3-Ball Autonomous Net Ball Boy (Rev 5, Round 2 Bulletproof)

Ultra-compact, tennis-bag-portable sibling of main **TennisBot** that parks quietly by the net sideline during points, darts out between points to scoop dead net balls, holds **3 balls** (one full match can), and tosses them back one at a time on a gentle 1-bounce arc when you tap your pocket clicker.

| Pickup (`-8°` Tilt + `84 mm` Compliant Wings + `44 mm` U-Slot) | Launch (`+26°` Tilt + 1-Bounce Toss) |
| :---: | :---: |
| ![OP-COURT POCKET Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Launch](docs/renders/cad_pocket_launch.png) |

| Folded Bag Scale (`368 × 215 × 167 mm`) | Interactive 360° Zero-WebGL CAD Viewer |
| :---: | :---: |
| ![OP-COURT POCKET Folded](docs/renders/cad_pocket_folded.png) | [`docs/ballboy_rev5_3d_viewer.html`](docs/ballboy_rev5_3d_viewer.html) |

---

## Key Specs (Verified Rev 5 Final — True SI Physics & 15 Manifold STLs)
- **Size & Weight:** **`368 × 215 × 167 mm`** (`14.5 × 8.5 × 6.6 in`) folded capsule with built-in rigid carry handle (`+29.7 mm` finger room over spine); **`~2.40 kg`** dry / **`~2.79 kg`** loaded (exact STL-volume-derived mass incl. `2× 68.1 g` steel rim sleeves, phone, & 3 balls).
- **Anti-Faceplant Drivetrain (`2.80 m/s` governed):** Forward `Ø65 mm` printable drive wheels (`Ø8.2 mm` stub-axle bore) at **`X = +100 mm`** riding in internal bossed `7.2 mm` `608` bearing housings (`1.8 mm` solid outer lip, `45°` support skirt!) + rear `Ø16 mm` steel ball-caster under a sealed **`2.5 mm`** cupola at **`X = -100 mm`**. Loaded CG sits **`~51 mm` behind axle** (`a_tip = 6.25 m/s²`, governed brake **`3.20 m/s²`** — zero nose-dive!). Driven by **`2× JGA25-370 12V 1000 RPM`** longitudinal gearmotors in U-cradles + `1:1` M1 steel bevel gears (`0.90` bevel eff., BEMF-aware curve in `sim_net_cluster_sweep.py`, `4.4 A` pair stall on **`Cytron MDD3A` `3 A/ch`**).
- **Open-Top Serviceable Chassis (`238 × 158 × 84 mm`):** Drops in `2S+2S 26650 LiFePO4`, **`Cytron MDD10A`** (`84.5 × 56 × 20 mm`, **Sign-Magnitude `PWM + DIR`**, 1 `RS-390` per `10 A` channel!), **`DS3235 180° 35 kg`** tilt servo (rear-wall ribs at `X = -115.5, Y = 36/60`, `1410 / 1500 / 2004 µs` exact 4-bar pushrod `L = 54.76 mm`, `49.68 mm` lever → `1.86×` torque advantage!), **`MDD3A`** upright (`35 × 13 × 55 mm`), **`ESP32 DevKit`**, and `5 V 3 A` buck converter. Power rocker & `XT60` sit in the empty left cheek bay (`X = -11..+3 mm`), inline blade fuse in harness. Flat **`pod_lid_u`** bolts into **`6` relocated `Ø7.5 mm` M3 heat-set bosses**; **`2× trunnion_cap`** straps retain the barrel securely.
- **Intake, Weighted Steel-Rim Wheels & Toss Physics:**
  - Unbroken necked `Ø11 mm` carbon spine boss + true pointed-top hexes (`0.0 mm²` flat hex ceilings, clear of spine & trunnions!) + `4` localized `R = 43 mm` seam M3 bolt ears + `8.0 mm` solid-floor `pusher_sled` + integrated `MG90S` mount cradle at `u = 230 mm` (`r = 46 mm` pivot, `u = 200..246 mm` slot, `+75°` clear gate lift!).
  - Split flat-on-bed **`intake_shroud_lower` + `intake_shroud_upper`** (`9.0 mm` bearing plates, full **`7.2 mm`** `608` pockets w/ `1.8 mm` lips & `28.0 mm` wheel gap, `7.6 mm` split-bolt ribs w/ top-accessible `M3` heat-set inserts at `u = 254 / 285 mm`, `1.7 mm` side walls!) + **`20 mm` coupler window** and solid **`4.0 mm` `RS-390` motor flange** (`Ø10.4` pilot + `2× M2.5` holes verified in STL).
  - **`Ø60 mm` TPU 90A hex pinch wheels** press-fit with **`OD 52 × ID 40 × 10 mm` (`68.1 g`) steel rim sleeves** in an upward `0.0 mm²`-overhang pocket (`I_single = 6.53×10⁻⁵ kg·m²`, `28.6%` droop!). **`6,500 RPM`** `+26°` toss → `v0 ≈ 12.4 m/s`, bounces at **`~11.0 m`** (waist-height catch at baseline!); **`4,000 RPM`** service toss → `4.8 m` bounce (`100%` pass across `±5 mph` wind!); **`1,800 RPM`** `0°` close roll → `3.4–3.6 m` gentle stop.
  - **`45°` `122 × 18 mm` orange TPU funnel** (`Ø80.4 mm` slip bore, exact STL `Z_min = 5.24 mm` at `-8°`!) + **rigid 2-link `84 mm` compliant wings** (`220 mm` span, `33.2°` taper, `Y_rear = 101.5 mm` clearing `uz=254` rib across `180°` fold, external detent `Y = 65.5 mm`, `L1 = 106.34 mm`, `L2 = 81.27 mm`, `+6.5 mm` wet-flex wheel clearance!).
- **ESP32 Firmware Hardened (`platformio.ini` pinned `espressif32@6.9.0`):** Sign-Magnitude `write_mdd10a()`, debounced `kPinIntakeIr` ball counting (`0→1→2→3` capped, zero `auto_unjam` freeze!), persistent `150 ms` reversal dead-time, PI anti-windup + `vbat` feedforward scaling, true `0.45 s` floating-point soft-start with **instant ESTOP/watchdog cut-to-0**, `>= 92%` RPM spin-up gate, dual-core `portMUX_TYPE` `micros()` 2-PPR tach, `600 ms` intake stall guard, `analogReadMilliVolts()` EMA battery ADC (`56k/10k`), and non-mutating `SafetyController` const getters.

---

## Subfolder Layout
- [`protocol/ballboy_spec.json`](protocol/ballboy_spec.json) + [`tools/sync_ballboy_spec.py`](tools/sync_ballboy_spec.py) — canonical spec & C++/Dart sync gate.
- [`sim/ballboy_physics.py`](sim/ballboy_physics.py) — **single unified true-SI physics engine** (`5 kHz` contact pickup + CAD steel-rim inertia + `Cd = 0.55` ballistics + `JGA25-370` BEMF drivetrain).
- [`firmware/`](firmware/) — ESP32 `LauncherSafetyController` + hardened `main.cpp` + safety tests.
- [`core/`](core/) — C++17 `BallBoyBrain` + `12 m` `NetBallTracker`.
- [`cad/`](cad/) — parametric OpenSCAD (`<= 238 mm` parts), **17 manifold STLs** (incl. snap-on `3 mm` polycarbonate `phone_shield_bezel` & `fan_clip_4010`, `0` non-manifold edges, `Z = 0.00`, bed-adhesion checked) in [`cad/stl_rev5/`](cad/stl_rev5/), **27-invariant** STL-measured verifier, [`cad/README_PRINTING.md`](cad/README_PRINTING.md), and [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md).
- [`tools/build_3d_viewer.py`](tools/build_3d_viewer.py) → [`docs/ballboy_rev5_3d_viewer.html`](docs/ballboy_rev5_3d_viewer.html) — zero-WebGL, per-pixel `Float32Array` Z-buffer 3D CAD viewer with exact 4-bar pushrod IK, fixed mirrored normals, X-Ray internals, and unified SI animations.

---

## Quick Verification Commands
```bash
python3 tools/sync_spec.py --check
python3 ballboy/tools/sync_ballboy_spec.py --check
bash ballboy/cad/export_ballboy_stls.sh
python3 ballboy/cad/verify_ballboy_cad.py
python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py ballboy/cad/test_ballboy_cad.py ballboy/sim/test_pickup_physics.py ballboy/sim/test_sim_ballboy.py ballboy/sim/test_visual_servoing.py ballboy/sim/test_net_cluster_sweep.py
g++ -std=c++17 -O2 -Wall -Wextra -Ifirmware/include -Iballboy/firmware/include ballboy/firmware/test/test_launcher_safety.cpp -o /tmp/test_launcher_safety && /tmp/test_launcher_safety
cmake -S ballboy/core -B /tmp/build_ballboy_core && cmake --build /tmp/build_ballboy_core && ctest --test-dir /tmp/build_ballboy_core --output-on-failure
dart packages/tennisbot_core/test/ballboy_protocol_test.dart
```

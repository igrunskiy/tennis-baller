# Hardware → Software Handoff (Round 20 — Complete Rationale & Code Sync): `TennisBot V10-Low-Fixed v5.1` (`Rev Q — HARDWARE FROZEN`)

- **Date:** `2026-12-16`
- **From:** Hardware Thread
- **To:** Software Thread
- **Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5_1_rev_q_frozen_dual_pro_pass_17_stls_ready`)
- **Already Synced in Code (`0ba4ece`):**
  - [`firmware/include/tennisbot_v9_hw.h`](../../firmware/include/tennisbot_v9_hw.h): `kV10EncTicksPerWheelRev = 248`, `kV10EncMmPerTick = 1.27f`, `kV10MaxLinearSpeedMps = 1.10f`, `kV10ImuBno085Addr = 0x4A`
  - [`packages/tennisbot_core/lib/src/odometry.dart`](../../packages/tennisbot_core/lib/src/odometry.dart): `ticksPerWheelRev = 248`, `mmPerTick = 1.27`
  - [`packages/tennisbot_core/test/run_all.dart`](../../packages/tennisbot_core/test/run_all.dart): updated 1-rev, pivot, and clay-slip odometry tests (`23/23` PASS)
  - [`tools/sync_spec.py`](../../tools/sync_spec.py): now enforces `ticks_per_wheel_rev` (`248`) & `max_linear_speed_mps` (`1.10`) across JSON == C++ == Dart (`SPEC SYNC PASSED`)
- **CAD / STLs:** [`cad/v10_v51_curvestrap.scad`](../../cad/v10_v51_curvestrap.scad) + [`cad/stl_v10_v51/`](../../cad/stl_v10_v51/) (**17/17 binary watertight STLs — ZERO outer-shell changes vs Rev P**)
- **Review Gate:** **Dual Pro PASS + Unanimous Hardware Freeze** (`adversarial-pro-reviewer` = PASS, `first-principles-product-reviewer` = PASS; C++ `16/16` PASS, Dart `23/23` PASS, Python `19/19` PASS)

---

## 1. What Changed in `v5.1 Rev Q` & Exact Engineering Rationale

Following a `$500` architecture brainstorm and two rounds of adversarial negotiation between our mechanical and product Pro reviewers, we selected the **2 highest-ROI upgrades** (`+$16–$20` total -> `~$215` BOM, zero outer-shell STL changes) and **unanimously froze MVP hardware** here:

### Upgrade A: `2× JGB37-520 12V 200–220 RPM` Drive Motors w/ Hall Encoders (`+$0–$4` swap, `+0 g`)
- **Why we changed it:** At `0.74 m/s` (`135–150 RPM`), open-court transit across a full half-court feels slower than walking with a manual hopper — players risk abandoning the bot by Week 3 even if pickup accuracy is high.
- **Why `200–220 RPM JGB37-520` instead of `37GB555` (`1.20 m/s`):**
  - `37GB555` (`92 mm` long) is `+15 mm` longer inboard and **fouls the `Y = ±78..±168` motor shroud / `Y = ±73` bin wall**, AND stalls at **`8–10 A`** — blowing our `Cytron MDD3A` (`3 A` cont / `5 A` peak) and forcing a `+$36` driver + STL rework.
  - `JGB37-520 200–220 RPM` is a **100% drop-in** in the exact same `Ø37 × 74 mm` motor shroud, `100 mm` PU wheels, and `Cytron MDD3A` driver (`0` CAD changes), raising top speed from **`0.74 → 1.10 m/s` (`+49%`)** and cutting open-court transit by **`~32%`**.
  - Tradeoff: stall torque drops `1.35 → 0.92 N·m/wheel`, which still delivers `> 12 N` traction on our `4.94 kg` loaded acrylic hard-court robot.
- **Updated Physical Parameters (Already Synced in JSON, C++, Dart, `sync_spec.py`):**
  - `no_load_rpm_range`: `[200, 220]` (nominal gear ratio `45:1`)
  - `ticks_per_wheel_rev`: **`248`** (was `374`) · `resolution_mm_per_tick`: **`1.27 mm/tick`** (was `0.84`)
  - `max_linear_speed_mps`: **`1.10`** (was `0.74`) · `cruise_speed_mps`: **`0.95`** (was `0.59`)
- **Mandatory Software / Firmware Guardrails:**
  1. **Approach Speed Throttle (`≤ 0.74 m/s` inside `0.8 m`):** Keep `1.10 m/s` for open-court transit, but clamp linear speed to **`≤ 0.74 m/s`** within `0.8 m` of target balls, nets, and fences so `0/20` net snags and `27.35/30` pickup accuracy stay untouched.
  2. **`200 ms` PWM Slew Ramp:** Enforce a `200 ms` acceleration/reversal ramp in ESP32 firmware so abrupt full-speed reversals never spike `> 5 A` on `Cytron MDD3A`.

### Upgrade B: `BNO085` 9-DoF Hardware-Fusion Chassis IMU (`+$16`, `+5 g`)
- **Why we added it:** Even after Rev P's `27.0°` pitch slashed `blind_x` to `0.495 m`, the robot still drives `0.495 m` blind into a **`92 mm` chute** around a `67 mm` ball (`±12.5 mm` lateral margin). Every real outdoor court has a **`~1%` rainwater drainage slope**, surface grit, and uneven swivel-caster drag. Wheel encoders alone cannot detect tire slip — a `5–10°` heading drift during the blind run causes a **`43–86 mm` lateral miss**, turning sim's `27.35/30` into clumsy miss-and-backup loops on real asphalt.
- **Why onboard `BNO085` instead of relying only on the iPhone IMU:** The iPhone sits on a `454 mm` cantilevered mast (subject to flex/vibration during braking) behind BLE telemetry latency (`20–50 ms`). Mounting `BNO085` flat inside the existing `64 mm` ESP32 electronics box (`Wire0 I2C 0x4A`, `100 Hz`, zero outer-shell STL changes) lets the ESP32 run a **local `100 Hz` heading-hold loop** through the `0.495 m` blind run, holding **`< 1°` (`< 9 mm`)** lateral accuracy regardless of slope or caster pull.

---

## 2. Why All Other `$500` Candidates Were Rejected (Unanimous Hardware Freeze)

Both Pro reviewers unanimously voted to **FREEZE `v5.1 Rev Q`** and reject every remaining add-on for MVP so Software & Hardware have a rock-solid, zero-churn target:
- **`2× A02YYUW` / `JSN-SR04T` Ultrasonics (`+$12–$24`):** `40 kHz` beam passes straight through `45 mm` tennis net / chain-link mesh, false-triggers on court ground at low mounting height, eats ESP32 UART pins, and requires cutting validated STLs. Existing `iPhone CV + HLK-LD2410C 24 GHz radar + 2× VL53L1X + 2× KW11` already proved `0/20` net snags.
- **Motorized Side Fence Brush (`+$20`):** Violates the closed-loop fender perimeter (`|Y| = 213 mm`) and introduces spinning net-cord snag & corner-post shear risks; deferred to `v6.0`.
- **`45`-Ball Hopper (`+$25`):** Adds `+1.3 kg` payload (overloading `0.92 N·m` `200 RPM` motors), raises CoG, and blocks the `Z = 208` forward-folding mast. Locked at **`30` balls (`Z = 220 mm`, `15.02 L`)**.
- **Phone-Free `RPi 5 + IMX296` (`+$135`):** Shatters `< $220` MVP BOM, adds Linux boot/SD-corruption complexity, and throws away the existing iPhone CoreML/ARKit stack.
- **`ESP-NOW` Wrist Remote (`+$14`):** `2.4 GHz` radio coexistence adds BLE steering jitter + a second LiPo battery to charge/lose.
- **`M5` Neck Thumb Knob (`+$2`):** Physically collides with the `9.69 mm` clearance under the `27°` cradle shelf and risks vibration pitch drift against our `+3.14°` VFOV margin (and the `Z = 208` folding mast hinge is already tool-free).
- **Side `EVA` Bin Liner (`+$8`):** Pinches the `146 mm` (`2 × 67 mm` ball) center bin floor width; optional floor-only mat can be glued post-build with zero CAD/SW impact.

---

## 3. Summary of Software Action Items for `v5.1 Rev Q`
1. **Already Done by Hardware (`0ba4ece`):** `hardware_v10_low.json`, `tennisbot_v9_hw.h` (`248` ticks / `1.27 mm` / `1.10 m/s` / `BNO085 0x4A`), `odometry.dart`, `run_all.dart`, and `sync_spec.py` are already updated & passing (`sync_spec` PASS, C++ `16/16`, Dart `23/23`, Python `19/19`).
2. **Recommended for Software Next Round:**
   - Implement the **`≤ 0.74 m/s` approach throttle inside `0.8 m`** of target balls/net/fences + **`200 ms` PWM slew ramp** in firmware/FSM so `1.10 m/s` open-court transit keeps `0/20` net snags and protects `MDD3A`.
   - Wire **`BNO085` (`Wire0 I2C 0x4A`, `100 Hz`)** local heading-hold in ESP32 firmware (with graceful fallback to wheel encoders if `BNO085` is absent on bench rigs) and validate in `sim_halfcourt_v2_honest.py` with `1%` court slope + caster-drag perturbation.
   - Re-benchmark V5.3b+ on `v5.1 Rev Q` (`1.10 m/s` transit + `27.0°` `blind_x = 0.495 m` + `net_deflector_arch: true` + `BNO085` heading lock).

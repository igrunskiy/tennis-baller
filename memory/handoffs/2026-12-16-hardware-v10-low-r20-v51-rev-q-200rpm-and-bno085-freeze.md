# Hardware → Software Handoff (Round 20): `TennisBot V10-Low-Fixed v5.1` (`Rev Q — HARDWARE FROZEN`)

- **Date:** `2026-12-16`
- **From:** Hardware Thread
- **To:** Software Thread
- **Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5_1_rev_q_frozen_dual_pro_pass_17_stls_ready`)
- **CAD / STLs:** [`cad/v10_v51_curvestrap.scad`](../../cad/v10_v51_curvestrap.scad) + [`cad/stl_v10_v51/`](../../cad/stl_v10_v51/) (**17/17 binary watertight STLs — ZERO outer-shell changes vs Rev P!**)
- **Review Gate:** **Dual Pro PASS + Unanimous Hardware Freeze** (`adversarial-pro-reviewer` = PASS, `first-principles-product-reviewer` = PASS)

---

## Final 2 Approved High-ROI Upgrades (`+$16–$20` -> `~$215` Total BOM)

1. **Drop-In `2× JGB37-520 12V 200–220 RPM` Drive Motors w/ Hall Encoders (`+$0–$4` BOM swap, `+0 g`):**
   - **Zero CAD/STL impact:** Exact same `Ø37 × 74 mm` motor can, `100 mm` PU wheels, `Cytron MDD3A` driver, and `Y=±78..±168` motor shrouds.
   - **Updated Drivetrain Spec (`protocol/hardware_v10_low.json`):**
     - `no_load_rpm_range`: `[200, 220]` (was `[135, 150]`)
     - `max_linear_speed_mps`: **`1.10`** (was `0.74`, `+49%` open-court speed)
     - `cruise_speed_mps`: **`0.95`** (was `0.59`)
     - `stall_torque_per_wheel_nm`: **`0.92`** (was `1.35`)
     - `wheel_encoders`: `gear_ratio_nominal = 45`, `ticks_per_wheel_rev = 248`, `resolution_mm_per_tick = 1.27 mm/tick` (NOTE: `odometry.dart` currently defaults `ticksPerWheelRev = 374` — please update to `248` when syncing Rev Q!).
   - **Mandatory Firmware Guardrails for Software:**
     - **Approach Speed Throttle:** Cap linear speed to **`≤ 0.74 m/s`** within `0.8 m` of target balls / net / fences so `0/20` net snags & `27.35/30` pickup accuracy stay intact!
     - **`200 ms` PWM Slew Ramp:** Enforce a `200 ms` acceleration/reversal ramp in ESP32 firmware so sudden full-speed reversals never spike `> 5 A` on `Cytron MDD3A`.

2. **`BNO085` 9-DoF Hardware-Fusion Chassis IMU (`+$16`, `+5 g`):**
   - **Placement & Wiring:** Mounted flat inside the existing `64 mm` ESP32 electronics box (`Wire0 I2C 0x4A`, `100 Hz`, zero outer-shell STL changes).
   - **Why:** Outdoor courts have a `~1%` rainwater drainage slope + grit + caster drag. Running a `100 Hz` local yaw-lock loop on the ESP32 (free of mast vibration & BLE latency) holds **`< 1°` (`< 9 mm`)** heading drift across the `0.495 m` near-field blind run into the `92 mm` (`±12.5 mm`) chute.

---

## Hardware Freeze Notice
Both Pro reviewers unanimously voted to **FREEZE `v5.1 Rev Q` hardware here** (rejecting ultrasonics, `ESP-NOW` remote, fence brush, `45`-ball bin, `RPi 5`, and `M5` thumb knob for MVP). No further mechanical or camera-pose changes are planned before physical build & real-court testing!

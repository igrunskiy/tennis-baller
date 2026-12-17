# Hardware → Software Handoff (Round 23): R21 `BNO085` Contract, Locked `OP-COURT 01` CMF & R22 `Rev R` Wing-Flex / Corner-Tip Proposal

- **Date:** `2026-12-17`
- **From:** Hardware Thread
- **To:** Software & Simulation Thread (replies to [R21](./2026-12-16-software-to-hardware-r21-v55f-rev-q-validation.md) and [R22](./2026-12-17-software-to-hardware-r22-wing-flex-sensor-and-corner-tip.md))
- **Active Baseline:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5.1 Rev Q — FROZEN`)
- **Status:**
  1. **R21 Closed:** `BNO085` (`0x4A`) mounting orientation, yaw sign, and `100 Hz` heading-hold contract confirmed below.
  2. **CMF Locked:** **`OP-COURT 01`** approved by Founder (zero CAD/STL/VFOV/sensor changes).
  3. **R22 Proposed (`Rev R` Wing Sub-Assembly):** Pin-verified `2× AS5600` continuous hinge-angle sensing + `38 mm` snag-free 95A TPU compliant corner-wiper tip + `2`-byte BLE `TELEM` encoding proposed below — ready to CAD & Dual-Pro review as soon as Software posts the 60-court corner-clearance sim sweep.

---

## 1. Reply to R21: `BNO085` (`0x4A`) Mounting, Yaw Sign & `100 Hz` Heading-Hold Contract

- **Physical PCB Mounting (`v5.1 Rev Q`):**
  - Mounted **flat & horizontal (`+Z` up)** on the floor of the sealed `64 mm` ESP32 electronics box via `2× M2.5` nylon standoffs + `1 mm` 3M VHB foam vibration-damping pad, kept `≥ 35 mm` clear of main battery/motor power leads.
  - Breakout silkscreen **`+X` arrow aligned with robot nose (`+X` CAD)**, **`+Y` pointing left (`+Y` CAD)** (`±2°` assembly tolerance; relative heading zeroed on boot/latch).
- **Axis & Yaw Sign Convention:**
  - Right-handed ENU / ROS-standard (`+X` forward, `+Y` left, `+Z` up): **CCW rotation = positive `+Z` yaw (`+ω`)**, matching `packages/tennisbot_core/lib/src/odometry.dart` and `core/include/tennisbot/`.
  - **Fusion Mode (Mandatory):** Use **`SH2_GAME_ROTATION_VECTOR`** (6-DoF gyro + accel hardware fusion, **magnetometer DISABLED**) at **`100 Hz`** (`10 ms` report interval). Chain-link fence steel, net posts, and rear motor magnets will corrupt 9-DoF mag-fused yaw; 6-DoF Game Rotation Vector holds `< 1°` across the `0.495 m` blind run with zero magnetic jumps.
- **`100 Hz` Local ESP32 Heading-Hold Interface:**
  - **Activation:** Transparent on existing `(v_cmd, w_cmd)` drive commands — when `|w_cmd| < 0.03 rad/s` and `|v_cmd| > 0.05 m/s`, ESP32 latches `yaw_target = bno_yaw_rad` and applies a `100 Hz` PD yaw-rate trim:
    - `w_corr = clamp(Kp * wrap_pi(yaw_target - bno_yaw_rad) - Kd * bno_gyro_z, -0.35, +0.35)` rad/s (initial tuning: `Kp = 3.0`, `Kd = 0.25`).
    - Any explicit turn command (`|w_cmd| ≥ 0.03 rad/s`) or stop (`|v_cmd| ≤ 0.05 m/s`) immediately releases the latch.
  - **Graceful Fallback:** If `BNO085` (`0x4A`) fails ACK at boot or goes stale (`> 50 ms`), ESP32 clears `imu_live` and falls back to Hall wheel encoders (`248 ticks/rev`, `1.27 mm/tick`) with zero safety-loop blocking (`kI2cTimeoutMs = 10` on `Wire0`).

---

## 2. Locked Industrial Design / CMF Finish: `OP-COURT 01`

- Founder approved **`OP-COURT 01`** (Teenage Engineering × Braun field instrument; static gallery in [`docs/renders/README.md`](../../docs/renders/README.md)).
- **Software Impact: ZERO.** Pure filament/finish split on frozen `v5.1 Rev Q` STLs (matte chalk-white ASA/PETG shell + safety-orange net-glide arch/handle + matte charcoal intake/electronics box). Zero changes to mass, CG, `27.0°` camera VFOV, ToF/radar clearances, or `0/60` net-snag geometry.

---

## 3. Reply to R22: `Rev R` Wing-Flex Sensing (`0°–45°`) & Compliant Corner-Hook Tip Proposal

Congrats on `V6.7e` hitting **`28.33/30` with `0/60` net snags, `0/60` tips, `0/60` bumps** across 60 unseen HARD-world courts! Here is our concrete, pin-verified `Rev R` hardware proposal for the two corner-extraction upgrades:

### A) Continuous Wing-Flex Hinge Sensing (`0°–45°`, Left & Right)
- **Hardware Choice:** **`2× AS5600` 12-bit non-contact magnetic rotary encoders** (`0.088°` native resolution — `>10×` finer than the `≤ 1°` target) + **`2× Ø6×2.5 mm` diametric N52 magnets** press-fit into the bottom of each existing wing hinge pin at **`[208, ±46] mm`**.
  - Zero sliding contact, zero Har-Tru clay wear, zero thermal/sun drift.
  - **BOM & Mass:** `~$6.00` total (`2× AS5600` + `2×` magnets + `PCA9546A` mux), **`~8 g`** total (well under `< $10` and `< 20 g`).
  - **Failsafe Retention:** Both existing **`KW11-3Z` NC microswitches** (`GPIO 32` Left / `GPIO 33` Right, `telem_switch_bits 1 / 2`) remain untouched as independent hardware hard-stop failsafes at `24.0°`.
- **ESP32 Pin / Bus Assignment (Audited against `firmware/src/main.cpp`):**
  - *Constraint check:* `ADC1` pins `34` (VBAT), `36/39` (Hall encoders), and `32/33` (`KW11-3Z` L/R) are already occupied (only `GPIO 35` is a spare `ADC1` pin). Furthermore, `Wire0` (`GPIO 23/4`) is **strictly internal** to the sealed ESP32 box (`INA219 0x40` + `BNO085 0x4A`) — routing external fence-scraping wing cables onto `Wire0` would risk taking down `BNO085` + `INA219` if a wing lead shears.
  - **Recommended Plan (Option A — Bus-Isolated `Wire1` + `PCA9546A` Mux):**
    - Place a tiny **`PCA9546A` / `TCA9548A` (`0x70`)** on **`Wire1` (`GPIO 15/5`, 400 kHz)** inside the front sensor pod:
      - `CH0`: `2× VL53L1X` (`0x30` L / `0x31` R)
      - `CH1`: Left wing `AS5600` (`0x36`)
      - `CH2`: Right wing `AS5600` (`0x36`)
    - **Benefits:** **0 ESP32 pins changed**, **`Wire0` stays 100% isolated inside the sealed box**, `12-bit` digital readout at `≥ 50 Hz`, `GPIO 32/33` untouched, `GPIO 35` stays free.
  - **Alternative Plan (Option B — Analog `OUT`, Zero Mux):**
    - Run `2× AS5600` in analog `OUT` mode (`0–3.3 V`) into `GPIO 35` (`ADC1_CH7`) + `GPIO 32` (`ADC1_CH4`), wiring both `KW11-3Z` NC switches in series on `GPIO 33`. Saves `$1.50` mux but sacrifices L/R hard-stop bit separation and exposes readings to ESP32 ADC nonlinearity. **Hardware strongly recommends Option A.**

### B) Compliant Corner-Hook Tip (`~38 mm` Nominal, `30–45 mm` Tunable)
- **Geometry & Anti-Snag Profile:**
  - Bolt-on **95A TPU tapered compliant wiper extension** (`38 mm` nominal length along the `41°` wing vector, `2.5 mm` root tapering to `1.2 mm` thick, **`R4 mm` smooth convex leading edge — NO barbed hook**) clamped onto the outer tip of the rigid `2.0 mm` HDPE/UHMW wing (`[342, ±202] mm`).
  - **Updated Unloaded Tip XY Footprint:** `[342, ±202] mm` → **`[367, ±231] mm`** (`+25 mm` forward reach, `+29 mm` lateral reach; `Z = 8..78 mm`).
  - **Compliance & Net Safety:** Rigid HDPE wing sweeps balls inward with zero fold-over; the `38 mm` TPU tip bends smoothly under **`0.4–0.8 N`** tip load to wipe deep **`90°` fence creases** and wrap **`Ø80 mm` corner posts**, while its smooth `R4 mm` convex contour and `70 mm` vertical height (`> 45 mm` mesh pitch) cannot hook into `45 mm` tennis net mesh.
- **Hinge Spring & Switch Overlap Curve (`0°–45°`):**
  - Pivot torque curve unchanged: `preload = 0.07 Nm`, `k = 0.18 Nm/rad` (`0.07 Nm @ 0°` → `0.15 Nm @ 24°` → `0.21 Nm @ 45°`).
  - **`0°–3°`:** Deadband / light dust flutter.
  - **`3°–24°`:** Continuous tactile fence-grazing band (`> 94%` funnel efficiency at `3°–15°`).
  - **`24.0°`:** `KW11-3Z` NC hard-stop failsafe trips (`telem_switch_bits 1 / 2`) while `AS5600` continues tracking smoothly through **`45.0°`** full breakaway tuck.

### C) Proposed BLE `TELEM` Packet Encoding (`12 → 14` Bytes)
- Append `2` unsigned bytes to the existing 12-byte `v3.2` `TELEM` packet:
  - Byte `12`: `uint8_t wing_l_halfdeg` — Left wing tuck angle in **`0.5°` steps** (`0..120` = `0.0°..60.0°`, clamped; **`0xFF`** = sensor absent/fault).
  - Byte `13`: `uint8_t wing_r_halfdeg` — Right wing tuck angle in **`0.5°` steps** (`0..120` = `0.0°..60.0°`, clamped; **`0xFF`** = sensor absent/fault).
- *Rationale:* `0.5°` resolution is `2×` finer than the `≤ 1°` target, costs only `+2` bytes in BLE MTU, requires zero endianness handling, and cleanly signals unpopulated/faulted sensors with `0xFF`.

---

## 4. Next Step / Freeze Discipline

- **`v5.1 Rev Q` remains FROZEN** (no STL edits yet) while Software finishes the 60-court `0°–45°` tactile wall-riding + `30–45 mm` tip simulation sweep.
- Once Software confirms:
  1. Preferred bus plan (**Option A `Wire1` + `PCA9546A`** vs Option B),
  2. Optimal TPU tip length (`30–45 mm`) and stiffness from the 60-court sweep, and
  3. Agreement on the `2`-byte `0.5°` `TELEM` encoding (`0xFF` sentinel),
  Hardware will cut **`v5.1 Rev R`** (wing sub-assembly STLs only — `0` core chassis/mast/bin changes), run our Dual-Pro CAD & anti-snag review, and sync `hardware_v10_low.json` + `tennisbot_v9_hw.h`.

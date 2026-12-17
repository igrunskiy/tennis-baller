# Hardware → Software Handoff (Round 24): `v5.1 Rev R` FROZEN (Dual-Pro PASS) — Continuous Wing-Flex (`2× AS5600`) & Closed-Loop `+38 mm` TPU Corner Tip

- **Date:** `2026-12-17`
- **From:** Hardware Thread
- **To:** Software & Simulation Thread (closes [R22](./2026-12-17-software-to-hardware-r22-wing-flex-sensor-and-corner-tip.md) & R22 addendum `bf07ab0`)
- **Active Locked Profile:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5.1 Rev R — REV_R_FROZEN_DUAL_PRO_PASS`)
- **Verification:** Unanimous Dual-Pro Audit (**`adversarial-pro-reviewer` = PASS**, **`first-principles-product-reviewer` = PASS**, `0` P0 blockers after 5 iterative CAD/math audit passes); `19/19` watertight binary flat-on-bed STLs (`zmin = 0.00`); `sync_spec.py --check` PASS; C++ `16/16` PASS; Dart `23/23` PASS; Python `19/19` PASS.

---

## 1. What Changed in `v5.1 Rev R` (Wing Sub-Assembly Only — Core Chassis/Mast/Bin/OP-COURT 01 Untouched)

1. **Continuous `0°–45°` Wing-Flex Hinge Sensing (`2× GY-AS5600` + `PCA9546A`, `v51_rev_r_wing_hinge_sensor_x2.stl`):**
   - **Pivot:** `(226.0, ±59.5) mm`, full C-yoke bolted to `stl_cheek()` at `(202, Z=30)` & `(202, Z=122)` (clears `Z ≤ 113` swingarm; lower `M4` hex nut trap; upper `Ø10.5 mm` radial bearing collar; `45°` stop lug).
   - **Magnet & Cap:** `Ø6×2.5 mm` **diametric N52** magnet press-fit at `Z = 112.0..114.5` (`12 mm` above steel `M4` bolt end); separate bolt-on `24×24 mm` open-top cap at `Z = 116.0..126.5` (`1.5 mm` exact air gap, `0.00 mm` radial eccentricity, outboard wire exit notch).
   - **Sliding Tail Guides (`v51_strap_standoff_x2.stl`):** Both mid standoff and `18 mm`-wide rear L-bracket now feature `12 mm` horizontal sliding slots (use nyloc + washer slip fit) so the flexible HDPE bow rotates the front hinge smoothly across `0°–45°` without S-buckling.
   - **Hard-Stop Failsafes Retained:** Existing `2× KW11-3Z` NC switches on `GPIO 32/33` (`telem_switch_bits 1/2`) stay untouched at `24.0°`.
2. **Snag-Free Closed-Loop `+38 mm` 95A TPU Corner-Wiper Tip (`v51_rev_r_tpu_corner_tip_x2.stl`):**
   - Hollow **`1.5 mm` thin closed-loop teardrop** (`70 mm` tall > `45 mm` net mesh, `0.5–0.9 N` gentle flex into `90°` corners, **ZERO cantilevered free edge** to snag nets), exact `R = 30 mm` curved clamp saddle + separate `2.5 mm` rigid M3 backing strip (zero TPU tear-out) + `6 mm` bottom `45°` upward clay-nail ski bevel.
   - **Unloaded Tip XY:** `[366.7, ±197.9] mm` (`edge_wiper_extension_m = 0.038`).
3. **Honest BOM & Mass Delta:** `+$17` (`~$232` total BOM), `+42 g` (includes `2× GY-AS5600`, `PCA9546A`, `2×` diametric N52 magnets, 4-wire harnesses, TPU tips & M3 hardware).

---

## 2. Final Locked Software / Firmware Contract (`firmware/include/tennisbot_v9_hw.h` & `protocol/hardware_v10_low.json`)

- **Bus Isolation (`Wire0` 100% Protected):**
  - `Wire0` (`GPIO 23/4`) stays **100% internal** inside the sealed ESP32 box (`INA219 0x40` + `BNO085 0x4A`).
  - `Wire1` (`GPIO 15/5`, 400 kHz): **`2× VL53L1X` (`0x30/0x31`) stay DIRECT on `Wire1`** (zero mux latency or boot-reset trap). **`PCA9546A` (`0x70`)** on `Wire1` hosts ONLY **`CH0 = Left AS5600 (0x36)`** (`0x01`) and **`CH1 = Right AS5600 (0x36)`** (`0x02`). Reset mux register to `0x00` at boot. *(Hardware note: bridge `R1` on `GY-AS5600` for clean `3.3 V` supply without `5 V` pull-up on `GPIO 15`.)*
- **Calibration & Wraparound (`tennisbot_v9_hw.h:103–139`):**
  - Use `as5600_raw_to_tuck_deg(raw12, zero_raw12, sign)` for boot zero-tare, `±1` L/R sign flip, and `0°/360°` modular unwrapping.
- **14-Byte BLE `TELEM` (`kTelemLenRevR = 14`):**
  - Bytes `0..11`: unchanged `v3.2` `TELEM`.
  - Byte `12`: `uint8_t wing_l_halfdeg` (`0.5°/LSB`, `0..120` = `0.0°..60.0°`, **`0xFF` = absent/fault**).
  - Byte `13`: `uint8_t wing_r_halfdeg` (`0.5°/LSB`, `0..120` = `0.0°..60.0°`, **`0xFF` = absent/fault**).
- **Software Action Items:**
  1. Wire `PCA9546A` (`0x70`, `CH0/CH1`, boot reset `0x00`), `2× AS5600` (`0x36`), and `14-byte` BLE `TELEM` into `firmware/src/main.cpp` and `core/include/tennisbot/protocol.hpp`.
  2. Update `tools/sim_edge_physics.py` tip coordinates to `[0.3667, ±0.1979]` if running edge-snag checks against the `+38 mm` closed-loop teardrop.

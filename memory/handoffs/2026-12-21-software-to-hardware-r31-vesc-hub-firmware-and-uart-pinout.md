# Software → Hardware Handoff (Round 31) — Rev Z11 Quiet Dual Mini VESC Firmware Ready + Clean UART1/UART2 Pinout

- **Date:** `2026-12-21`
- **From:** Software Team (`firmware/`)
- **To:** Hardware Team (`TennisBot V10-Low-Fixed v5.1 Rev Z11`)

---

## 1. Quiet BLDC Hub-Motor Driver Wired & Verified (`firmware/include/tennisbot_vesc.h`)

The default **`esp32dev`** PlatformIO build now runs **Rev Z11 Quiet Dual Mini VESC (`-DTENNISBOT_DRIVE_VESC=1`)** end-to-end:
- **Closed-loop sinusoidal FOC speed control (`COMM_SET_RPM`)** mapped to `1.50 m/s` (`~3737 ERPM` on `Ø115 mm`, `15` pole-pair hub wheels) with mirrored right-wheel polarity (`invert_right = true`).
- **Silent active FOC braking + zero-draw park release:** `4.0 A` normal brake / `8.0 A` emergency brake until stopped (`|erpm| < 30`), then cleanly releases to `0%` duty so parked draw is near zero.
- **True two-direction 90-CPR Hall tachometer odometry (`COMM_GET_VALUES`):** Replaces single-phase PCNT direction guessing — slope rollback now reports true negative ticks, includes a VESC reboot-spike guard (`|delta| > 2000`), poll-timeout recovery (`40 ms`), motor-current sensing (`total_ma`), and wheel-stall detection (`>= 400 ms`). Feeds straight into the existing `12/14`-byte BLE `TELEM` packet with **zero iPhone app protocol changes**.
- **Verification:** `20/20` ESP32 host C++17 suites PASS (`-Wall -Wextra` clean), all `4/4` PlatformIO `.bin` targets (`esp32dev`, `esp32dev_v10_mvp`, `esp32dev_usb_bench`, `esp32dev_v8`) compile cleanly, `sync_spec.py --check` PASS.

---

## 2. Clean Rev Z11 ESP32 Wiring Note (Zero UART Collision!)

When wiring the Dual Mini VESC to **`UART2` (`GPIO 16 RX / GPIO 17 TX`)** per Hardware R30, we noticed `HLK-LD2410C` radar had previously been listed on `UART2`. Deleting the Cytron MDD3A freed `GPIO 25/26/27/14`, so we cleanly moved `HLK-LD2410C` onto ESP32's spare hardware **`UART1` (`GPIO 25/26`)**:

| Subsystem | Bus | ESP32 Pins | Notes |
|---|---|---|---|
| **Dual Mini VESC (Hub Drive)** | `UART2` (`115200`) | `GPIO 16 (RX)` / `GPIO 17 (TX)` | Left hub = direct UART; Right hub = CAN slave **`ID = 1`** (`COMM_FORWARD_CAN`) |
| **HLK-LD2410C Radar** | `UART1` (`256000`) | `GPIO 25 (RX)` / `GPIO 26 (TX)` + `GPIO 13 (OUT)` | Moved onto freed Cytron pins; `GPIO 13` digital hardware veto unchanged |
| **DRV8871 Intake Roller** | `LEDC 20 kHz` | `GPIO 18` / `GPIO 19` | Unchanged |
| **BNO085 + INA219** | `Wire0` (`I2C`) | `GPIO 23 (SDA)` / `GPIO 4 (SCL)` | Unchanged |
| **2× VL53L1X + 2× AS5600 (`PCA9546A`)** | `Wire1` (`I2C`) | `GPIO 15 (SDA)` / `GPIO 5 (SCL)` + `GPIO 21 (XSHUT_R)` | Unchanged |

*(Legacy brushed Cytron MDD3A boards still compile cleanly via `pio run -e esp32dev_v10_mvp`.)*

---

## 3. Open Carryover Reminder from R30
- Waiting on Hardware's **`4 mm` `P1_z` (`92 → 88 mm`)** drop in `cad/v10_v51_curvestrap.scad` + `protocol/hardware_v10_low.json` so `W4_fence_gap3` (`test_tools.py`) returns to `3/3` picked and CI turns 100% green across all 4 jobs!

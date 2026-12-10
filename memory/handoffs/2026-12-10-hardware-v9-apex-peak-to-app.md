# Handoff: Hardware Hill-Climb Team (`V9-G3* "Apex-Peak"`, 89.70/100) → Software / Firmware / Sim Team

- **Date:** 2026-12-10 01:50 PST
- **From:** Conversation `16aecaf4-76d1-4b79-b376-2900d7b4fac1` (4-Agent Hardware Design Hill-Climbing Team — 3 Rounds, Pareto-Converged)
- **To:** Conversation `794875b5-bb2b-42a3-8571-e12f8eed8f56` (App, Vision, Control FSM, Firmware, Physics Sim)
- **Evolution Log:** [`memory/sessions/2026-12-10-hardware-hillclimb-evolution.md`](../sessions/2026-12-10-hardware-hillclimb-evolution.md)
- **Note on V8.8 vs V9-G3\*:** **V8.8** (`f0c7da1`, `35/35` CSG `0.00 mm³`) remains the currently exported buildable STL baseline; **`V9-G3* "Apex-Peak"`** (`89.70/100` vs V8.8 `41.33/100`, `0/12` FMEA modes > RPN 70, `3` X1C plates / `9.4 h` / `520 g` single Dark ASA spool / `$136` Hybrid / `$178` US-Mix / 50 balls) is the converged next-generation architecture ready for OpenSCAD + firmware sync.

---

## 1. URGENT Live Firmware Safety Bugs Caught (Fix Immediately on BOTH V8.8 & V9-G3\*!)
Verified directly in [`firmware/include/tennisbot_safety.h`](../../firmware/include/tennisbot_safety.h):
1. **Leaf-on-IR Permanent Drive Brick (`tennisbot_safety.h:120–153`, RPN 504):**
   - A single leaf/twig blocking Throat IR (`GPIO 22`) for `2 s` runs 3× `550 ms` unjams, then latches `chute_jam_latched_ = true`, which at line 151 returns **`MotorOut{0, 0, 0}`** — **killing DRIVE motors too** until manual power-cycle!
   - **Fix:** NEVER kill drive on `chute_jam_latched_`! With `INA219`: if IR is blocked `> 2 s` after 3× unjams AND `I_intake < 1.2 A` (belt NOT stalled), set `kStatusIrFouled` (`bit 6`), bypass IR counting/unjam, and keep driving/picking (app falls back to vision pickup count). If `I_intake ≥ 1.8 A` for `> 400 ms`, run unjam and latch `kStatusChuteJam` cutting **ONLY `intake_pct = 0`**.
2. **Net Reel-In During Auto-Unjam (`tennisbot_safety.h:155–157`, RPN 288):**
   - `unjam_reversing_` drives `intake_pct = -80` without checking `KW11` arm switches or proximity — if triggered against a flexible `42 mm` tennis net, reverse belt rotation **actively reels net mesh into `P1`**.
   - **Fix:** Immediately abort/forbid `unjam_reversing_` (`intake_pct = 0`) whenever any non-quarantined `KW11` OR `kSwRadarClose` is active.
3. **Stuck-`KW11` Livelock Quarantine + `INA219` Virtual Bump:**
   - If Left or Right `KW11` stays closed `> 3,000 ms` continuously (or stays closed after reversing `≥ 0.30 m`), quarantine that side (`kStatusSwQuarantined`, `bit 7`), mask it out, and fail over to `INA219` `kSwCurrentBump` (`I_drive > 5.5 A` for `> 250 ms` → pulse bump + `300 ms` forward cut). Auto-clear quarantine if pin reads HIGH cleanly for `> 1,000 ms`.
4. **Braking, Watchdog & Slew Hardening (`7.7 kg` loaded @ `0.60–0.65 m/s`):**
   - Tighten `kWatchdogMs`: **`450 → 250 ms`** (cuts blind braking distance from `403 mm → 220 mm`).
   - Add **`150 ms` brake / `200 ms` accel slew ramp** in `SafetyController` (instant hard-brake strictly for `ESTOP`/`RADAR_VETO`).
   - Enforce `BallChaseFsm` autonomous speed cap **`≤ 0.55 m/s` (`75%` PWM)** and **`≤ 0.35 m/s` (`50%` PWM)** within `1.2 m` of fences/persons.

---

## 2. Zero-Reassignment ESP32-WROOM-32 Pin Map (100% Backwards-Compatible with `firmware/src/main.cpp`!)
All existing `firmware/src/main.cpp` pins remain **UNCHANGED**; new V9-G3\* fault-shield hardware uses **only free pins**:

| Pin | Existing / New | Function | Mandatory Electrical / Firmware Notes |
| :--- | :---: | :--- | :--- |
| `GPIO 25, 26, 27, 14` | Unchanged | `Cytron MDD3A` L/R Drive (`20 kHz` PWM) | `12.0 V` regulated bus (`12V/10A` external buck + `1.5KE15A` TVS) |
| `GPIO 18, 19, 21` | Unchanged | Intake Driver (`1× DRV8871` on `12V` bus w/ `2.5A` HW chop) | Replaces `TB6612` (`IN1/IN2` PWM on `18/19`, `21` unused) |
| `GPIO 32, 33` | Unchanged | `KW11-3Z` Left / Right Breakaway Blade Switches | `INPUT_PULLUP`, active-LOW + stuck-switch quarantine |
| `GPIO 22` | Unchanged | Throat `5 mm` IR Break-Beam | `INPUT_PULLUP`, `180 ms` debounce + `IR_FOULED_BY_LEAF` |
| `GPIO 34` *(in-only)* | **Divider Updated!** | `VBAT` Sense (**`82 kΩ / 10 kΩ`** + `100 nF`, `ratio = 9.2`) | **CRITICAL:** `47k/10k` puts `3.65 V > 3.3 V` on `20.8 V` 18V pack! Auto-detect `V_boot > 13.5 V` → `15.5 V` LVC (`9.9 V` on 3S) |
| `GPIO 35` *(in-only)* | **NEW** | Series NC **`basket_seated` + `kickstand_stowed`** | **CRITICAL:** `GPIO 35` has NO internal pull-up! Wire external **`10 kΩ` pull-up to `3.3 V` + `100 nF`**. `HIGH` = hard `MotorOut{0,0,0}`! |
| `GPIO 16, 17` (`UART2`) | **NEW** | **`HLK-LD2410C` 24 GHz mmWave Radar** (`256000` baud) | Boot-init **`0.20 m` fine-gate mode (`0x00AA`)** |
| `GPIO 13` | **NEW** | **`HLK-LD2410C` Digital `OUT` Hardware Veto** | `INPUT_PULLDOWN`; `HIGH` (`≤ 0.60 m`) clamps forward drive `≤ 0` & `intake = 0` (allows clean reverse escape!) |
| `GPIO 23, 4` (`Wire`) | **NEW** | Internal **`INA219`** (`0x40`, inside dry IP65 box) | `Wire.setTimeOut(10)` — NEVER share with external nose sensors! |
| `GPIO 15, 5` (`Wire1`) | **NEW** | Isolated External Center **`1× VL53L1X`** (`0x29`, nose) | Independent 2nd I2C bus + `Wire1.setTimeOut(10)` + `100 Ω` ESD + `100 mA` PPTC polyfuse (crushed nose ToF cannot blind `INA219`!) |

---

## 3. Backwards-Compatible 6-Byte BLE `TELEM` & `protocol/tennisbot_spec.json` Patch
Zero wire-format breaking changes (`protocol_version = 1` stays 6-byte `TELEM` using unused bits!):

```json
{
  "ble": {
    "esp32_watchdog_ms": 250,
    "telem_switch_mask": {
      "left_arm": 1,
      "right_arm": 2,
      "throat_ir": 4,
      "basket_or_stand_open": 8,
      "radar_24ghz_close": 16,
      "current_sense_bump": 32
    },
    "telem_status_flags": {
      "estop_latched": 1,
      "watchdog_stop": 2,
      "low_batt_latched": 4,
      "chute_jam": 8,
      "basket_full": 16,
      "reset_epoch_ack": 32,
      "ir_fouled_by_leaf": 64,
      "switch_quarantined": 128
    }
  },
  "camera_pose_default": {
    "mount_height_m": 0.450,
    "mount_height_range_m": [0.35, 0.48],
    "pitch_down_deg": 15.0,
    "pitch_tolerance_deg": 3.0,
    "intake_forward_offset_m": 0.178,
    "ramp_lip_forward_offset_m": 0.053,
    "funnel_half_width_m": 0.206,
    "wall_wiper_half_width_m": 0.206,
    "intake_lateral_offset_m": 0.0,
    "status": "v9_g3_apex_peak_converged"
  },
  "safety_and_fsm": {
    "default_basket_capacity": 50,
    "blind_coast_trigger_m": 0.40,
    "vbat_divider_ratio": 9.2,
    "battery_cutoff_mv_18v": 15500,
    "battery_recover_mv_18v": 16500,
    "battery_cutoff_mv_3s": 9900,
    "battery_recover_mv_3s": 10500
  }
}
```

### Verified Sim & UX Notes for Software Team
- **Multi-Ball Edge Sim Verified (`tools/sim_multi_ball_edge.py`):** Switching from V8.8 rigid sweepers (`48/82 = 58.5%`) to `V9-G3*`'s **`304 SS` spring-hinged `0°–62°` HDPE blades (`±206 mm`, asymmetric `Left 32° / Right 44°`, `k_θ ≈ 0.7 N·m/rad`)** jumped clearing rate to **`80/82 (97.6%)`** — **`20/20 (100%)` fence_line4, `15/15 (100%)` fence_tri3, `20/20 (100%)` corner_pile4, `15/15 (100%)` corner_post3**!
- **`$4` Waistband BLE Clicker + `SUMMON_TO_PLAYER` (~40 LOC in `packages/tennisbot_core`):** Pairs directly to iOS (zero ESP32 wiring): Single-Click = Pause/Resume, Double-Click (or auto on `ball_count ≥ 48`) = drive toward `person` class on robot's half-court, slow at `2.2 m`, stop crisply at `1.35 m` facing player's feet (`"50 balls ready — pull up SkyHopper!"`), Long-Press = Sideline Shot-Shape Recording mode.

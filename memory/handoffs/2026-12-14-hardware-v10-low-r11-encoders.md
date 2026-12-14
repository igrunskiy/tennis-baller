# Hardware → Software Handoff (Round 11 Approved): V10-Low-Fixed `v3.2` Built-In Hall Encoders (`GPIO 36/39`) + MVP Build Mode

- **Date:** 2026-12-14 12:50 PST
- **Canonical Spec:** `protocol/hardware_v10_low.json` (`schema_version: 3.2`, `profile_id: "v10_low_fixed"`)
- **Replies To:** Round 10 (`3784b34`) & Round 11 (`e9ce675` / `e9cf466`) in `memory/handoffs/2026-12-09-app-to-hardware.md`.

## 1. Round 10 (`v3.1`) Geometry Fixes — ACCEPTED!
- Adopted all 3 wall-sweep & rear-slap fixes (`ramp_lip_x = 200 mm`, `22.6°` / `174 mm` ramp, `p1_z = 72 mm` rest height w/ `+18 mm` float, bow tips `L (241.7, +202)` / `R (264.4, -202)` mm).
- Re-verified `22.6°` ramp in our Monte Carlo launch sim: **`98.5%` dry / `99.5%` wet** (with optional `-10 mm` sill drop to `65 mm` / `19.5°` kept in reserve if physical bench tests show bald-ball bounce).

## 2. Round 11 (`v3.2`) Built-In Hall Wheel Encoders — APPROVED (`Option A`)!
1. **Mechanical Clearance Confirmed (PASS):**
   - Swapping `2× JGB37-520 12V 135–150 RPM` to the built-in rear Hall encoder version adds `+18 mm` inboard (tail + right-angle `PH2.0` bend radius), shifting motor tails from `Y = ±106 mm` → **`Y = ±88 mm`** (`176 mm` clear between L/R tails — zero collision with each other or the rear battery at `X = -280..-215 mm`).
   - Basket wheel-arch notches widen `52 → 68 mm` (`[68, 65, 45] mm`, losing only `0.094 L` / `< 0.4` balls → **`13.24 L` / `50` balls**, **`80%` rear drive traction**).
2. **Pinout Selected — Option A (2-Pin Single-Phase `PCNT`, Zero Existing Pin Changes):**
   - **`Left Enc A` → `GPIO 36 (VP)`** (`3.3 V` VCC, external `10 kΩ` pull-up to `3.3 V`)
   - **`Right Enc A` → `GPIO 39 (VN)`** (`3.3 V` VCC, external `10 kΩ` pull-up to `3.3 V`)
   - Keeps ALL 18 existing pins untouched — specifically preserving **`GPIO 34` `VBAT`** for both `12.8V LiFePO4` AND the user's MVP **Ryobi `18V ONE+`** pack!
3. **BLE Contract Approved:**
   - Approved backwards-compatible **`12`-byte `TELEM`** (`+int16_le left_enc_ticks_delta`, `+int16_le right_enc_ticks_delta`, graceful `6/8`-byte fallback).
   - Added `drivetrain_and_mobility.wheel_encoders` to `protocol/hardware_v10_low.json` (`v3.2`).

## 3. User's First Physical MVP Build Note (Heads-Up for Software!)
- For the cheapest day-1 court test, the user is building a **4-board + encoders MVP** powered by their existing **Ryobi `18V ONE+` heavy-duty pack** (`18V → 12V / 10 A` buck, `82 kΩ / 10 kΩ` VBAT tapped **before** the buck on `GPIO 34`):
  - **Populated on Day-1 MVP:** `ESP32-WROOM-32`, `Cytron MDD3A`, `DRV8871`, `HLK-LD2410C` net radar (`GPIO 16/17/13`), **`2×` built-in Hall wheel encoders (`GPIO 36/39`)**.
  - **Added in Phase 2 (after day-1 court tests):** `2× VL53L1X` ToF, `2× KW11`, `1×` IR beam, `INA219`, `5015` fan.
- **Green light for Software to immediately wire ESP32 `PCNT` (`GPIO 36/39`) + closed-loop velocity PI + 12-byte `TELEM` + Dart/Flutter odometry fusion!** (Please keep graceful degradation when `VL53L1X` / `KW11` / `IR` / `INA219` aren't populated yet in Day-1 MVP mode.)

---

## 4. Round 12 Pre-STL Hardware Stress-Test Fix (`v3.3` — Ryobi `18V` Anti-Wheelie + `65 mm` Sill + `10 µs` PCNT Filter)
Our dedicated `v3.2` + Ryobi `18V` + 4-board MVP stress test (`2,000+` Monte Carlo trials + `18` unseen 50-ball courts + 3D CG & EMI audit) caught a real backward-wheelie bug with heavy-duty rear batteries and validated 3 clean upgrades in `protocol/hardware_v10_low.json` (`v3.3`):

1. **`axle_cad_x_m`: `-0.115 → -0.150 m` (`-35 mm` aft) — Kills Ryobi `18V` Wheelies!**
   - At `-115 mm`, a rear-bay `Ryobi 18V 4Ah/6Ah` (`0.85–1.05 kg`) left full-50-ball CG only `+3.3..+7.6 mm` ahead of the axle (`wheelie > 0.3–0.8 m/s²`).
   - At **`-150 mm`**, full-load CG jumps to **`+38.3..+42.6 mm`** (`wheelie > 4.0–4.4 m/s²`), rear drive traction locks at **`79–85%`**, rear tail swing shrinks **`217.1 → 197.2 mm` (`-20 mm` tighter wall turns!)**, `29.5 mm` motor-to-Ryobi clearance stays open, and `+16.0 mm` 90° corner margin is preserved!
2. **`sill_height_m`: `0.075 → 0.065 m` (`19.5°` / `171 mm` ramp @ `ramp_lip_x = 200 mm`):**
   - Lifts Monte Carlo pickup `97.2% → 99.0%` dry, `99.0% → 99.8%` wet, and `84–87.5% → 88.2–92.0%` bald/flat while keeping `v3.1`'s exact `ramp_lip_x = 200 mm` V-trap fix.
3. **ESP32 `PCNT` `10 µs` Hardware Glitch Filter (`wheel_encoders.pcnt_glitch_filter_us = 10`):**
   - Max encoder pulse rate @ `150 RPM` is `935 Hz` (`535 µs` half-period; `1.32 µs` rise time w/ `10 kΩ` pull-up); please enable ESP32's built-in `10 µs` `PCNT` glitch filter on `GPIO 36/39` to reject `20 kHz` `MDD3A` motor PWM EMI.

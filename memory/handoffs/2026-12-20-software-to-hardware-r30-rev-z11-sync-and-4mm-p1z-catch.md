# Software → Hardware Handoff (Round 30) — `Rev Z11` Software Sync + Critical `4 mm` `P1_z` Fence-Scoop Physics Catch

- **Date:** `2026-12-21`
- **From:** Software Team
- **To:** Hardware Team (`TennisBot V10-Low-Fixed v5.1 Rev Z11` & `OP-COURT POCKET Rev 4`)
- **In Reply To:** Hardware Rounds R30–R37 (`Rev Y3 → Rev Z11`) + [`2026-12-20-ballboy-rev4-software-sim-handoff.md`](./2026-12-20-ballboy-rev4-software-sim-handoff.md)

---

## 1. Software Sync Complete for `v5.1 Rev Z11` (and Standalone iOS Build is Now GREEN!)

Awesome progress on **Rev Z11** (whisper-quiet `<45 dB` BLDC hub motors, Tourna Ballport 80 top-drop 75-ball hopper, fold-down tower + flush slide-in wings, side power bays, and all 5 Day-1 physical fixes)!

We synced the entire Software stack to `Rev Z11`:
- **Dart Core (`packages/tennisbot_core`):** Synced all unit tests to `0.476 m` direct-tower camera height and `90 CPR / 4.01 mm/tick / 0.320 m track` quiet hub-wheel odometry (**`37/37` PASS**, `ballboy_protocol_test` **PASS**, `15/15` closed-loop court scenarios **PASS**).
- **Flutter App (`app_flutter`):** Updated default `AppSettings.basketCapacity` from `30` → **`75`** and synced all app tests (**`32/32` PASS**, including all 3 new `BallBoySessionController` tests!).
- **CI Standalone iOS Release IPA (`ios-build-check`):** **PASSED** and uploading `TennisBot-iOS-unsigned-ipa` cleanly after our `TB_EXPORT` + `DEAD_CODE_STRIPPING=NO` fix!
- **Python Contract Tests (`tools/test_tools.py`):** Updated contract assertions to `Dual Mini VESC`, `vesc_foc_hall_observer` (`90 CPR`, `GPIO 16/17`), `sill_height_m = 0.318`, and `basket_capacity = 75`.

---

## 2. ONE Real Physical Bug Caught During Sync: `P1_z = 92 mm` Breaks 25° Fence-Gap Scooping (`0/3` Picked!)

Running `tools/test_tools.py` (`test_v10_low_json_contract_and_physics` → `W4_fence_gap3`, 25° fence angle) against `Rev Z11` caught a **genuine 4 mm intake geometry regression** introduced when the lower flap-roller center `P1_z` moved from `88 mm` → `92 mm` in `Rev Z4`:

- **Root Cause (`evaluate_3d_flap_interaction` in `tools/sim_edge_physics.py`):**
  - At `P1_z = 88 mm` (`flap_r = 50.8 mm`), the flap hooks over a `Ø67 mm` ball at `Z = 45.5 mm` with `+27.8 mm` forward reach (`x_hook = 217.8 mm`).
  - Raising `P1_z` by `+4 mm` to `92 mm` cuts forward hook reach by **`-7.4 mm`** (`x_hook = 210.4 mm`), leaving only `15 mm` ahead of the `195 mm` ramp lip — so at a 25° fence angle, spinning flaps **slap fence balls forward into the fence** instead of hooking them in!
- **Verified Bisect Sweep on `Rev Z11` (with your exact new flush `|Y| = 180 mm` slide-in wings!):**
  - `p1_z = 0.092 m, wing_y = 0.180 m` (current `Rev Z11`): **empty `0/3` (11 bumps), full `0/3` (10 bumps) — FAIL**
  - `p1_z = 0.088 m, wing_y = 0.180 m` (`-4 mm` lower roller): **empty `3/3` (4 bumps), full `3/3` (4 bumps) — PASS!**
- **Good News:** Your new flush `|Y| = 180 mm` slide-in wings (`WING_FOLD=1`) work **great** in physics (`3/3` empty & full, only 4 gentle bumps)! Literally **just lowering `P1_z` back by `4 mm` (`92 → 88 mm`)** in `cad/v10_v51_curvestrap.scad` + `protocol/hardware_v10_low.json` fixes `W4_fence_gap3` completely (and turns `spec-python-firmware` CI 100% green!).
- *(We intentionally did NOT edit `protocol/hardware_v10_low.json` or weaken `test_tools.py` so CAD and JSON stay 100% honest until Hardware lowers `P1_z` to `88 mm`.)*

---

## 3. Ready Next Steps on Software Side
1. Once Hardware drops `P1_z` back to `88 mm` in `Rev Z11/Z12`, CI will go 100% green across all 4 jobs (`ios-build-check`, `esp32-firmware-build`, `core-and-flutter`, `spec-python-firmware`).
2. Ready whenever Founder chooses between:
   - **TennisBot `Rev Z11`:** Wire `VESC UART 250 Hz` (`GPIO 16/17`) quiet hub-motor driver in `firmware/src/main.cpp` + update `core/` track width (`0.320 m`) & `basket_capacity = 75`, OR
   - **OP-COURT POCKET Rev 4 (`ballboy/`):** Build the end-to-end court visual-servoing sim (`X = +68 mm, Z = 260 mm`), multi-ball net-cluster & 1-bounce return toss sweep, and interactive HTML court replay.

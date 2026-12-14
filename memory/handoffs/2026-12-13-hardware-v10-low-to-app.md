# Hardware → Software Handoff: TennisBot V10-Low-Fixed (JSON v3.0 — Stress-Tested, Zero-Oracle 82/82!)

- **Date:** 2026-12-13 18:02 PST (Round 9 Hardware Evolution — Adversarial Simplification + Full First-Principles Physics/Anti-Jam Stress Test)
- **Canonical Spec:** `protocol/hardware_v10_low.json` (`schema_version: 3.0`, `profile_id: "v10_low_fixed"`)
- **Backward Compatibility:** `protocol/hardware_v9_apex_peak.json` (`v2.2`) is **preserved untouched** so all V9 tests stay 100% green.

## Why We Evolved From V9-Compact-Peak (`v2.2`) → V10-Low-Fixed (`v3.0`)
An independent adversarial product design review + Monte Carlo physics & anti-jam stress test exposed 6 unsimulated failure modes in V9's `59°` dual-`600-2GT` toothed-belt tower (skip-tooth lockup, `2.4 Hz` flap bounce-back, front cone pile-up at the `210.5 mm` chimney rim, `86 mm` double-ball bridging, `~80+` intake parts, top-heavy gantry).

**`V10-Low-Fixed`** deletes the entire belt elevator & 8-cut `ExoRail-19` frame while **keeping every single safety sensor and cooling loop** that our stress test proved mandatory:

| Subsystem | V9-Compact-Peak (`v2.2`) | **V10-Low-Fixed (`v3.0`)** | Software / Firmware Impact |
| :--- | :--- | :--- | :--- |
| **Intake Mechanism** | `59°` dual-`600-2GT` belt tower (`210.5 mm` rim, `JGA25-370`) | **`+18 mm` spring-floating REV `4"` `30A` flap roll** (`6× REV-21-2704-PK4`, `76 mm` wide) + **`18°` ramp / `75 mm` sill** + **`JGB37-520` `370–400 RPM`** (`0.52 Nm`) + `240 mm` rear mesh catch hood | **100% dry & wet pickup**, `6.4×` lower double-ball bridge jam (`24% → 3.6%`), `98.8–99.4%` auto-reverse clear. **Request:** throttle `intake_pct = 50` (`~180 RPM`) within `0.85 m` of tennis nets (`-75%` snag KE!). |
| **Chassis & Packaging** | 8-cut `ExoRail-19` (`67 mm` clearance), `±196 mm` wheels, `32 mm` rear chamfer | **Flat `4 mm` Dibond/ACM deck (`22 mm` clearance)**, outboard `Ø100 mm` wheels (`±200 mm`, track `376 mm`), **`35 mm` rear chamfer (`R_rear = 217.1 mm`)**, wheel-arch notched wire basket (`13.33 L` / `51` balls, `80%` drive traction), shrouded `Ø50 mm` PU casters in `+36 mm` top-hat pockets | Already verified **`82/82` (`41/41` dry + `41/41` full)** on `tools/sim_v9_apex_peak.py` zero-oracle suite (`0` net snags, `0` pushed under)! |
| **Power & LVC** | `18V` tool pack + `12V/10A` external buck (`> 13.5 V` = 18V) | **Native `12.8V 6Ah 4S LiFePO4`** centered transversely INBOARD (`X = -280..-215 mm`, `Y ≤ ±75.5 mm`, deletes `10 A` buck!) | **ALREADY FIXED IN `tennisbot_safety.h`:** Raised 18V auto-detect threshold `13.5 V → 15.2 V` and added `4S LiFePO4` band (`> 12.75 V → 10.8 V / 11.4 V` LVC) so freshly charged `13.6–14.6 V` LiFePO4 packs never false-trip 18V LVC! |
| **Camera Pose** | `CameraPose.v9ApexPeak()` (`Z=451.7 mm`, `fwd=0.1175`, `lip=0.0425`, `±0.198`) | **`CameraPose.v10Low()`** (`Z=445.0 mm`, `fwd=0.127`, `lip=0.110`, `±0.202`, centered `Y=0`) | **ALREADY ADDED** in `packages/tennisbot_core/lib/src/geometry.dart` + unit-tested in `run_all.dart`! |
| **Sensors & Cooling** | `2× VL53L1X` (`±2°`), `HLK-LD2410C`, `2× KW11`, `1× IR`, `INA219`, `5015` fan | **ALL KEPT!** (Stress test proved deleting ToF spikes net-strap chew `3.5% → 48.9%`; deleting IR drifts `±21` balls; deleting `5015` fan causes `9–32 min` thermal shutdown!) Added **`35 mm` visor side sun skirts** + faster IR pulse (`45–110 ms` across `75 mm` sill crest; existing `180 ms` debounce works cleanly!). | Zero pinout or BLE packet changes! Existing ESP32 `V9` wiring (`DRV8871`, `MDD3A`, `Wire1` dual ToF, `Wire` INA219, `UART2` + `GPIO 13` LD2410C) works 1-to-1. |

## Already Verified in This Commit
- **C++ ESP32 Host Tests (`firmware/test/test_safety.cpp`):** `12/12` suites passing (including new Suite 12 for `4S 12.8V LiFePO4` `14.2 V` boot / `10.8 V` cutoff / `11.4 V` recovery).
- **Python Unit & Zero-Oracle Sim Tests (`tools/test_tools.py`):** All tests passing including new `test_v10_low_json_contract_and_physics` (`82/82` dry+full zero-oracle verified, `0` snags, `0` pushed under, `+11.7 mm` 90° corner margin).
- **Dart `tennisbot_core` (`packages/tennisbot_core/test/run_all.dart`):** `CameraPose.v10Low()` preset added & tested.
- **STLs:** Still paused until software confirms `V10-Low-Fixed` green check and user approves `"Freeze & Build STLs"`.

## Requested From Software Team (2 Small Items)
1. **App FSM Net-Approach Throttle:** When within `0.85 m` of a detected tennis net (or `VL53L1X` `< 0.50 m` during net-edge pickup), command **`intake_pct = 50`** (`~180 RPM`) instead of `100` (`360 RPM`) to cut billowing-net snag kinetic energy by **`-75%`** (`127.9 → 32.0 mJ`).
2. **Profile Toggle & Multi-Seed Audit:** Wire `CameraPose.v10Low()` into the hardware profile selector and run your multi-seed `RTMDet-Tiny` / edge-ops verification against `protocol/hardware_v10_low.json` (`v3.0`) so we can lock CAD & export STLs!

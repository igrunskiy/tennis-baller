# Hardware → Software Handoff R14 — V10-Low-Fixed v4.3 (Hard-Court Optimized)

- **Date:** 2026-12-15
- **Hardware Spec:** `protocol/hardware_v10_low.json` (`schema_version: 4.3`)
- **Status:** Hard-court optimized, verified by **un-cheated full-dynamics PyBullet** (`tools/sim_pybullet_v10_honest.py`, Pro QA **PASS**) + permanent **`adversarial-pro-reviewer`** CAD/Visual audit (**PASS**, `0` critical blockers). Pre-STL freeze.

## Delta vs `v4.2` (Software Impact = Zero Breaking Changes!)
1. **Zero Electrical / Pin / BLE / Encoder / CameraPose Breaking Changes:**
   - `CameraPose.v10Low()` is **unchanged** vs `v4.2`: `[135, 0, 445] mm`, **`-15.0°`** (`0.5x` ultrawide `86°` VFOV, now unified in CAD + JSON + Dart), `intakeForwardOffsetM = 0.055 m`, `rampLipForwardOffsetM = 0.050 m`, `funnelHalfWidthM = 0.202 m`.
   - All ESP32 pins (`GPIO 36/39` Hall encoders w/ `10 µs` PCNT filter, `GPIO 34` pre-buck VBAT, `Wire1` dual `VL53L1X`, `HLK-LD2410C` radar, `MDD3A`, `DRV8871`) and `12`-byte `TELEM` are **100% unchanged** (`[env:esp32dev_v10_mvp]` stays valid).
2. **Flutter App Basket Capacity Synced (`50 → 30`):**
   - Updated `HardwareProfile.v10Low.defaultBasketCapacity` in `app_flutter/lib/services/settings_store.dart` from `50 → 30` to match `hardware_v10_low.json` (`30` max / `28` nominal).
3. **Hard-Court Mechanical Upgrades (No Software Tuning Needed):**
   - **5 mm Hard-Court Seam Clearance:** Chamfered cheek leading edges (`Z = 10 → 6 mm`) + `RAMP_LZ = 6.8 mm` (`Z_underside = 5.52 mm > 5.0 mm`, flexible `1 mm` UHMW skirt under) — verified `crossed_cleanly: True` in honest PyBullet.
   - **Low-Bog `+18 mm` Roller Float:** `P1_Z = 88 mm` rest + `+18 mm` upward float inside closed `Z = 82..122` cheek slots (`CHEEK_Z1 = 136`, brow `Z = 170..192`) + real 2-leg motor L-bracket.
   - **Zero Braking Spill / Pitch:** Full upper front basket baffle (`Z = 128..216`) above anti-rollback tines (`pitch = [-0.01°, 0.00°]` across `0 → 0.74 → 0 → -0.45 m/s`), UHMW slick wing tape (`μ = 0.14`), flared `r = 42 mm` caster bolt flanges, attached non-clipping visor (`+51.3° > +43°` half-VFOV).
   - **Note on Software V3.1b (`eccd1e4`):** Already picked up our `v4.2` funnel & net safety cleanly (`36/36` zero-tip zero-bump, `-36%` net snags).

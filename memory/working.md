# Working Memory — TennisBot Hardware Thread

- **Last Updated:** `2026-12-13 18:03 PST`
- **Active Candidate Profile:** **`TennisBot V10-Low-Fixed`** (`protocol/hardware_v10_low.json`, `schema_version: 3.0`, `profile_id: "v10_low_fixed"`)
  - **Core Architecture:** Underslung `4 mm` matte-black Dibond/ACM deck (`22 mm` clearance, `35 mm` rear chamfers `R_rear = 217.1 mm`), **`+18 mm` spring-floating `REV 4" 30A` flap roller** (`6× REV-21-2704-PK4`, `1/2"` hex shaft) + **`18°` ramp / `75 mm` sill** + **`JGB37-520` `370–400 RPM`** + `240 mm` rear black mesh catch hood, outboard `Ø100 mm` PU wheels (`±200 mm`) + wheel-arch notched `51`-ball wire basket (`80%` rear drive traction), centered inboard `12.8V 6Ah LiFePO4` (no `10 A` buck), shrouded `Ø50 mm` PU casters in `+36 mm` top-hat pockets.
  - **Mandatory Stress-Tested Retentions:** `2× VL53L1X` ToF (`±2°` toe-in), `HLK-LD2410C` 24 GHz radar, `2× KW11-3Z` closed-loop teardrop bows (`38.3 mm` stagger, `±202 mm`), `1×` sill-crest IR ball counter (`INA219` reserved for `≥1800 mA` jam/auto-reverse), `5015` 5V phone blower + reflective Al visor with `35 mm` side sun skirts.
- **Synced to Software (`origin/main`, Round 9):**
  - `protocol/hardware_v10_low.json` (`v3.0`) + registered in `protocol/tennisbot_spec.json` (`v9` preserved untouched).
  - `firmware/include/tennisbot_safety.h` & `test_safety.cpp`: Fixed `4S 12.8V LiFePO4` boot auto-detect (`>15.2 V` = 18V, `>12.75 V` = LiFePO4 `10.8/11.4 V`, `<=12.75 V` = 3S LiPo `9.9/10.5 V`).
  - `packages/tennisbot_core/lib/src/geometry.dart` & `run_all.dart`: Added `CameraPose.v10Low()`.
  - `memory/handoffs/2026-12-13-hardware-v10-low-to-app.md`: Full Round 9 handoff requesting `50%` PWM net-approach throttle & multi-seed check.
- **STLs:** Paused per user (`"Do not waste time building 3d print files until final version is approved"`). Do NOT export/commit STLs until user explicitly approves `"Freeze & Build STLs"`.

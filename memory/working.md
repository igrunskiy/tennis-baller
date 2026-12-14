# Working Memory — TennisBot Hardware Thread

- **Last Updated:** `2026-12-14 14:10 PST`
- **Active Locked Profile:** **`TennisBot V10-Low-Fixed v3.3`** (`protocol/hardware_v10_low.json`, `schema_version: 3.3`, `140/140` + `V2.3` `12/12` courts)
  - **Core Architecture:** Underslung `4 mm` matte-black Dibond/ACM deck (`22 mm` clearance, `35 mm` rear chamfers **`R_rear = 197.2 mm`** @ **`AXLE_X = -150 mm`** — fixes Ryobi `18V` `4Ah/6Ah` wheelie, `+38..+43 mm` full-load CG margin, `79–85%` rear traction!), **`+18 mm` spring-floating `REV 4" 30A` flap roller** (`6× REV-21-2704-PK4`, `1/2"` hex shaft, rest `p1_z = 72 mm`) + **`19.5°` ramp (`ramp_lip_x = 200 mm`) / `65 mm` sill** (`99.0%` dry / `99.8%` wet!) + **`JGB37-520` `370–400 RPM`** + `240 mm` rear black mesh catch hood, outboard `Ø100 mm` PU wheels (`±200 mm`) + `2× JGB37-520 135–150 RPM` w/ **built-in rear Hall encoders (`GPIO 36/39` Option A, `3.3 V` + `10 kΩ` pull-ups + `10 µs` PCNT glitch filter)** + `68×65×45 mm` wheel-arch notched `50`-ball wire basket, shrouded `Ø50 mm` PU casters in `+36 mm` top-hat pockets.
  - **Day-1 Cheapest Physical MVP:** User's existing **Ryobi `18V ONE+` heavy-duty pack** (`18V → 12V/10A` buck, `82k/10k` VBAT tapped before buck on `GPIO 34`) + `4` boards (`ESP32`, `MDD3A`, `DRV8871`, `HLK-LD2410C` net radar) + built-in motor Hall encoders (`GPIO 36/39`). Phase-2 sensors (`2× VL53L1X`, `2× KW11`, `1× IR`, `INA219`, `5015` fan) remain supported on exact pinned GPIOs.
- **Synced to Software (`origin/main`, Round 12 `v3.3`):**
  - `protocol/hardware_v10_low.json` (`v3.3`) + `tools/test_tools.py` + `memory/handoffs/2026-12-14-hardware-v10-low-r11-encoders.md`.
  - Software cleared to wire ESP32 `PCNT` (`GPIO 36/39`) + closed-loop velocity PI + `12`-byte `TELEM` + Dart/Flutter odometry fusion.
- **STLs:** Awaiting explicit `"Freeze & Build STLs"` confirmation for `V10-Low-Fixed v3.2` minimal MVP mounts.

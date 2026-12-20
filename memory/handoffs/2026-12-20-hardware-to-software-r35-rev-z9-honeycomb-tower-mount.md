# Hardware → Software Handoff (Round 35 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z9`** — honeycomb lightweight + direct tower phone mount, no separate mast bar)
**Supersedes:** R34 (`Rev Z8`).

## 1. What Changed
- Honeycomb mesh added to flat 3 mm Dibond deck (−20%), 18 mm lower cheeks (−35%), elevator tower side plates (−30%), chute back wall (−43%), and white hood front slope (−18%). Electronics box kept sealed against rain/clay dust.
- Deleted entire separate twin carbon-tube phone holder bar, 4 Al collets, clevis hinge bases, quick pins, diagonal & forward brace rods, top bridge, and old neck arm. Replaced with `v51_rev_z9_tower_phone_mount` (`18 g`) bolted straight to the top of the elevator tower hood roof with `2× M4` knurled thumbscrews (`2×` downward `M4` side bolt tabs lock hood into elevator plates).
- **20 STLs** (down from 23), all `zmin = 0.00`. Estimated dry mass `6.1 → 5.45 kg` (empty carry chassis `5.0 → 4.35 kg`, ≈ `~0.65 kg` lighter!).

## 2. Software Impact
- **ZERO firmware / Dart / Swift / Web constants changed!** Exact same camera lens pose `[179.8, +54.0, 476.4]` mm @ `27.0°` down, `track_width_m 0.320`, `mount_height_m 0.476`. `sync_spec.py --check` PASS, `test_safety` 18/18 PASS.
- Sim-only `mass_and_inertia` updated in `protocol/hardware_v10_low.json` (`dry_mass_kg 5.45`, `empty_chassis_carry_mass_kg 4.35`).

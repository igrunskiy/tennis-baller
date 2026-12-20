# Hardware → Software Handoff (Round 36 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z10`** — side power bays + `3.0"` shorter + meshed swingarms)
**Supersedes:** R35 (`Rev Z9`).

## 1. What Changed
- Moved battery (`-Y`, flush inside `|Y| ≤ 180` w/ `2 mm` outer TPU rub bumper) and sealed electronics box + centered E-stop (`+Y`) to the two side bays between rear wheel wells and front caster domes.
- Chopped **`75 mm` (`3.0"`)** off the rear deck tail (`pod_rear_x_m`: `-0.335 → -0.260 m`; open length `27.6" → 24.6"`!).
- Meshed both lower swingarms (`8.5 / 3.2 mm` hex pockets). Thin `2 mm` front white wings left smooth so balls don't catch.
- Fixed all reviewer P0/P1 collisions: battery shifted flush (`Y = -147.0`), basket side latches moved to `X = -100` (clear of rear rub strip), docked carry wings shifted `sgn * 72` (clear of both side boxes), carry strap anchored to inner solid rim beams `(-45, ±112)`, E-stop lid hole centered `[0, 0]`.

## 2. Software Impact
- **Zero firmware / Dart / Swift / Web constants changed** (`mount_height_m 0.476`, `track_width_m 0.320`, camera pose unchanged). `sync_spec.py --check` PASS, `test_safety` 18/18 PASS.
- **Sim-only JSON fields updated:** `pod_rear_x_m -0.260`, `rear_bulkhead_x_m -0.2585`, `deck_taper_pts_cad_m`, `dry_mass_kg 5.39`, `empty_chassis_carry_mass_kg 4.29`, `rear_drive_weight_fraction 0.61` (empty hard-court traction solid; wet clay empty drops to `~14.6 N`, rises to `~0.72` loaded).

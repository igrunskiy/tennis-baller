# Hardware → Software Handoff (Round 37 — `2026-12-21`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z12`** — verified fold-down tower trunk pack `24.6"×14.2"×9.1"`)
**Supersedes:** R36 (`Rev Z10`).

## 1. What Changed (Option A after Z11 stress test)
- Real integrated `M5` hinge clevis ears on both cheeks and upper elevator plates at `(90, 136)` + twin front upright `M5` lock pins at `(178, 144)`.
- Net-glide arch rear bolt moved down to fixed lower cheek `(118, 128)` — never touch arch when folding.
- Stage-2 `GT2` belt deleted; dedicated `12V` gearmotor mounted directly on `P2 (168, 152)` with `3× M3` bolt pattern + quick-unplug `XT30` (zero belt prying).
- Baffle STL split into lower fixed (`Z = 26..136`, solid hinge seam + `M4` deck tabs) and upper hinged (`Z = 136..339`) → **21 watertight STLs, all `zmin = 0.00`**.
- Dropped impossible slide-in wing rail; still-curved honeycomb wings stay clipped on (`24.6" × 14.2" × 9.1"` folded trunk pack with orange Velcro cinch & briefcase grab handle).
- Full-length wrap-around battery rub guard grounded to deck edge + electronics box wire grommet on long inboard `-Y` wall.

## 2. Software Impact
- **Zero firmware / Dart / Swift / Web constants changed!** `mount_height_m 0.476`, `track_width_m 0.320`, `pod_rear_x_m -0.260`, camera pose all unchanged. `sync_spec.py --check` PASS, `test_safety` 18/18 PASS.
- Note for wiring: upper belt motor plugs into the same `DRV8871` intake rail via a quick-unplug `XT30` (parallel with lower roller motor, or separate channel if desired later).

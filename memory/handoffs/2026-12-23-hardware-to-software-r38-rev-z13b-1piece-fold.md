# Hardware → Software Handoff (Round 38 — `2026-12-23`): `v5.1 Rev Z13b` 1-Piece Bottom-Hinge Fold

## Summary
Replaced the split mid-tower `Z = 136` fold (`Rev Z12c`) with a **1-piece bottom-hinged fold** around bolted deck clevis rails at **`(X = 90, Z = 61)`** (`Rev Z13b`).

## What Changed (Hardware / CAD / STLs)
- **Zero belts cross any hinge:** The entire front pickup + cheeks + roller + motor + **original single-motor 2-stage GT2 jackshaft belt** + orange foam pinch belt + full-height `313 mm` chute back wall + elevator tower + net-glide arch rotate `-90°` backward as **one rigid unit**. Dropped the extra `P2` gearmotor (`Rev Z12`).
- **Deck & Hinge Hardware:** Extended front Dibond deck arms to `[208, ±86]`, widened front U-cutout to `|Y| ≤ 65`, added printable `v51_deck_hinge_clevis_x2.stl` (3× M4 deck bolts per side, M5 hinge pin at `(90, 61)`, M5 upright lock pin at `(196, 61)`), reverted split baffle STLs back to a single `v51_chassis_front_baffle.stl`. All **21 STLs** exported with `zmin = 0.00`.
- **Verified Clearances (`0°..90°`):**
  - Motor shroud bottom clears `+Y` electronics box (`Z = 91`) by **`+34.2 mm`**, E-stop shifted to `X = -42` (lid hole `[0, -27]`).
  - Rear white hood clears rear rub strip by `+17 mm`; `3 mm` TPU drop lip clears ground by **`+7.0 mm`**.
  - Folded brick: **`18.8" × 14.3" × 9.3"`** (`477 × 363 × 236 mm`) with curved wings unclipped (2 pins, dropped into empty Ballport basket) and orange Velcro grab handle over CG (`X = -110`).

## Software Impact
- **None** — `track_width_m = 0.320`, `mount_height_m = 0.476`, `pod_rear_x_m = -0.260`, and camera pose `[179.8, +54.0, 476.4] @ 27.0°` are **100% unchanged**.
- `python3 tools/sync_spec.py --check` **PASS**; `firmware/test/test_safety.cpp` **20/20 PASS**.

# TennisBot V10-Low v5.0 — Print Pack & Sheet Cut Guide

All 14 binary STLs in [`cad/stl_v10_v50/`](./stl_v10_v50/) are exported directly from [`cad/v10_v50_negotiated.scad`](./v10_v50_negotiated.scad), verified **watertight (`Simple: yes`, `Volumes: 1`)**, and sized for a standard **`256 × 256 × 256 mm`** print bed (Bambu X1C / P1S / Prusa MK4).

## 1. 3D-Printed ASA Parts (~0.55 Spool Total)
- **Material:** Outdoor UV-safe **ASA** (`4` walls, `35%` gyroid infill, `0.20 mm` layer height).
- **Print in WHITE ASA:** `v50_phone_cradle_white_asa.stl` and `v50_phone_visor_white_asa.stl` (reflects summer sun!).

| File | Qty | Role |
|---|---:|---|
| `v50_cheek_x2.stl` | 2 | Hard-court chamfered chute cheeks w/ closed `+18 mm` float slot |
| `v50_intake_motor_bracket.stl` | 1 | Outboard 2-leg L-bracket (`Y = 82..86`, `3.5 mm` clear of belt cap) |
| `v50_swingarm_x2.stl` | 2 | `44 mm` pivoting swingarms (`+Y` belt guard + `-Y` guide) |
| `v50_belt_grit_cap.stl` | 1 | Snap-on `2GT` belt grit/fuzz shield cap |
| `v50_radar_tof_brow.stl` | 1 | High-clearance radar brow w/ flush front `VL53L1X` pods |
| `v50_caster_dome_x2.stl` | 2 | `r = 42 mm` bolted swivel caster top-hat domes |
| `v50_motor_encoder_shroud_x2.stl` | 2 | Full-coverage rear drive motor + Hall encoder shrouds |
| `v50_chassis_front_baffle.stl` | 1 | Stationary chassis upper front baffle (`Z = 134..216`) |
| `v50_mast_portal_hinge_base.stl` | 1 | Lower mast portal arch + `Z = 208` forward-fold clevis |
| `v50_phone_cradle_white_asa.stl` | 1 | Rear-camera-forward open-back **WHITE ASA** cased-iPhone cradle |
| `v50_phone_visor_white_asa.stl` | 1 | Flared `≤10 mm` **WHITE ASA** sun visor (`0` FOV clip) |
| `v50_cg_grab_handle_x2.stl` | 2 | Raised `Z = 92` deck CG grab handles |
| `v50_ryobi_dock_base.stl` | 1 | Rear Ryobi `18V ONE+` vertical lift-out stem dock |
| `v50_estop_electronics_box.stl` | 1 | Offset `+Y` electronics box w/ `Ø22 mm` E-stop panel bore |

## 2. Flat-Sheet Cuts (No 3D Printing Needed!)
1. **Flat Deck (`4 mm` Birch Ply or HDPE):** `493 × 356 mm` overall (`X = -285..208`, `Y = ±178` flared around casters) with:
   - Front center chute cutout: `103 × 92 mm` (`X = 105..208, Y = -46..+46`)
   - `2× Ø68 mm` caster swivel wells at `(X = 146, Y = ±132)`
2. **Intake Ramp (`1.5 mm` Aluminum / HDPE + UHMW tape):** `96 × 92 mm` bent/mounted at `33.5°` (`Z = 6.8 mm` front lip → `Z = 56 mm` crest).
3. **2× Funnel Wings + Rub-Rails (`3 mm` HDPE strip + UHMW tape):** `70 mm` tall strip bent at `41°` from `(208, ±48.5)` to `(342, ±202)` and running aft to `X = -88`, plus `28 mm` wide top stiffening flange.
4. **Lift-Out Open-Top Bin (`4 mm` Coroplast, `$4`):**
   - Outer envelope: `294 × 296 mm` (`X = -194..100, Y = ±148`), `216 mm` tall walls (`Z = 26.5..242`).
   - Fold closed `Z = 78` corner pockets (`76 × 75 mm`) over the two rear motor shrouds (`0` floor holes!).
   - Front entry cutout: `92 mm` wide starting **above** a `56 mm` lower front sill (`Z = 26.5..56`); hang `3×` 1-way wire tines from `Z = 134` on the bin's front cheeks so they swing shut on lift.
   - Attach folding wire/webbing bail handle **rear-biased at `X = -105`** so the bin naturally tilts `~10°` backward when lifted.

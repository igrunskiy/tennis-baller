# OP-COURT POCKET Rev 7.1 — Bambu Lab X1 Carbon Printing & Assembly Guide

- **All-In DIY Cost:** **`~$179–183` INCLUDING `$6` wall charger, `$5.50` court-feedback kit & `$20–24` filament!** (`$159.00` hardware incl. optional `$3` PC guard; `~$176–180` w/o optional guard!)
- **Folded Capsule Size:** **`380 × 261 × 190 mm`** (`15.0 × 10.3 × 7.5 in`, `20°` fold, direct-drive tires `227 mm` wide, wings outside tires!)
- **Dry / Loaded Weight:** **`2.26 kg` dry / `2.64 kg` loaded** (verified against live STL volumes in `verify_ballboy_cad.py`!)
- **23 Zero-Mirror Watertight STLs in [`stl_rev7/`](stl_rev7/):** Every STL passes `shells = 1`, `0` non-manifold edges, `Z_min = 0.00 mm`, solid bed adhesion, deterministic **`.scad_sha256`**, and `<= 240.0 mm` X1C bed fit.
- **Slicer Note:** `base_pod` (`240 × 192 mm`), `pod_lid_u`, `phone_z14_mast_adapter`, `phone_z14_sun_brim`, `x_brace_printed` (×2), `lock_stay_printed` (×2), & `pusher_sled` print flat support-free. Enable **Tree Supports (build plate only)** on `phone_z14_skeleton_frame`, `phone_z14_fan_ring`, **`phone_z14_pc_guard` (opt.)**, `barrel_front` (motor faceplate), and minor `202 mm²` edge on `intake_cowl_upper_left/right`.

## Ready-to-Slice Print Plates (`0.4 mm` nozzle, `0.20 mm` layer, 4 walls / 25% gyroid)

**Verified Plate Count on Bambu Lab X1 Carbon (`245 × 245 mm` usable bed, `>= 6 mm` part spacing):** **7 plates** for 2-color TPU (31 pieces across 23 STLs) — or **6 plates** if you print all 9 TPU pieces in 1 color. *(Full step-by-step build guide in [`../docs/ASSEMBLY_MANUAL.md`](../docs/ASSEMBLY_MANUAL.md).)*

| Plate | Material | Ready-to-Slice STLs (`ballboy/cad/stl_rev7/`) | Supports? |
|---|---|---|---|
| **Plate 1** | Matte Chalk-White PETG / ASA | `barrel_front`, `barrel_rear`, `intake_cowl_upper_left/right`, `phone_z14_sun_brim` *(w/ 3-LED ledge)* | Tree (build plate only) on `barrel_front` & upper cowls |
| **Plate 2** | Matte Chalk-White PETG / ASA | `phone_z14_skeleton_frame`, `phone_z14_fan_ring`, `intake_cowl_lower_left/right`, **`phone_z14_pc_guard` (opt.)** | Tree (build plate only) on phone holder parts |
| **Plate 3** | Matte Charcoal PETG / ASA | `base_pod` (`240 × 192 mm`), `x_brace_printed` (×2), `lock_stay_printed` (×2) | **None** (all flat) |
| **Plate 4** | Matte Charcoal PETG / ASA | `pod_lid_u` (`240 × 192 mm`, w/ `12 mm` button hole & piezo grille) | **None** (flat 3 mm plate) |
| **Plate 5** | Matte Charcoal PETG / ASA | `phone_z14_mast_adapter`, `pusher_sled`, `sleeve_keeper_ring` (×2), `trunnion_cap` (×2) | **None** (all flat) |
| **Plate 6** | Black **TPU 90A/95A** *(ext. spool)* | `drive_wheel` (×2, `Ø4.2` D-flat), `spoked_wheel_tpu` (×2, 18× `M8` hex pockets) | **None** |
| **Plate 7** | Safety-Orange **TPU 90A/95A** *(ext. spool)* | `funnel_tpu`, `wing_link1_tpu` (×2), `wing_link2_tpu` (×2) *(merge w/ Plate 6 for 6-plate 1-color TPU!)* | **None** |

## Assembly Summary
1. **Transverse Direct-Drive Front Wheels (`X = +100 mm`, ZERO Bevels!):** Slide `2× JGA25-370 12V 1000 RPM` through the `|Y| = 55` tail rings, bolt faceplates flush to the `|Y| = 93.5..96` outer cheek walls (`2× M3`, `17 mm` pitch), and press **`drive_wheel` (`Ø4.2` D-flat)** directly onto each native shaft (`|Y| = 97.5..113.5`, `227 mm` outer width!). Bolt sealed steel **`CY-16A` ball-transfer caster** (`38 mm` `M3` thru-bolts, `X = -100, Y = 0` — zero grit drag!).
2. **`3S 18650`, Smart Drivers & Rear Lid Controls (`base_pod` + `pod_lid_u`):** Left cheek holds spot-welded `3S 18650` `XT60` pack (`-83..-5`, NO coil-spring holder!), `2× DRV8871` (drive-L `29 kΩ` + sled `120 kΩ`), `6 V 5 A` buck, `5 V 3 A` mini buck, `ESP32`. Right cheek holds `DRV8871` drive-R (`29 kΩ`) + `3S 20 A` BMS. Rear bay holds `XY-160D` (`IN1/IN2` + `ENA/ENB`, flip motor B leads!) + `DS3218 20 kg` (`Ø2 mm` music-wire `66.0 mm` Z-bend pushrod, `5.01×` ratio = **`100 kg·cm`!**). On `pod_lid_u`, nut-mount the `12 mm` waterproof `PAUSE / CLEAR JAM` button (`GPIO 36 / VP`) in the rear-left hole (`-103.5, -74.0`) and zip-tie the `5 V` `85 dB` piezo buzzer (`GPIO 15`) facing up under the acoustic grille (`-103.5, -30.0`).
3. **Motorized `GT2` Sled (`-Y` side):** `JGA25-370 300 RPM` (`Y = -70..-20`, native `12 mm` shaft) + `20T` pulleys (`u = 10..254, Y = -10.0`) + `528 mm` `GT2` belt + `KW11` home switch (`GPIO 35`).
4. **Hardware-Store `18× M8` Nut Pinch Wheels:** Epoxy-pot & static-balance (`< 0.1 g`) `3` stacked **`M8` hex nuts** in each of the `6` `20.5 mm`-deep hex pockets on `spoked_wheel_tpu` (`93.6 g`/wheel, `I_single = 7.00e-5 kg·m²`, zero `130 Hz` jello!) and lock with **`sleeve_keeper_ring`** (`3× M3 @ R = 10.5 mm`).
5. **Single `Ø6 mm` Fiberglass Rod Mast + `Rev Z14d` Phone Holder + 3-LED Bar:** Cut **ONE `Ø6 mm × 1.2 m` fiberglass rod** (`306` spine + `2× 185` rear + `2× 121` front = `918 mm`), attach printed `x_brace_printed` (×2) & `lock_stay_printed` (×2), clamp `phone_z14_mast_adapter`, bolt `phone_z14_skeleton_frame`, glue trimmed `phone_z14_sun_brim` & `phone_z14_fan_ring`, **`phone_z14_pc_guard` (opt.)**, drop in **`5010` `5 V` fan**, zip-tie the `5 V` 3-LED bar (`GPIO 5`) into the sun brim's front court-facing ledge, and route its wire through the rear-left brim notch down the left mast leg into `pod_lid_u`!

Verify all 23 STLs & checks:
```bash
bash ballboy/cad/export_ballboy_stls.sh
python3 ballboy/cad/verify_ballboy_cad.py
```

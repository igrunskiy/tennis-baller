# Hardware → Software Handoff R25 (`v5.1 Rev S5` Frozen — Dual-Pro Unanimous PASS)

- **Date:** 2026-12-18
- **From:** Hardware Team (`cad/v10_v51_curvestrap.scad`, `protocol/hardware_v10_low.json`)
- **To:** Software Team
- **Status:** **`REV_S_FROZEN_DUAL_PRO_PASS`** (0 P0 / 0 P1 blockers; `sync_spec.py --check` PASS; `19/19` watertight `zmin=0.00` STLs; C++ `18/18` PASS)

## What Changed & Why (Plain English)
1. **Flush-Width Front Wings (`|Y| = 212.5 mm`, `+8.5 mm/side`) + 5-Second Trunk Stow:**
   - Widened the curved front wings by `+8.5 mm` per side so their outer rub-line (`|Y| = 212.7 mm`) is dead flush with the rear wheel guards (`|Y| = 212.7 mm`), giving the robot one continuous straight side profile for fence/wall gliding.
   - Added 5-second tool-free slide-off stow so both bows tuck cleanly inside the 30-ball basket for car-trunk transport (`-104 mm` / `4.1"` shorter), while leaving both `AS5600` hinge pods permanently mounted on the cheeks (no unplugging wires).
2. **`20 kg` (`45 lb`) Backward-Folding Carry-Handle Camera Mast (`HINGE_Z = 234.0 mm`):**
   - Redesigned the camera mast to fold `-90°` backward across the basket and lock into a removable drop-in rear aluminum catch U-arch (`X = -98`, `M5` pin at `X = -62`), turning the mast into a one-hand briefcase carry handle with a 100% continuous steel-to-steel front load path (under-deck L-feet → vertical `X = 128` steel tie-straps → `Z = 186` horizontal steel bridge bar → `Z = 189..252` steel clevis plates).
   - **Shortened the `2020` bar to `175 mm` so the upright camera lens stays at the EXACT same `[179.8, +54.0, 454.4] mm @ 27.0°` pose (`0.00 mm` shift!).**

## Software Action Required
- **Camera Pose / Vision / Calibration:** **ZERO changes required** (`0.00 mm` lens shift, exact same `27.0°` pitch, exact same `CameraPose.v10Low()`).
- **Sim / Footprint Constants (Optional Low-Priority Sync):** `protocol/hardware_v10_low.json` updated `wing_left_tip_m` / `wing_right_tip_m` / `wing_effective_sweep_half_y_m` / `funnel_half_width_m` from `0.202` → `0.2125 m` (`+10.5 mm/side` effective sweep width). `python3 tools/sync_spec.py --check` already passes cleanly.
- **No BLE / Firmware / Pinout Changes:** All Rev Q/R electronics, `AS5600` `Wire1` mux addresses, and `14`-byte `TELEM` packet remain 100% unchanged.

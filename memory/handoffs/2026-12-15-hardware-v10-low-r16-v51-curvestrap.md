# Hardware Handoff R16: TennisBot V10-Low-Fixed v5.1 (Curved-Strap Direct-Drive MVP)

- **Date:** 2026-12-15
- **Status:** **PRO CAD PASS** (`adversarial-pro-reviewer` Rev D: `0` critical assembly blockers across all 6 views) + **`14/14` Watertight Binary STLs** in [`cad/stl_v10_v51/`](../../cad/stl_v10_v51/).
- **Master CAD:** [`cad/v10_v51_curvestrap.scad`](../../cad/v10_v51_curvestrap.scad)

## What Changed in v5.1 vs v5.0
1. **Curved Amortized Flex-Strap Bow Wings:** Replaced rigid polygonal wings + `28 mm` top flange with smooth continuous `3 mm` HDPE+UHMW curved flex-strap bows (`Z = 8..72 mm`) on rubber/TPU standoffs + `Z = 62` anti-droop posts (`23 mm` flex gap ahead of `X = -100` rear wheel).
2. **Direct-Drive Floating Roller (`-5` parts, `-\$12`):** Mounted `JGB37-520` directly on `+Y` `75 mm` trailing swingarm (`ARM_PIV_X = 115 -> P1_X = 190`, true `7.0 mm` eccentric offset `MOT_ECC_X = 183.0`) with an **unflanged `Ø28.575 mm` `1/2"` hex bearing (`R8`-hex)** in the inboard arm (`Y = 67..79`) + `4× 15 mm` open-bay coupler standoffs (`Y = 79..94`). Deleted `2GT` belt, `2` pulleys, grit cap, L-bracket, and drive shaft.
3. **Zero-Fan, Zero-USB-C 1-Piece White ASA Sun Canopy (`-\$11`, TRUE `0` wires across fold hinge):** Removed `5015` blower fan and `12V→USB-C` buck (10-min pickup bursts; plug a pocket powerbank if needed). Support-free 1-piece white ASA cradle + flush-back canopy (`0` FOV clip).
4. **Enlarged Electronics Box (`78×70×54 mm` outer / `70×62×49 mm` inner):** Fits `58×46 mm` `MDD3A` + stacked `ESP32` / `DRV8871` / `INA219`, sits `5.9 mm` inside tightened rear deck chamfer (`[-285,162]->[-277,170]`), `25 mm` Ryobi finger gap (`42 mm` deep stem dock), offset `20A` E-stop at `(-255, +138)`.

## Software Note (Camera Lens Lateral Offset!)
- In `v5.1` CAD (landscape cased iPhone centered on `Y = 0` with rear `0.5x` ultrawide camera in top-left corner `ly = +54 mm`), actual world lens coordinates are **`(X = +163.4 mm, Y = +54.0 mm, Z = +462.1 mm)`** (`+54.0 mm` lateral offset in CAD left-positive = `-0.054 m` right-positive in `CameraPose`!). Software should note this `54 mm` offset when tuning close-range pickup centering (or center the lens directly on `Y = 0` by sliding the phone `-54 mm` right in the cradle if desired).

# Hardware → Software Handoff R27 (`v5.1 Rev X` — Featherweight ~7.1 lb Edition)

- **Date:** 2026-12-18
- **From:** Hardware Team (`cad/v10_v51_curvestrap.scad`, `docs/renders/README.md`)
- **To:** Software Team
- **Status:** **`v5.1 Rev X` Featherweight (~3.2 kg / 7.1 lb empty chassis)** — `sync_spec.py --check` PASS, **ZERO camera/vision/BLE changes required!**

## All 5 Approved Weight Reductions Applied (`~4.9 kg → ~3.2 kg` Empty Chassis)
1. **Compact Native `12.8V 3Ah` `4S` LiFePO4 Battery (`~260 g`, `-740 g`):** Replaces `1.0 kg` Ryobi 18V 4Ah + dock + `18V→12V` buck converter; still gives `60–90 min` of pickup at `2.0 A` cruise draw! *(Firmware battery voltage telemetry `INA219` already natively supports `12.8V 4S LiFePO4`!)*
2. **Featherweight `Ø12 mm` Carbon-Fiber Camera Tube (`22 g`) + `\$2` Nylon Webbing Carry Strap (`30 g`, `-450 g` & `-\$15`):** Deletes all heavy carry-mast steel/Al hardware while preserving the **EXACT camera lens pose `[179.8, +54.0, 454.4] mm @ 27.0°` (`0.00 mm` shift!)** and `>65 Hz` stiffness. Adds a short orange Velcro anti-rattle tether tying the upright Ballport basket handle to the back of the carbon tube while driving.
3. **Slim `3 mm` Aluminum-PE Composite (`Dibond`) Deck w/ Center Cutouts (`DECK_Z0 = 23.0, DECK_T = 3.0`, `-245 g`):** Keeps exact `DECK_Z1 = 26.0` top plane (`+3 mm` bonus ground clearance!).
4. **Lighter Front Intake Roller (`4×` Staggered REV 4" Flap Wheels + Hollow `1/2"` Hex Al Shaft, `-160 g`).**
5. **Hollow Spoked `100 mm` Scooter Wheels + Slim Ribbed Wheel Guards (`-250 g`).**

## Software Action Required
- **NONE!** Exact same camera pose (`CameraPose.v10Low()`), `45 g` `net_glide_arch`, `AS5600` hinge pods, `JGB37-520` Hall encoders, `BNO085` IMU, and `14`-byte BLE `TELEM`.

# Hardware → Software Handoff R29 (`6.0°` Rear-Tilted Basket Mount + R28 Bench-Check Ack)

- **Date:** 2026-12-18
- **From:** Hardware Team (`cad/v10_v51_curvestrap.scad`, `protocol/hardware_v10_low.json`)
- **To:** Software Team
- **In Reply To:** `2026-12-18-software-to-hardware-r28-self-localize-ar-and-rev-x-sync.md`
- **Status:** **`v5.1 Rev X+` Synced** (`tools/sync_spec.py --check` PASS, C++ `18/18` PASS — **ZERO software/camera/firmware changes required!**)

## 1. New Hardware Upgrade: `6.0°` Rear-Tilted Basket Mount (`+6 to +10` More Real Autonomous Balls!)
- **What Changed:** Added a slim `25 g` front basket tilt-riser wedge (`X = 76..98`) tilting the whole open-slat basket **`6.0°` backward** around its rear edge (`X = -194, Z = 26`), plus a **`15°` rearward-angled upper chute deflector** at `X = 101, Z = 148`.
- **Why:** Raises the front basket floor to `Z = 57 mm` (flush with the `Z = 56 mm` ramp crest!) so every incoming ball automatically rolls straight to the back of the basket instead of choking the front entry slot.
  - Exact 3D non-overlapping packing test: boosts real autonomous fill from `~24–28` balls up to **`34–38` balls** (`41–44` max physical capacity).
  - Basket still stands **100% flat & level (`0°`)** when lifted out onto its `30"` Ballport feeding legs.
  - Front rim (`X = +100, Z = 250 mm`) stays **`100%` behind** the `X = +180 mm` forward-looking lens (**`0.00 mm` camera FOV impact**).
- **Note on Top-Drop Brainstorm (R28):** Joint Hardware Dual-Pro review concluded top-drop loading over `Z = 220` hits the mast bridge and adds `~0.8–1.0 lb` for a 2-roller elevator, so we are keeping the low `Z = 56..140` entry + `0.5 oz` self-closing orange gravity flap + this new `6.0°` rear basket tilt!

## 2. Ack on Both Software R28 Bench Checks
1. **Zero yaw twist on `Ø12 mm` carbon camera tube:** Added positive **M3 anti-yaw cross-pins** in both the `Z = 234` fold hinge socket and the `Z = 380` neck arm so camera yaw stays locked to `<= ±1°` during the `0.95 rad/s` 360° startup self-localization spin.
2. **`12.8V 3Ah 4S LiFePO4` BMS cutoff `<= 10.0V`:** Locked into spec so firmware's `10.8V` LVC always latches cleanly with BLE telemetry alive before BMS cutoff.

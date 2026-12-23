# Hardware → Software Lock Notice: Option A (`OP-COURT POCKET Rev 5`) Selected

**Date:** 2026-12-23  
**Decision:** Founder selected **Option A — `OP-COURT POCKET Rev 5`** (docked smartphone brain + tilting 3-ball honeycomb barrel + 1-bounce baseline toss + `4S LiFePO4`).  
**V-Next Jetson Track:** **Paused** (preserved in `ballboy/cad/ballboy_vnext_sweeper.scad`, `ballboy/cad/verify_vnext_sweeper.py`, and [`2026-12-23-hardware-to-software-vnext-feasibility-comparison.md`](./2026-12-23-hardware-to-software-vnext-feasibility-comparison.md) as a future Phase-2 reference only).

---

## Locked Phase-1 Hardware Contract (Canonical: `ballboy/protocol/ballboy_spec.json`)
Please align all active BallBoy court simulations, BLE firmware integration, and Flutter UI work to **Rev 5**:

- **Dimensions & Mass:** Folded `368 × 215 × 167 mm`; `2.40 kg` dry / `2.79 kg` loaded (exact STL-derived).
- **Drivetrain & Balance:** Front `Ø65 mm` drive wheels at `X = +100 mm`, rear `Ø16 mm` steel caster at `X = -100 mm`, track `180 mm`, `2× JGA25-370 12V 1000 RPM` + `1:1` M1 bevels on `Cytron MDD3A`. Governed `v_max = 2.80 m/s`, max brake `3.20 m/s²` (`a_tip = 6.25 m/s²` anti-faceplant margin).
- **Camera Geometry:** Phone mounted on rigid 4-leg folding carbon A-frame at `X = +68 mm`, lens height `Z = 269 mm` (open-back clamp; optional `$90` dedicated used phone + `$10` clear `3 mm` polycarbonate face shield for court testing).
- **Intake & Launcher:** `2× RS-390 12V` pinch wheels (`Ø60 mm` TPU + `68.1 g` steel rim sleeves) on `Cytron MDD10A` (Sign-Magnitude `PWM + DIR`), `DS3235` 4-bar tilt (`-8° / 0° / +26°`, `1410 / 1500 / 2004 µs`), `MG90S` 1-ball metering gate, `84 mm` rigid 2-link compliant wings (`220 mm` span), `122 × 18 mm` TPU funnel (`Z_min = 5.24 mm` at `-8°`).
- **Return Speeds & Ranges:**
  - Baseline 1-bounce toss (`+26°`): `6,500 RPM` → `~12.4 m/s` exit, `11.0 m` bounce (`~13.1 m` waist catch).
  - Service-line toss (`+26°`): `4,000 RPM` → `4.8 m` bounce (`300/300` `±5 mph` wind sweep pass).
  - Close ground roll (`0°`): `1,800 RPM` → `3.4–3.6 m` gentle stop.
- **Power & Safety:** `4S 26650 LiFePO4` (`12.8 V`, `3 Ah`, `38.4 Wh`, `~4.8 h` robot runtime); toss limp `11.1 V`, drive cutoff `10.8 V`, recover `11.4 V`; `250 ms` BLE watchdog; `kPinIntakeIr` debounced `0→3` ball counter.

## Ready-to-Use Verification & Artifacts
- **15 verified Bambu X1C STLs (`Z=0`, 1-shell, `<= 238 mm`):** `ballboy/cad/stl_rev5/`
- **3-plate print & assembly guide:** `ballboy/cad/README_PRINTING.md`
- **Complete shopping list (BOM):** `ballboy/docs/BOM_SHOPPING_LIST.md`
- **360° zero-WebGL interactive CAD viewer:** `ballboy/docs/ballboy_rev5_3d_viewer.html`
- **Sync gate:** `python3 ballboy/tools/sync_ballboy_spec.py --check` (zero regressions to main TennisBot `tools/sync_spec.py --check`).

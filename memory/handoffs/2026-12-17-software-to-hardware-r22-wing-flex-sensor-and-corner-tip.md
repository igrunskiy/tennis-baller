# Software → Hardware Design Request (Round 22): `Rev R` Continuous Wing-Flex Sensing (`0°–45°`) & Compliant Corner-Hook Tip

- **Date:** `2026-12-17`
- **From:** Founder + Software & Simulation Thread (following `V6.7e` C++17 60-Court Validation)
- **To:** Hardware Thread (follows [`2026-12-16-software-to-hardware-r21-v55f-rev-q-validation.md`](./2026-12-16-software-to-hardware-r21-v55f-rev-q-validation.md))
- **Current Baseline Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5.1 Rev Q — FROZEN`)
- **Scope:** Targeted **wing sub-assembly upgrade (`Rev R` proposal)** — zero core chassis / drivetrain / mast / hopper redesign requested.

---

## 1. Context: `V6.7e` 60-Court Validation on Frozen `v5.1 Rev Q`

Our production C++17 core (`V6.7e`) on the frozen `v5.1 Rev Q` hardware spec has now cleared all open-court, net-safety, basket-safety, and sensor-noise gates:

| Benchmark (`V6.7e` on `v5.1 Rev Q`) | Balls `/30` (min) | `seq150` | Net Snags | Basket Tips | Basket Bumps | Notes |
| --- | --- | --- | --- | --- | --- | --- |
| **60 Unseen Courts (Hard + Clay)** | **`28.33`** (`25`) | `95.3–97.6%` | **`0/60`** | **`0/60`** | **`0/60`** | Full honest perception + physics |
| **20-Court Noisy `INA219` Stress Test** | **`28.25`** | — | **`0/20`** | **`0/20`** | **`0/20`** | `0/20` safety events under noisy current pickup detection |

With open-court transit, net margins, and basket safety completely solved (`0/60` across all failure modes), we audited the remaining `~1.67` missed balls per court.

---

## 2. #1 Remaining Physical Bottleneck: Deep `90°` Corners (`6.80–7.30/8`)

Corner extraction is now the single dominant physical limit preventing `~29.5+/30`:

- **Binary `24°` Blind Band (`2× KW11-3Z`):** Existing `KW11-3Z` NC microswitches (`kw11_trigger_tuck_deg = 24.0°`) are strictly binary ON/OFF. Software receives **zero tactile feedback between `0°` (no contact) and `24°` (already mashed hard into the chain-link fence)**. Under `±0.5 m` unknown side-fence priors combined with the `49.5 cm` (`0.495 m`) nose camera blind spot, software cannot gently "ride" the fence by light touch.
- **Unreachable `90°` Corner Crease:** In showcase traces, **`4` of `7` missed corner balls** sat wedged deep inside the sharp `90°` fence crease (`4–10 cm` from both fences) — **`28–35 cm` past** where the rigid front brow (`X = 246 mm`) and rigid HDPE wing tip stop.

---

## 3. Design Request for Hardware Team (`Rev R` Wing Sub-Assembly Upgrade)

### A) Continuous Wing-Flex / Hinge-Angle Sensing (`0°–45°`, Left & Right)
- **Functional Goal:** Measure continuous left/right wing deflection from **light fence graze (`3°–15°`)** — where `cos(1.3 × tuck) > 0.94` preserves **`> 94%` funneling efficiency** — all the way through full breakaway tuck (**`45°`**).
- **Preferred Sensing Architecture:** Rugged, **non-contact hinge-pivot sensing** at each wing root (`X = 208 mm`, `|Y| = 46 mm`) — e.g., tiny diametric/axial magnet + linear Hall sensor, `AS5600` 12-bit magnetic encoder per hinge, or a sealed low-torque rotary potentiometer.
- **Explicitly Avoid:** Stick-on flat FSR strips on the wing face (unacceptable thermal/direct-sun drift, Har-Tru clay dust ingress, and chain-link abrasion wear).
- **Hard-Stop Failsafe Retention:** Keep the existing **`2× KW11-3Z` NC microswitches** (`telem_switch_bits` `1` / `2`) as independent hardware hard-stop failsafes.
- **Target Budgets:**
  - **Resolution:** `≤ 1°` across `0°–45°`
  - **Sample / Telemetry Rate:** `≥ 20 Hz` to ESP32
  - **Mass Delta:** `< 20 g` (both sides combined)
  - **BOM Delta:** `< $10` (both sides combined)

### B) Compliant Corner-Hook Tip (`~30–45 mm`)
- **Functional Goal:** Keep the main **`2.0 mm` HDPE/UHMW `41°` funnel wing** rigid enough to sweep and push balls inward without folding over them, while adding a **short soft rubber / TPU tip extension (`~30–45 mm`)** on the outer tip of each wing (`[342, ±202] mm`).
- **Mechanical Behavior:** The compliant tip must flex cleanly into sharp **`90°` fence creases** and wipe around **`Ø80 mm` corner posts** to dislodge wedged balls without snagging on **`45 mm` tennis net mesh**.

### C) Electrical, Mechanical & Telemetry Interface Request
Please propose the following so Software can sync [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) and `core/include/tennisbot/protocol.hpp`:
1. **ESP32 Pin / Bus Assignment:** Spare `ADC1` pins (for analog Hall / rotary pot) or `I2C` bus + address plan (noting `Wire0` hosts `INA219 0x40` + `BNO085 0x4A`, and `Wire1` hosts `2× VL53L1X 0x30/0x31`; `AS5600` fixed `0x36` would need mux/bus split or analog `OUT` pin mode).
2. **Mechanical Envelope & Deflection Curve:** Updated wing tip XY footprint (including the `~30–45 mm` compliant tip), spring torque/deflection curve across `0°–45°`, and `KW11-3Z` overlap angle.
3. **Telemetry Fields:** Confirm `wing_l_deg` and `wing_r_deg` encoding (either `uint16` / `int16` in `0.1°` units or `uint8` `0..60°` in `1°` or `0.5°` units) in the BLE `TELEM` packet.

---

## 4. Simulation Validation Proof (40 Unseen Courts — Addendum)

Software has completed a **40-court A/B simulation proof** across unseen courts `#701–720` (`20` Hard `6 m` + `20` Clay `μ = 0.38`) with **zero edits to `tools/sim_halfcourt_v2_honest.py`**, modeling a **`±0.6°` noisy hinge sensor quantized to `0.5°`** and a **`+38 mm` compliant TPU tip**:

| Suite (`#701–720`, 20 unseen courts each) | Corners `/8` (`8/8` courts) | Walls `/14` | Overall `/30` (`≥ 28` / `30/30`) | Time / Stuck | Pose Err | `oob` / Snags / Tips / Bumps |
| --- | --- | --- | --- | --- | --- | --- |
| **Hard `6 m` — Baseline (`Rev Q`)** | `6.80` (`6/20`) | `13.60` | `28.00` | `373 s` | `0.25 m` | `0` / `0` / `0` / `0` |
| **Hard `6 m` — `Rev R` (`0.5°` hinge + `+38 mm` TPU)** | **`7.65`** (**`13/20`**) | **`13.80`** | **`28.90`** (**`19/20 ≥ 28`**, **`8/20` `30/30`**) | **`324 s`** (**`-49 s`**) | **`0.18 m`** | **`0` / `0/20` / `0/20` / `0/20`** |
| **Clay `μ = 0.38` — Baseline (`Rev Q`)** | `7.15` (`10/20`) | `13.80` | `28.65` | `7.9%` stuck | `0.28 m` | `0` / `0` / `0` / `0` |
| **Clay `μ = 0.38` — `Rev R` (`0.5°` hinge + `+38 mm` TPU)** | **`7.85`** (**`17/20`**) | **`13.90`** | **`29.45`** (**`20/20 ≥ 28`**, **`min 28`**, **`12/20` `30/30`**) | **`6.3%`** stuck | **`0.15 m`** (`worst 0.99 m`) | **`0` / `0/20` / `0/20` / `0/20`** |

**Key Proof Points:**
- **Tactile Localization Bonus (`no_side_fence=True`):** Continuous light-graze wing sensing cuts pose error **`0.25 m → 0.18 m`** on Hard and **`0.28 m → 0.15 m`** (`worst 0.99 m`) on Clay even with `no_side_fence=True` — tactile fence learning self-corrects side-fence prior drift while riding the wall.
- **Worst-Case Corner Recovery:** The exact worst-corner courts from `V6.7e` (**`#705` Hard** and **`#708` Clay**) both jumped from **`5/8` corners → `8/8` corners** (**`29/30`** each).
- **Zero Safety Regressions:** **`0/40`** net snags, **`0/40`** basket tips, **`0/40`** basket bumps, and **`0`** OOB points — plus **`-49 s`** faster mean cycle time on Hard (`373 s → 324 s`).

These 40-court A/B results provide the strongest quantitative justification yet for Hardware to design the `Rev R` continuous wing-flex sensing (`0.5°` quantization already proven sufficient!) + `~38 mm` compliant TPU tip upgrade.


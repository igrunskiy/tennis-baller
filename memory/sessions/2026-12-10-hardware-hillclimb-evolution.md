# Hardware Design Hill-Climbing Evolution Log (2026-12-10)

- **Conversation:** `16aecaf4-76d1-4b79-b376-2900d7b4fac1` (Autonomous Hardware Design Team — 4 Specialists)
- **Objective Weights (100 pts):** Efficiency Under 8 Court Conditions (`30`), Fault Tolerance & Graceful Degradation (`25`), Reliability & Mechanical Margin (`18`), Speed of Build (`15`), Total Cost (`12`, `< $200` DIY target).
- **Evaluator Harness:** `scratch/hw_hillclimb_eval.py` (deterministic physics + FMEA + X1C DFM model).

---

## Generation 0 — Baseline (`TennisBot V8.8 Zero-Blindspot MVP`, commit `f0c7da1`)
- **Total Score:** **`41.09 / 100`** (`Eff 17.05/30`, `Flt 8.11/25`, `Rel 8.18/18`, `Bld 2.49/15`, `Cst 5.26/12`)
- **Specs:** 100% 3D-printed closed-box chassis (`8` X1C plates, `1,277 g` ASA/PETG/TPU, `27.9 h` @ `0.6+HF`, `24` M3 brass inserts, `~240` fastener pcs, `~4.5 h` assembly), single-lane `86 mm` `500-2GT` `42°` elevator (`JGA25-370` 150 RPM), `412 mm` uniform-52 mm cantilevered TPU skis, `2× 1"` open-raceway PU swivel casters, `3S LiPo` in 4-bolt pod, `18–21` ball shin-height tub, `$142` Hybrid / `$190` US Amazon core HW (`+$38` filament).
- **Top Bottlenecks Found:** `50°C` sun phone throttle & PETG creep (`RPN 448`), `100 mph` rigid mast fracture (`RPN 450`), `tennisbot_safety.h` leaf-on-IR permanent drive brick + net-reel reverse bug (`RPN 504`), cold/wet TPU ski tuck resistance (`68.2%` wet score), `1"` unsealed caster grit fouling (`12 h` MTBF), `27.9 h` print & `15` shin-height squats per 300-ball session.

---

## Generation 1 — Composite Candidate Exploration (Round 1)
All 4 specialists independently tested 4 composite architectures (`G1-A` through `G1-D`):

| Candidate | Architecture Summary | Score (`/100`) | Eff/30 | Flt/25 | Rel/18 | Bld/15 | Cst/12 | Verdict |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| **G1-D (`Exo-Hawk-Arrow`)** | Al exoskeleton + hinged arrow skis + `24 GHz` radar + `18V` reg `12V` + breakaway mast + `INA219` + 32-ball bin | **`78.68`** *(Model #1)* | 25.46 | 21.35 | 15.92 | 11.31 | 4.64 | **Keep sensing/power/breakaway/skis; cut Pi 5 crown & 3-belt cost** |
| **G1-A (`Exo-Arrow-Hopper`)** | Al exoskeleton + `204 mm` 3-lane chevron + 50-ball SkyHopper + 18V reg `12V` | `71.09` | 24.42 | 19.82 | 14.70 | 10.01 | 2.14 | **Veto 3-lane single shaft** (`-29.6 mm` 90° corner clash unless 3 shafts `+$28`) |
| **G1-B (`Exo-Sky-V8`)** | `ExoRail-19` Al ladder + single-lane `600-2GT` `50°` + hinged HDPE blades + 50-ball SkyHopper trolley + `$6` IP65 + `$5` radar | `67.58` *(Arch #1 — 0 clashes)* | 19.16 | 19.95 | 14.77 | 8.80 | 4.91 | **Cleanest mechanical base (`+29.4 mm` 90° corner, `~9.5 h` print, `0` inserts, `<$160`) — upgrade speed/fault shield in Gen 2!** |
| **G1-C (`Omni-Exo-Hopper`)** | Diagonal swerve EV skateboard + 60-ball hopper | `63.43` | 25.24 | 14.49 | 14.79 | 8.92 | 0.00 | **HARD VETO** (`RPN 576` servo strip/wire fatigue, `9 h` grit MTBF, `>$220` cost, deck/hopper clash) |

### Round 1 -> Round 2 Hill-Climb Gradient (Injected into Gen 2)
1. **Merge G1-B's zero-clash `ExoRail-19` + `SkyHopper` mechanics with G1-D's `21.35`-pt fault shield & harsh-condition dominance** (`+$14.50` gross / `+$2.50–6.50` net when `$4.50` 24 GHz radar replaces `$10` `VL53L1X`).
2. **Drive Speed Boost (`$0` delta):** Upgrade `125 RPM` → **`170–180 RPM` `JGB37-520`** (`0.65 m/s` cruise, `>3.5×` slope torque margin) + fast **`200–220 RPM` `JGA25-370`** single-lane `600-2GT` (`1.8–2.1 balls/s`) + asymmetric self-queueing spring-hinged HDPE blades + flip-up spreader.
3. **Zero-Insert / 2-Screw / Zero-TPU Build Speed:** Collapse `24` inserts / `21` fastener SKUs → **`0` brass inserts**, **`2` screw lengths (`M4×25`, `M3×10`)**, positive `Ø3 mm` CinchLock anti-creep stop-pins, `$6` IP65 ABS box, shears-cut HDPE blades + strip-cut `1.5 mm` silicone belt flaps (`3` X1C plates, **`~8–9.5 h`** print, **`~1.5 h`** assembly, **`$125–$165`** core HW!).
4. **Full 12-Mode Fault Shield:** Breakaway shear-pin arms + zip-tie slot, flip-flat mast cam-clutch + double-walled parasol + `5015` blower (`-3°C` phone temp), `24 GHz` radar HW interlock (`GPIO 16/17`), `INA219` current sense (`GPIO 23/4`), armored `12V/15A` + `15.5V` HW LVC + `Mini560`/`SMBJ5.0A` TVS + `2200µF` brownout buffer, auto-deploy rear kickstand (`Tip_rear = 26.7°`) + `basket_seated` NC lockout (`GPIO 35`), and software-team firmware fixes (`IR_FOULED_BY_LEAF` + no belt-reverse on net!).

---

## Generation 2 — `TennisBot V9-G2 "Apex-Exo"` (Round 2: **`87.02 / 100`**, `+45.69` vs V8.8!)
Merged `G1-B`'s zero-clash `ExoRail-19` + `600-2GT` `52°` + `SkyHopper` mechanics with `G1-D`'s fault shield, fast drive/belt, and single-spool DFM:

| Variant | Key Diff | **TOTAL** | Eff/30 | Flt/25 | Rel/18 | Bld/15 | Cst/12 | Hyb\$ | US\$ | Print / Pl |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **`G2-B` (Leader)** | **Sealed `Ø45 mm` labyrinth PU casters** + radar + strip flaps | **`87.02`** | 27.27 | 22.87 | 14.57 | 13.93 | 8.37 | `$132` | `$174` | `9.6 h` / `3` |
| `G2-A` | Domed `Ø40 mm` UHMW front skids | `86.60` | 26.51 | 23.05 | 14.15 | 13.98 | 8.91 | `$126` | `$168` | `9.3 h` / `3` |
| `G2-C` | `+2× VL53L1X` + printed TPU-HF flaps | `85.70` | 27.46 | 23.29 | 14.57 | 12.95 | 7.43 | `$140` | `$184` | `11.0 h` / `4` |

### Key Round 2 Proofs & Bugs Caught (Feeding Round 3 Convergence)
1. **Casters vs Skids Proven (`G2-B` wins):** On silica-sand acrylic courts, domed UHMW skids drag `μ ≈ 0.24–0.40` (`13×` worse drag, burns `33%` drive pivot torque, wears through `3 mm` in `~17–28 h`, scuffs painted lines). Sealed `608-2RS` PU swivel casters inside printed ASA labyrinth mud-shields win cleanly (`~600 h` life) while sharing the exact `2× M4×25` bolt pad for optional `$2` clay skids.
2. **2 Instant ESP32 Hardware Bugs Caught by Agent C:**
   - `GPIO 35` is input-only (NO internal pull-up!) → must wire external **`10 kΩ` pull-up + `100 nF` cap** for series `basket_seated + kickstand_stowed` NC interlock.
   - `47k/10k` VBAT divider feeds `3.65 V > 3.3 V` into `GPIO 34` on a `20.8 V` 18V tool pack → must swap to **`82 kΩ / 10 kΩ`** (`21.0 V → 2.28 V`).
3. **Unreinforced `1.5 mm` Silicone Flaps Showstopper (`RPN 336`):** `55×` too floppy (`E=3 MPa`) and unzips at M3 bolts → replace with **`$3` `2.0–2.4 mm` nylon-fabric-reinforced neoprene/EPDM strip** (`65A`, `>80 kN/m` tear, STILL `0` TPU spool & `3` plates!).
4. **Torque Margin + Speed Gradient:** Drop intake `210 → 155–160 RPM` (`4.67×` wet torque, zero ball slap-out) + upgrade drive to **`JGB37-550 150 RPM`** (`1.60 N·m`, `4.3×` slope margin @ 7.1 kg) + bump front casters to **`Ø55–60 mm` sealed labyrinth PU** (`3.7 mm` crack climb) + **`304 SS` torsion springs (`$1`)** on breakaway HDPE blades + **1 single Dark ASA spool (`540 g`) + `$1` HVAC foil roof (`95%` IR reflectance)**.


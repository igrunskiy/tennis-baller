# Hardware → Software & Founder Decision Report: OP-COURT POCKET Option A (Rev 5) vs Option B (V-Next Jetson)

**Date:** 2026-12-23  
**Status:** Complete — Reviewed by 2 independent adversarial auditors (`pro` Physics/Thermal/Mechanical + `flash` Product/UX/Cost)  
**In Response To:** [`2026-12-23-ballboy-vnext-jetson-liion-handoff.md`](./2026-12-23-ballboy-vnext-jetson-liion-handoff.md)

| Option A (`Rev 5` — Ready Today, 15 STLs) | Option B (`V-Next` — Concept Blockout) |
| :---: | :---: |
| ![Rev 5 Pickup](../../ballboy/docs/renders/cad_pocket_pickup.png) | ![V-Next Cutaway](../../ballboy/docs/renders/cad_vnext_cutaway.png) |

---

## 1. Executive Summary & Unanimous Recommendation
**Unanimous Expert Recommendation: `Option C (Staged)` — Put Option A (`Rev 5`) on a real court first, then build a cleaned-up Option B only after real players validate the autonomous net ball boy.**

- **Option A (`Rev 5`, pushed to `origin main` @ `3515de0`):** **100% built and verified today** (`15` manifold Bambu X1C STLs, `25/25` STL invariants, `19/19` Python tests, `7/7` C++ safety tests, `CTest`, `Dart`, `219 KB` zero-WebGL 3D viewer, working CoreML/LiteRT vision). Costs **`~$235–260` parts (`~$275–305` landed + `$18` charger)**, runs **`~4.8 h`**, and **actually throws `11.0 m` 1-bounce baseline returns** one ball at a time. To protect a `$1,000` personal phone, run a **`~$90` used phone + `$10` polycarbonate cage** during testing.
- **Option B (`V-Next` Jetson Orin Nano + Soft Roller + `4S 21700`):** Solves two real product problems (**phone stays in your pocket** + **rock-solid `14.3 m/s²` anti-faceplant balance**), **but** costs **`~$610–660` landed (`+$20` charger, `~2.2–2.4×` Option A)**, needs **`3–6 months`** of brand-new Jetson/TensorRT/UART/CAD work (currently `0%` software, concept blockout CAD only), **stops `6.9 m` short of the baseline** (`3–5 m` roll only), runs **`~1.3–2.3 h`** active (not `2.5 h`), and hits **real thermal, camera-height, and packaging traps** caught below.

---

## 2. Side-by-Side Comparison (Post-Audit Corrected, Apples-to-Apples)

| Metric | Option A — `Rev 5` (Docked Phone + 1-Bounce Toss) | Option B — `V-Next` (`Orin Nano` + Reverse-Roll) | Option B2 — `V-Next` (`RK3588S` Vol.) |
|---|---|---|---|
| **Landed DIY Cost** *(incl. ship/tax)* | **`~$275–305`** *(+$18 charger; +$90 opt. used phone)* | **`~$610–660`** *(+$20 charger)* | **`~$455–515`** *(+$20 charger)* |
| **Parts Subtotal** *(corrected)* | `~$235–260` *(4× bevels, bearings, carbon, clicker fixed)* | `~$575–610` *(adds NVMe, 3rd drv, real AR0234, gate, bevels)* | `~$425–470` *(adds Wi-Fi/BT, cooler, NVMe)* |
| **Real Mass (dry / loaded)** | **`2.40 / 2.79 kg`** *(STL-verified)* | **`~2.51 / 2.69 kg`** *(exact STL + missing bevels, gate, BMS)* | `~2.48 / 2.66 kg` |
| **Folded / Outer Size (`mm`)** | `368 × 215 × 167` *(fits tennis bag)* | `~376 × 226 × 148` *(lower height, slightly wider)* | `~376 × 226 × 148` |
| **X1C Print Bed (`256 mm`)** | **PASS** *(15 STLs, all `<= 238 mm`, `Z=0`)* | **FAIL unsplit** *(blockout `270 mm` shell → needs 2-pc split)* | Needs 2-pc split |
| **Active Match Runtime** | **`~4.8 h`** *(`4S 26650 LiFePO4`, `38.4 Wh`)* | **`~1.2–2.3 h`** *(`4S1P 21700 NMC`, `72 Wh` nominal)* | `~1.5–2.5 h` |
| **Ball Return UX** | **`11.0 m` 1-bounce baseline** + `4.8 m` svc + `3.6 m` roll (`1-ball` gate!) | **`3–5 m` ground roll only** *(6.9 m short of baseline!)* | `3–5 m` roll only |
| **1-Ball Metering** | **YES** *(`MG90S` gate, verified)* | **NO without adding `$4 MG90S` gate** *(dumps 3 in `~0.5 s`)* | Needs `$4` gate |
| **Anti-Faceplant (`a_tip`)** | **`6.25 m/s²`** *(safe vs `3.2 m/s²` brake)* | **`~14.6 m/s²`** *(stronger margin, `~91 mm` behind axle)* | `~14.6 m/s²` |
| **`95°F` Sun Thermal** | Phone may dim *(4010 fan + visor)*; ESP32 cool | **`92.9–107.9°C` @ `25 W` Super (FAIL)**; **`71.9–84.8°C` @ `15 W` white** *(charcoal FAILS!)* | Cooler, still needs white ASA + `15 W` cap |
| **Personal Phone Risk** | Exposed at `Z=269 mm` *(mitigate w/ `$90` used phone)* | **Safe in pocket** | Safe in pocket |
| **Code & CAD Readiness** | **100% done** *(15 STLs, FW, C++, Dart, CoreML)* | **0% code** *(blockout SCAD has 3 clashes — needs redesign)* | 0% code + Linux MIPI bring-up |
| **Time to First Court Test** | **1–2 weeks** | **3–6 months** | 4–8 months |

---

## 3. All 7 Option B Stress-Test Findings (Brutally Honest)

1. **Mass, Balance & Print Bed:** Realistic Option B is **`~2.51 kg` dry / `~2.69 kg` loaded** (only `~0.10 kg` lighter than Option A's `2.79 kg`, because `4S1P 21700` `72 Wh` weighs `~435 g` w/ BMS/holders — *half the weight per Wh*, not half the pack weight, since Jetson draws `10×` ESP32 power!). Balance is awesome (`CG_X ≈ 91 mm` behind axle → **`14.6 m/s²`** anti-faceplant). Single `270 mm` shell fails X1C `256 mm` bed and must split into 2 bolted halves.
2. **Drive Motors & Sprint Speed (`85 mm` vs `65 mm`):** `85 mm` + `JGB37-520 750 RPM` wins cleanly over `65 mm` (`JGA25-370`). With realistic `Kt = 0.115 N·m/A`, true `0.576` front-axle fraction, and **FWD dynamic weight transfer** (`a_grip = 3.55 m/s²` dry, `1.91 m/s²` dew): `13.7 m` sprint takes **`5.63 s` dry / `5.86 s` damp / `6.12 s` dew**. **CRITICAL:** `MDD3A` (`16 V` abs max, `3 A/ch`) & `TB6612` **WILL FAIL** on `4S Li-ion` (`16.8 V` full!) and `11.35 A` unclamped pair stall — **must mandate `Cytron MDD10A` (`5–30 V`, `10 A/ch`) + separate 3rd channel driver for the roller**. Also `64–72 mm` motors cannot fit transversely beside a `67 mm` ball (`50 mm` usable) — needs longitudinal bevel gearboxes (`+90 g`, `+$15–25`).
3. **Thermal & Sun-Soak (`95°F / 35°C` Direct Sun):** Dark charcoal ASA **fails hard** (`82.3°C` Jetson @ `15 W`, `50.8°C` battery). Chalk-white ASA passes `15 W` only with breeze (`71.9°C`, battery `43.4°C`), **fails `25 W` Super (`92.9–107.9°C`!)**, and runs **hot (`84.8°C` Jetson / `51.2°C` batt)** in calm `1000 W/m²` sun with realistic `2.5 CFM` dusty-mesh flow.
4. **`26 J` (`67 mph`) Impact & Low Camera Physics:** Front slope (`59.3°` from horizontal) transmits **`sin²(59.3°) = 73.9%` (`19.28 J`)** normal energy (not `25%`). **`2 mm` PC shield yields (`77.6 MPa` peak uniform)** — **must use `3 mm` PC in a rigid bezel** (`22.4–34.5 MPa`, `1.8–2.8×` margin). **CRITICAL:** Low camera `Z = 108–120 mm` is both **blocked by the `Z = 108 mm` roller** and suffers catastrophic monocular ranging error (`±0.5°` pitch bump warps `12 m` estimate from **`5.4 m` to `99.1 m`**!). Must raise camera pod to **`Z = 200–300 mm`** (at `269 mm`: `8.3–21.6 m`) or add pitch stabilization.
5. **Soft Roller & Reverse-Roll Metering:** Soft silicone foam (`μ_wet ≈ 0.60`) beats slick TPU `90A` (`0.35`) for wet balls, and `590–786 RPM` hits `3–5 m` rolls. **However:** a passive open 3-ball trough with zero gate **dumps all 3 balls in `~0.5 s`** (must add back `$4 MG90S` gate or accept 3-ball dump); `27 mm` vertical roller bite stalls mini gearmotors on Shore 25A (use `~6–10 mm` bite or Shore 00/10A sleeve); and a `5°` floor slope lifts Ball #1 into the Jetson divider!
6. **Closed Ski-Tip Wings & Net Clearance:** `220 mm` span, `34.0°` taper, `+106 mm` lead-in handles `±55 mm @ 1.2 m/s` cleanly (`0.0 mm` net snag on `x = 0.65 m` parallel sweep).
7. **BOM & Execution Reality:** Missing Jetson NVMe/SD (`$28–38`), 3rd driver (`$8–14`), real `AR0234 70°` kit (`$60–85`), bevels (`$12–16`), `$4 MG90S` gate, `3 mm` PC, and shipping/tax push Option B to **`~$610–660` landed (`+$20` charger)** vs Option A **`~$275–305` landed (`+$18` charger)**. *(Note: the blockout SCAD `ballboy_vnext_sweeper.scad` also has 3 intentional concept-stage clashes flagged by the `pro` auditor — `wing_wheel`, `roller_shell`, `ball3_roller` — that must be CAD-fixed before printing if Option B is ever greenlit.)*

---

## 4. Independent Reviewer Votes
- **Physics / Thermal / Mechanical Auditor (`pro`):** **`RECOMMENDATION: Option C (Staged)`** — Do not spend `$575+` on Option B's concept blockout until shell split (`<= 250 mm`), camera height (`Z >= 200–300 mm`), bevel drivetrain, `MDD10A`, `MG90S` gate, framed `3 mm` PC, and calm-sun thermal duct are STL-verified.
- **Product / UX / Cost Critic (`flash`):** **`RECOMMENDATION: Option C (Staged)`** — Put Option A (`Rev 5`) on a real court immediately (`~$275–305` + `$90` used phone / PC cage) to prove real player demand and keep `11.0 m` 1-bounce baseline feeding before committing `$610–660` and `4+ months` to an uncoded Jetson reverse-roller.

### Phase-2 Checklist (Only If Founder Greenlights Option B Later)
1. Split ASA shell (`<= 235 mm`/half, chalk-white mandatory), raise camera visor to **`Z >= 220 mm`**, add **`3 mm` framed PC shield**.
2. Switch handoff spec from `MDD3A`/`TB6612` → **`Cytron MDD10A` + 3rd ch roller driver**, `2 mm` → **`3 mm` PC**, `4S1P 21700` cell holder space (`+5 mm/side`), longitudinal `JGB37-520` bevel drivetrain, `6–10 mm` roller bite, and `$4 MG90S` 1-ball gate.
3. Cap Jetson Orin Nano at **`15 W` mode** with dual-sided shaded intake louvers (`> 25 cm²` open area) and full STL pairwise collision verification matching `verify_ballboy_cad.py`.

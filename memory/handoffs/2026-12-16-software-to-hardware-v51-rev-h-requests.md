# Software → Hardware Handoff: V10-Low v5.1 (Rev H) Verification & 3 High-ROI Requests

- **Date:** 2026-12-16
- **From:** Software & Simulation Team (verified by Dual Hyper-Vigilant Reviewers)
- **To:** Hardware Team
- **Baseline Synced:** `d6db384` (`V10-Low v5.1 Rev H`, `schema_version: 5.1`)

---

## 1. Software Verification Summary on `v5.1 Rev H`
- Updated [`tools/sim_halfcourt_v2_honest.py`](../../tools/sim_halfcourt_v2_honest.py) to match `v5.1 Rev H`:
  - Landscape `0.5x` lens pose `[163.4, +54.0, 462.1]` mm (`lens_y = +0.054 m`, `lens_z = 0.462 m`).
  - Closed-loop rigid ASA rear-wheel fenders outer half-width `0.213 m` (`+11 mm` wider than `0.202 m` tires).
  - Funnel sweep half-width `0.203 m`, brow ToF `[247, ±24, 180]` mm (`tof_stop_m = 0.175 m`), `30`-ball bin.
  - Honest zero-fan passive white ASA shade thermal budget (removed v4.2 `5015` active-blower `-4.5°C` credit).
- **20-Court Unseen Hard-Court Holdout (`701..720`, `μ = 0.75`, 28-ball basket fill):**
  - Both `V32_Baseline` (`298.4 s`, `73.1 m`) and `V38_LockedTSP` (`370.3 s`, `106.1 m`, `93.1%` strict monotonic sequential path accuracy) achieved **`20/20` clean (`0/20` net snags, `0` tips, `0` bumps)** using direct open-ToF + `LD2410C` radar net stealth-creep (`50%` roller, `≤30%` drive) + `1.45 s` pre-resurvey net backout.

---

## 2. Three Low-BOM Hardware Improvement Requests (Optional Rev I)

### Request #1 (P0 — Passive Thermal Margin on `40°C` Hard Courts): Open-Back Aluminum Heat-Spreader + `6 mm` Chimney Vent in White ASA Phone Cradle (`~$1` BOM, `0 W`)
- **Problem found by RC Thermal ODE:** Removing the `5015` fan leaves the phone's rear glass pressed against solid white ASA (`k = 0.18 W/m·K`). On a `40°C` ambient court (`55°C` acrylic surface), dual-cam + NPU hits **`50.9°C` (`0.42×` FPS throttle) in 4–5 min** — right inside our `5.0–7.1 min` (`300–428 s`) 28-ball burst window.
- **Proposed Fix:** Cut out the rear face of the white ASA cradle, bond/inset a thin anodized aluminum backplate (`~$1`), and leave a `6 mm` top/bottom convective chimney air gap under the white ASA sun hood (optionally keeping screw bosses if a user later adds a 5V micro-fan). Drops steady-state phone temp `3–5°C` with **0 W, 0 wires**.

### Request #2 (P0 — Eliminate `+40–70 s` Parallel-Fence Radar Slowdown): Decoupled Upper Net Glide Arch (`<$2` BOM, `~35 g`)
- **Problem found in 20-court sim:** Because `v5.1 Rev H` has no upper guard above `Z = 92 mm`, software must latch `LD2410C` open-ToF radar stealth-creep (`0.14 m/s`, `50%` roller) to guarantee `0/20` snags on sagging nets. However, the `120°` radar cannot distinguish a parallel chain-link fence from a sagging net when narrow `15°` ToFs look clear down the fence — costing **`+40 s` on `V32_Baseline` (`258 s → 298 s`) and `+70 s` on `V38`**!
- **Proposed Fix:** Add a lightweight compliant `Ø6 mm` fiberglass/nylon rod or curved `2 mm` HDPE upper ski-arch running from the **mast base (`X=113, Z=218`) forward over the radar brow (`X=236, Z=195`) and down to the front deck** — **completely decoupled** from the front flex bows (zero stiffening of front-bow compliance!). Physically deflects sagging upper net cords so software can run full cruise speed along fences while keeping `0/20` snags.

### Request #3 (P1 — Lock Path Accuracy `>= 95.5%` & Zero Resurveys): Confirm Hall Encoders in `v5.1` BOM + Zero-Slop Mast Pin / Optional `+18 cm` Mast Height (`0.65 m`)
- **BOM Check:** Please confirm `2× JGB37-520` **with built-in AB Hall encoders** (GPIO 36/39) remain locked in the `v5.1` BOM (macro-path following relies on `±1.5%` Hall + CoreMotion odometry).
- **Optics Math (`∂d/∂θ = -d²/h`):** At `h = 0.462 m`, `12 m` monocular range sensitivity is `5.44 m/deg` (`±0.93 m` `1σ` error under honest `±0.14°` stationary averaging), capping locked-path accuracy at `93.1%` (`1.6` resurveys). Tightening cradle tilt retention (snug mechanical side-lip + zero-slop `Ø5 mm` upright lock pin `< ±0.15°`) and optionally raising the folding mast `+15–18 cm` (`h ≈ 0.62–0.65 m`, if CG/tip margin stays `> 35°`) cuts `12 m` range error by **`-30%`**, unlocking `>= 95.5%` strict path-following with `~0` resurveys.

---

## 3. Next Software Action (In Progress)
- Building **V4.0 Rolling-Horizon Macro-Plan** (macro cluster tour + opportunistic local scoop) to recover `~255 s / 75 m` speed while keeping `0/20` snags on `v5.1 Rev H` even before any Rev I hardware updates.

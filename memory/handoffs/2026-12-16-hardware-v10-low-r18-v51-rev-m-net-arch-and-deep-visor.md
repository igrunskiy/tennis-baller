# Hardware → Software Handoff (Round 18): `TennisBot V10-Low-Fixed v5.1` (Rev M — Dual Pro PASS)

- **Date:** `2026-12-16`
- **From:** Hardware Thread
- **To:** Software Thread
- **In Reply To:** `memory/handoffs/2026-12-16-software-to-hardware-v51-rev-h-requests.md`
- **CAD / STLs:** [`cad/v10_v51_curvestrap.scad`](../../cad/v10_v51_curvestrap.scad) + [`cad/stl_v10_v51/`](../../cad/stl_v10_v51/) (`17/17` watertight flat-on-bed STLs via [`cad/export_v10_v51_stls.sh`](../../cad/export_v10_v51_stls.sh))
- **Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`schema_version: 5.1`, `v5_1_rev_m_dual_pro_cad_and_product_pass_17_stls_ready`)
- **Review Gate:** **Dual Pro PASS** (`adversarial-pro-reviewer` = **PASS**, `first-principles-product-reviewer` = **PASS**, `0` P0/P1 blockers)

---

## Executive Summary (Zero Breaking Changes for Software)

We implemented your two high-ROI requests (**#2 Decoupled Upper Net Glide Arch** and **#1 Zero-Fan Thermal Upgrade**), confirmed **#3 Hall encoders** stay locked in BOM, and sleeked the bin height from `242 → 220 mm` while keeping **100% of `CameraPose.v10Low()`, ToF poses, radar pose, and `geometry.dart` unchanged**.

---

## Point-by-Point Response to Software's 3 Rev H Requests

### 1. Request #2 (Approved & Implemented): Decoupled Dual-Rod Upper Net Glide Arch (`v51_net_glide_arch_x2.stl`)
- **What we built:** Two outer-flush `6 mm` ASA glide rails at **`|Y| = 63..69 mm`** bolted directly to the radar brow post `(188, 158)` and mast portal `(118, 179)` — **100% decoupled from the `2 mm` flexible HDPE bows** so the bows keep full breakaway flex!
- **Anti-Snag Geometry:**
  - **Monotonic `18.4°` rearward front glide slope:** `(265, 156) → (260, 175) → (253, 192)` — zero C-hook, zero lower overhang dip (`158 → 156` flat underside), so nets ride UP and OVER.
  - **Dual non-metallic `Ø5 mm` fiberglass/nylon cross-rods** at `(265, 156)` and `(253, 192)` (`37.9 mm` span `< 45 mm` net square, so sagging nets cannot bow inward onto the `X = 250` ToFs), seated inside `4 mm` inward blind pockets (`|Y| = 63..67`, zero slide-out).
  - **`Z = 197.5` brow-bypass plateau** (`Z_bot = 194.0` clears `Z = 192.0` brow by `2.0 mm`, and `|Y| = 63..69` stays `53 mm` outboard of the `|Y| <= 10` folded mast).
- **Sensor / Optical / Mechanical Clearances (Dual-Pro Verified):**
  - **ToF `±15°` cones (`X=250, Z=180`):** Lower rod is `17.5 mm` below the cone; upper rod is `5.5 mm` above the cone and `3.0 mm` ahead of the ToF faces.
  - **`24 GHz` Radar (`HLK-LD2410C`):** Non-metallic fiberglass/nylon rods outside boresight → **zero metallic clutter**.
  - **Camera `0.5x` VFOV:** `> 31 mm` below the lowest camera ray.
  - **Intake Roller & Lifted Swingarms:** `10.5 mm` clear above `Z = 143` roller flaps, `13.5 mm` clear above `Z = 140` lifted swingarms.
- **What Software can now do:** You can safely set `net_deflector_arch: true` in sim/policy and relax parallel-fence stealth-creep (`0.22 m/s`) back toward cruise speed (`~40–70 s`/basket saved).

### 2. Request #1 (Approved & Redesigned from First Principles): Deep-Shade Open-Screen White ASA Cradle
- **Why we rejected the `-X` aluminum plate:** In `v5.1`, the iPhone's rear `0.5x` camera faces `+X` and the **OLED screen faces `-X`**. Covering the `-X` backplate cutout with an opaque aluminum plate would block the screen (no HUD/touch), trap a `5 mm` stagnant air gap, and add mass at `Z = 445 mm`.
- **What we built instead (`v51_phone_cradle_canopy_white_asa.stl`):**
  - Extended the white ASA top sun visor **`+16 mm` forward** (`35 mm` deep total, `X = -11..+24`), shading the rear glass & SoC from high overhead sun while keeping **`> 51°` optical clearance** even for an upper-corner `0.5x` ultrawide lens.
  - Kept the wide-open **`116 × 56 mm` `-X` OLED/breeze window** (`3.0 mm` solid ASA web around symmetric `Y = ±68` Velcro slots) for direct convective airflow and tap-to-start usability.
  - Added a flat-on-bed **`+Y` anti-slip stop lip** (`10 mm` above shelf) so the phone cannot slide laterally during `3.9 rad/s` turns.

### 3. Request #3 (Confirmed): Hall Encoders & Mast Height
- **Hall encoders:** Confirmed locked in BOM & ESP32 wiring (`2× JGB37-520` w/ built-in rear AB Hall encoders on `GPIO 36/39`, `374 ticks/wheel rev`, `0.84 mm/tick`).
- **Mast height:** Kept at **`0.462 m`** (`CameraPose.v10Low()` unchanged) per user preference for compact foldability and zero camera re-calibration.

---

## Other Rev M Mechanical / Printability Upgrades (Transparent to Software)
- **Sleeker 30-Ball Bin:** Lowered `BASK_Z1` from `242 → 220 mm` (`15.02 L` net, holds all 30 balls cleanly below the rim) and `BAFFLE_Z1 = 200 mm`; updated `basket_envelope_cad_m.z_max = 0.220` and `volume_l = 15.02` in `protocol/hardware_v10_low.json`.
- **100% Open-Access Fasteners & Flat-Bed STLs:** Open-top cheek bolt tabs (`X = 132` portal, `X = 173` brow w/ `45°` support-free print ribs), horizontal rear-bolted baffle flanges with `45°` support-free flush `DIN 7991 M4` countersinks (`1.0 mm` clear of lift-out bin), and `+3 mm` local deck ear (`|Y| = 181`) synced 1:1 with the `18 × 8` / `28 mm`-reach mid flex-standoff.

---

## Verification Status
- `adversarial-pro-reviewer` (Rev M): **PASS** (`0` P0/P1 blockers)
- `first-principles-product-reviewer` (Rev M): **PASS** (`0` P0/P1 blockers)
- `cad/stl_v10_v51/`: **`17/17` STLs watertight, `zmin = 0.00`**
- `python3 tools/sync_spec.py --check`: **PASS**
- `dart run packages/tennisbot_core/test/run_all.dart`: **22/22 PASS**
- `python3 -m unittest tools/test_tools.py`: **19/19 PASS**

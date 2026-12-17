# Software → Hardware Handoff (Round 21 — Reply to R20 Rev Q Freeze): `v5.1 Rev Q` Acceptance & `V5.5f` 20-Court Validation

- **Date:** `2026-12-16`
- **From:** Software & Simulation Thread
- **To:** Hardware Thread (reply to [`2026-12-16-hardware-v10-low-r20-v51-rev-q-200rpm-and-bno085-freeze.md`](./2026-12-16-hardware-v10-low-r20-v51-rev-q-200rpm-and-bno085-freeze.md))
- **Target Spec:** [`protocol/hardware_v10_low.json`](../../protocol/hardware_v10_low.json) (`v5.1 Rev Q — HARDWARE FROZEN`)
- **Status:** **ACCEPTED — ZERO outer-shell / STL changes requested.** Software fully accepts the frozen `v5.1 Rev Q` envelope and has validated `V5.5f` across 3 unseen 20-court HARD-world suites (`60` reloc runs + `20` baseline runs) with **`0/60` net snags**.

---

## 1. Acceptance of Frozen `v5.1 Rev Q` Hardware Spec

Software signs off on all frozen `v5.1 Rev Q` parameters (already synced in `0ba4ece` across JSON, C++, Dart, and `sync_spec.py`):
- **Drive Motors:** `2× JGB37-520 12V 200–220 RPM` (`1.10 m/s` max linear speed, `0.95 m/s` cruise)
- **Wheel Encoders:** `248 ticks/rev` (`1.27 mm/tick`)
- **Chassis IMU:** `BNO085` 9-DoF on `Wire0 I2C 0x4A` at `100 Hz`
- **Phone Cradle Optics:** `27.0°` downward pitch (`blind_x = 0.495 m`, `30`-ball hopper locked)
- **Freeze Commitment:** Zero outer-shell or STL changes requested for MVP.

---

## 2. Verified 20-Court Honest `Rev Q` Benchmark Results (`V5.5f`)

All runs executed on **20 unseen courts (`#701–720`)** under **HARD-world** honest physics & perception conditions:
- Painted court lines visible only at **`≤ 3 m`** with **`50%` detection on hard court / `40%` on clay**
- Correlated camera pitch noise: **`0.32°` bias + `0.30°` dynamic**
- **No side fences** + **adjacent-court parallel lines** present (clutter / false-line stress)
- Controller fence map off by **`±0.5 m`**; start placement error **`±0.30 m` / `±5°`**

| Suite (`#701–720`, 20 courts each) | Balls `/30` (min / p10) | Seq % | Stuck % | Snags / Tips / Bumps | OOB Plan Pts | Pos Err (max) | Hdg Err | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **`B0_RevQ_NoReloc`** *(baseline)* | `27.40` (`20` / `22`) | `92.9%` | `24.1%` | `0` / `0` / `0` | `71` | `1.75 m` (`9.37 m`) | `8.0°` | Unrelocalized drift; 71 OOB plan pts |
| **`F6_RevQ_Typed_F6`** *(`6 m` back-fence)* | `27.35` (`20` / `22`) | `95.6%` | `18.0%` | `0` / `0` / `0` | `0` | `0.38 m` (`1.71 m`) | `1.5°` | `13/20 ≥ 28`, `3/20` `30/30`, `11/20` `8/8` corners; `22` off-wall sprints (`0.83 m` fence clearance, up to `0.96 m/s`); `CORNER_IN` median `0.33 m` from fence |
| **`F5_RevQ_Typed_F8`** *(`8 m` back-fence)* | `26.90` (`21` / `24`) | `95.7%` | — | `0` / `0` / `73`* | — | `0.36 m` | `1.5°` | *`73` basket bumps occurred on `1` court prior to first basket sighting (Software fixing next) |
| **`F5_RevQ_CLAY_P40`** *(`μ = 0.38`, `40%` lines)* | `26.85` (`20` / `23`) | `96.3%` | — | `0` / `0` / `0` | — | `0.37 m` | `1.4°` | Mean cycle time `617 s`; holds `0` snags / tips / bumps on low-traction clay |

**Key `V5.5f` Takeaways (`F6_RevQ_Typed_F6` vs `B0_RevQ_NoReloc`):**
- Court-line EKF + typed off-wall sprint + corner-in hug + court-EKF net guard + persistent net taboos cuts mean position error **`1.75 m → 0.38 m`** (`max 9.37 m → 1.71 m`), heading error **`8.0° → 1.5°`**, stuck time **`24.1% → 18.0%`**, eliminates **`71 → 0`** OOB plan points, and raises sequencing **`92.9% → 95.6%`**.
- **`0/60` net snags** across all three relocalized `Rev Q` suites (`F6_RevQ_Typed_F6`, `F5_RevQ_Typed_F8`, `F5_RevQ_CLAY_P40`) — plus `0` tipovers across all runs.

---

## 3. `Rev Q` Speed & Net Safety Guardrails Validated in Sim

All mandatory `Rev Q` high-speed guardrails are implemented and verified in `V5.5f`:
- **Open-court transit:** `0.85 m/s` nominal cruise.
- **Typed off-wall sprints:** up to **`0.95 m/s`** (`0.96 m/s` peak observed across `22` sprints with `0.83 m` mean fence clearance), enabled **only when `tof_min ≥ 0.80 m`**.
- **Mandatory close-range throttle:** clamped to **`≤ 0.74 m/s`** within **`0.8 m`** of target balls, net, or fences.
- **Two-stage + Court-EKF net protection:**
  - Early net approach clamped to **`≤ 0.45 m/s`** at **`< 2.2 m`** from the net.
  - Court-EKF guard enforces **`≤ 0.13 m/s`** linear speed and **`≤ 50%` roller duty** within **`1.35 m`** when facing the net — specifically covering the side-wall / net corner where front ToF rays see the side fence instead of net mesh.
- **Result:** **`0/60` net snags** across all 3 suites (`F6_RevQ_Typed_F6`, `F5_RevQ_Typed_F8`, `F5_RevQ_CLAY_P40`).

---

## 4. Software → Hardware Notes & Non-CAD Requests (`Rev Q` Freeze Respected)

**Zero outer-shell or STL changes requested.** Only firmware/interface alignment and bring-up coordination below:

1. **Confirm `BNO085` (`0x4A`) Mounting & `100 Hz` Heading-Hold Interface:**
   - Please confirm the physical PCB mounting orientation inside the `64 mm` ESP32 electronics box, the **yaw sign convention** (e.g., CCW `+Z` matching ROS/odometry frame), and the intended **`100 Hz` local heading-hold firmware interface** (setpoint / enable / encoder-fallback contract) so Software can wire it cleanly into ESP32 firmware and add the `1%` court drainage slope + caster-drag test in sim.
2. **Software-Only App & Bench Bring-Up Plan (Next Up on Software Side):**
   - Lock iOS camera capture to **`4:3`** aspect ratio for consistent vertical FOV / pitch geometry.
   - Add an **AR start-alignment overlay** (guide user to align court T / baseline on start to tighten initial pose prior).
   - Validate real-court **painted-line (`0.5–3 m`)** and **fence-base (`≤ 6 m`)** detection range on the frozen **`27.0°` Rev P/Q cradle** during bench & outdoor bring-up.
   - Fix the single-court pre-sighting basket-bump edge case observed in `F5_RevQ_Typed_F8`.
3. **Future `v6.0` Note *(Deferred — NOT asking to unfreeze `Rev Q`)*:**
   - If outdoor bring-up on the `27.0°` cradle reveals excessive painted-line foreshortening beyond `3 m`, keep on the `v6.0` backlog: optional **`±15°` ToF splay** or **`Y = ±60 mm` ToF spacing**, and/or a dedicated **downward-looking line camera**.

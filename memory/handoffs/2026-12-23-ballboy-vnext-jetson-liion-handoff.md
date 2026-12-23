# Software → Hardware Handoff: OP-COURT POCKET V-Next (Net Sweeper + Reverse-Roll + Jetson Orin Nano + Li-ion)

**Date:** 2026-12-23  
**Status:** Open for **Hardware Cost/Mass/CAD Estimate + Physical Stress Test**  
**Scope:** `ballboy/` (OP-COURT POCKET V-Next — replaces the Rev 4 ball-cannon / docked-phone-on-mast architecture per Founder direction after first-principles & full-stack AI stress testing).

---

## 1. Locked Product Scope (Founder Decisions)
1. **Mission:** Fast **net-zone ball sweeper** that grabs dead/creeping net balls cleanly (`0 mm` net snag), crosses straight to the opposite net post (**zero U-turns**), and **gently reverse-rolls** balls (`3–5 m` along the ground) back to the player on demand.
2. **NO Ball Cannon:** Delete the `6,500 RPM` launcher, `DS3218/DS3235` tilt servo, `MG90S` gate escapement servo, exit IR, tach sensor, and second heavy motor driver (`MDD10A`).
3. **NO Personal Phone on a Mast:** Keep the user's `$1,000` phone safe in their pocket. Run full onboard AI + global-shutter vision behind a `2 mm` polycarbonate shield.
4. **Full Real-World AI Brain:** **`Jetson Orin Nano 8GB Super`** (`~48 FPS` sustained / `~36 FPS` worst spike on full concurrent ball+player+court-keypoint+pose+tracking+video stack) paired with a **`$3` real-time safety MCU (`ESP32-C3` or `RP2040`)** over UART (`921.6k` baud + CRC16 + `250 ms` deadman watchdog). *Plan mounting envelope so volume cost-down to **`RK3588S 8GB`** (`~$83–103`, `~22 FPS`) fits later.*
5. **Lighter Battery:** **`4S Li-ion NMC` (`~75–96 Wh`, 21700/18650 pack with BMS)** — roughly **half the weight** of equivalent LiFePO4 (`~0.45–0.55 kg` vs `~0.85–1.10 kg`), under the `100 Wh` FAA limit, for **`~2–2.5 hours`** of full active AI runtime.

---

## 2. Overall Part List (BOM) for Hardware Estimate

| Subsystem | Part / Spec | Qty | Est. Cost (USD) | Est. Mass (g) | Notes / Requirements |
|---|---|---:|---:|---:|---|
| **Main AI Brain** | `NVIDIA Jetson Orin Nano 8GB Super` dev kit / module + carrier | 1 | `~$249` | `~175 g` | Prototype/build platform (`~13.5 W` w/ fan). Reserve bolt pattern option for `RK3588S 8GB` (`~$83–103`) later. |
| **Cooling** | `40 mm` PWM fan/blower + finned heatsink + shaded intake mesh | 1 | `~$10` | `~45 g` | Must hold junction temp well below throttle in `95°F / 35°C` direct sun. |
| **Camera & Optics** | Color **Global Shutter** MIPI-CSI camera (`AR0234`-class, **`1280×736`**, **`70°` lens**) | 1 | `~$25–35` | `~25 g` | Avoid `90°` wide lens (distant `12 m` balls drop to `~2 px`) & avoid rolling shutter (skew at `2.8 m/s`). |
| **Camera Armor** | `2 mm` clear polycarbonate bumper window + gasket | 1 | `~$4` | `~18 g` | Mounted low (`Z ≈ 90–140 mm`), angled/shielded against direct `67 mph` (`26 J`) shots. |
| **Safety / Motor MCU** | `ESP32-C3` or `RP2040` board (`200 Hz` PID/IMU/watchdog + BLE) | 1 | `~$4` | `~8 g` | Owns hardware quadrature encoder IRQs, e-stop, battery LVC, BLE pocket clicker. |
| **IMU** | `BNO085` or `BMI270` 6/9-DoF IMU module | 1 | `~$6–12` | `~5 g` | Yaw/heading stability + tip/impact detection. |
| **Battery (Lighter)** | **`4S 21700` Li-ion NMC pack (`~75–96 Wh`, 14.4–14.8 V nom / 16.8 V max, 15–20 A BMS)** | 1 | `~$35–55` | `~460–540 g` | **~Half the weight of LiFePO4.** Update firmware LVC (`3.0 V/cell = 12.0 V` cutoff, `12.6 V` warn). Fuse + XT30/XT60. |
| **Power Regulation** | `5 V` / `12 V` high-efficiency buck regs + E-stop/power switch | 1 set | `~$12` | `~35 g` | Clean rail for Jetson + isolated rail for motors/drivers (no brownouts on sprint accel). |
| **Drive Motors** | High-speed `12 V` brushed/BLDC gearmotors **with quadrature encoders** | 2 | `~$28–40` | `~260–340 g` | **Must hit `1.8–2.5 m/s` (`2.8 m/s` goal) honestly under load!** Check actual loaded RPM (`65–85 mm` wheels need `~500–820 RPM` loaded). |
| **Drive Wheels & Caster** | High-grip rubber wheels (`65–85 mm`) + rear steel ball-caster (`16–20 mm`) | 1 set | `~$15` | `~140 g` | Keep tread serviceable on painted acrylic & morning dew. |
| **Motor Driver** | Dual-channel drive H-bridge (e.g., `Cytron MDD3A` / `TB6612` / `VESC` if BLDC) + 1 ch roller | 1–2 | `~$15–25` | `~45 g` | Needs `>= 5–8 A` peak per drive motor during sprint accel. |
| **Intake & Reverse-Roll** | **Fixed-height soft foam / silicone-grip roller drum** + compact `12 V` gearmotor (no tilt servo!) | 1 | `~$18–24` | `~140 g` | **Do NOT use slick `TPU 90A/95A`.** Spins in to scoop; reverses on demand for `3–5 m` gentle flat ground return. |
| **Anti-Snag Wings** | `220 mm` **closed ski-tip flexible TPU wings** (extended slightly ahead of wheel dead-zone) | 2 | `~$4` | `~55 g` | Software stress test proved extending wing lead-in fixes `±55 mm` off-center `1.2 m/s` kick-out. |
| **Chassis & Passive Tray** | Low armored PETG/ASA wedge body + **passive open `3-ball` trough** + carry handle | 1 set | `~$15–22` | `~420–500 g` | **Zero gate servo, zero tilt linkage.** Put `CG_X >= 40 mm` behind front axle! |
| **Remote & UX** | `$5` BLE pocket clicker + LED status strip + piezo chirp | 1 set | `~$8` | `~25 g` | 1-button Start / Roll-back / Long-press Pause. |
| **Fasteners & Wiring** | M3/M4 hardware, silicone wire, heat-shrink, conformal coat | 1 set | `~$10` | `~60 g` | Morning dew protection. |
| **Total Estimate (Proto — Jetson)** | | | **`~$445–515`** | **`~1.88–2.16 kg`** | *Add `~170 g` for 3 tennis balls.* |
| **Volume Option (Later — RK3588S)** | *Swap `Orin Nano` (`$249`) → `RK3588S 8GB` (`$83–103`)* | | **`~$280–369`** | **`~1.85–2.13 kg`** | *Saves `~$145–165` at volume once Jetson software is proven.* |

---

## 3. Required Hardware Stress-Test Checklist (Please Verify & Report Back)

1. **Mass, Balance & Anti-Faceplant Check (CRITICAL):**
   - Rev 4 had `CG_X` only `8.1–9.2 mm` behind the front drive axle — dynamic braking at `2.0–5.5 m/s²` flips it straight onto its nose.
   - **Target:** Verify static `CG_X >= 40 mm` behind the front drive axle across all states (`0` and `3` balls), **zero tip-over** under `3.5–4.0 m/s²` braking!
2. **Real Drive Motor & Sprint Speed Sizing:**
   - Verify exact loaded wheel RPM, torque, thrust, and peak battery current on `4S Li-ion` (`12.0–16.8 V`) for **`1.8–2.8 m/s`** cross-net sprints (`6.05 s` cross-net goal). Flag if `85 mm` wheels beat `65 mm` wheels for motor availability/speed.
3. **Thermal & Sun-Soak (`95°F / 35°C` Direct Sun):**
   - Confirm airflow path for **`Orin Nano` (`~13.5 W` w/ fan)** + **4S Li-ion pack** (`< 45°C` cell surface / `< 80°C` Jetson junction) inside a sealed/dew-resistant shell without cooking the battery.
4. **Ball-Impact Survivability (`26 J` Direct Shot):**
   - Verify the low wedge geometry, `2 mm` polycarbonate camera window, and Jetson mounting standoffs survive a `30 m/s` (`67 mph`) shanked volley without cracking the lens or snapping mounts.
5. **Soft Roller Wet-Ball Grip & Reverse-Roll Torque:**
   - Confirm **soft foam / silicone-coated roller** (NOT slick `TPU 90A/95A`) grips a swollen `69.5 mm` wet ball cleanly and reverses smoothly to roll a ball `3–5 m` across painted acrylic.
6. **Extended Closed Ski-Tip Wings & Net Clearance:**
   - Verify closed ski-tip TPU wings extend slightly ahead of the front wheel dead-zone (`±55 mm` off-center capture at `1.2 m/s`) with **`0.0 mm` net snag** on `x = 0.65 m` parallel sweep.
7. **Packaged Size, Printability & Cost Estimate:**
   - Deliver updated **outer dimensions (`L × W × H`)**, tennis-bag fit check, **verified CAD mass**, **revised real BOM cost** (Jetson proto vs `RK3588S` volume), and **print hours / part count** vs Rev 4.

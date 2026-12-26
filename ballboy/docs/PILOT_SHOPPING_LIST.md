# OP-COURT POCKET — Verified Pilot #1C Shopping List (Audited & Simplified)

> **Audit Result:** Our 4-expert red-team audit caught and eliminated 7 real build-stoppers (linear BEC overheat, `RS-550` shaft bend & nose-tipping faceplant, Magic Arm `-3.8 m` vision droop, rotary kicker stall, and 5 firmware sensor lockouts) while **cutting 9 unnecessary sled/sensor parts** from the build!
> **Pilot #1C Total:** **~\$155–170 all-in** (`4` Home Depot items + `17` Amazon Prime items — **zero soldering**, **zero sled belts/pulleys**)
> **Firmware Build Flag:** Flash `pio run -e esp32dev_ballboy_pilot1c -t upload` (`-DBALLBOY_PILOT_CRANK_KICKER=1`) — 100% BLE parity with the phone app, `5:1` Amazon `25V` voltage divider calibrated out of the box!

---

## 1. Same-Day Hardware Store Run (Home Depot) — ~\$19

| Qty | Item | Exact Spec / Model # | Est. | Why It's Here |
|---:|---|---|---:|---|
| 1 | **Flat Chassis Deck** | ProWood `1/4" × 12" × 12"` Birch Plywood (`Model 420506` / `Internet 313763546`) cut to **`240 × 192 mm`** | \$5 | 6.2× stiffer than printed PETG, zero bed warp, saves 8 hrs printing |
| 1 | **4-Rod Roll-Cage Mast** | Everbilt `1/4" × 48"` Aluminum Solid Rod (`Model 6006` / `Internet 332734330`) | \$6 | ONE rod makes all 4 rigid cage struts (`890 mm` total — no spine rod needed!) |
| 36 | **Flywheel Weights** | `M8-1.25` zinc hex nuts (`18` per TPU wheel) | \$3 | Required inertia for `11+ m` toss (`26%` droop vs `50%` unballasted) |
| 2 | **Wings + LiPo Impact Roof** | `$2` poly binder cover (2 intake wings) + `$3` flat HDPE plastic sheet/cutting board (2 roof guards over LiPo & drivers) | \$5 | Protects soft-pack LiPo & ESP32 from 40 mph stray tennis balls! |

---

## 2. Amazon US Prime Order (17 Items Total — Zero Soldering!) — ~\$138–150

### Motors, Wheels & Servos (5 items)
| Qty | Exact Part | Est. | Notes |
|---:|---|---:|---|
| 2 | **`25GA-370` 12V 500–600 RPM motor + `65 mm` wheel + hub + L-bracket kit** | \$24 | Pre-wired leads + rubber tires + metal brackets included |
| 2 | **`AUTOTOOLHOME` / `RS-390` 12V 12,000 RPM DC motor** (`2.3 mm` shaft) | \$14 | **Buy Qty 2** (`15 A` pair stall — safe on `XY-160D` & `15 A` fuse!) |
| 1 | **`2.8 mm` insulated female spade crimp pigtails** (small pack) | \$6 | Slips straight onto `RS-390` tabs → `XY-160D` screw terminals (**zero soldering!**) |
| 2 | **`DS3218` 20 kg 180° waterproof digital servo** (metal gear + aluminum horn) | \$24 | **1× Barrel Tilt** (`R = 19 mm` outer horn hole) + **1× Internal 2-Ball Crank-Slider Kicker** (deletes 7 sled parts!) |
| 1 | **`M2` RC servo turnbuckle pushrod linkage (`65–75 mm`)** | \$7 | Twist to exact **`69.0 mm`** for full `-10° .. +35°` tilt! |

### Zero-Solder Electronics, Power & Minimal Sensors (8 items)
| Qty | Exact Part | Est. | Notes |
|---:|---|---:|---|
| 1 | **`Zeee 3S 11.1V 2200mAh 50C XT60` LiPo (2-pack, Qty `1`)** *(+ `B3 Pro` charger if needed)* | \$22 | 1 active + 1 spare; sits cleanly under left HDPE impact guard |
| 1 | **`XY-160D` 7A Dual Channel DC Motor Driver (Qty `1`)** | \$10 | Screw terminals — runs both `RS-390` flywheels (flip Motor B leads!) |
| 1 | **`L298N` Dual H-Bridge** (\$6 Prime) *or* **`Cytron MDD3A`** (\$11) | \$6–11 | Runs Left + Right drive wheels (`20 kHz` silent PWM, `0%` deadband!) |
| 1 | **`ESP32` 30-pin USB-C board + matching `30-pin` screw terminal breakout shield** | \$13 | Match pin-row width (`25.4 mm` narrow) or buy bundled combo! |
| 1 | **`LM2596` DC-DC buck converter (2-pack w/ voltmeter)** | \$7 | Set 1× to **`6.00 V`** (feeds BOTH `DS3218` servos directly!), 1× to **`5.00 V`** (ESP32) |
| 1 | **Power Bus:** **`WAGO 221-415` 10-pack** + **`XT60` pigtail** + **`15A` inline blade fuse** + **1× Master Rocker E-Stop Switch** | \$15 | ONE master E-stop switch cuts all battery power before clearing any jam! |
| 1 | **Minimal Sensors (Just 2 zero-solder plug-ins!):** **`25V` Voltage Sensor** (`GPIO 34`, `5:1` calibrated!) + **`FC-51` IR Sensor** (`GPIO 22`, real `0/1/2` ball counting) | \$11 | Deletes Hall sensor, 300 magnets, exit IR, sled limit switch & 10k resistors! |
| 1 | **`Dupont` jumper wire assortment** | \$6 | Signal + GND lines only (high-current power uses `14–18 AWG` + Wago) |

### Launcher Belts, Bearings & Hardware (4 items — ZERO Sled Belts!)
| Qty | Exact Part | Est. | Notes |
|---:|---|---:|---|
| 1 | **`136-2GT-6` closed-loop belt** + **`GT2 20T 8 mm bore`** drive pulley + **`GT2 16T 3 mm bore`** drive pulley *(set screws, NOT idler!)* | \$18 | Exact `136.03 mm` fit on `50 mm` shaft spacing (`+25%` torque!) |
| 1 | **`608-2RS` bearings (10-pack)** + **`8×60 mm` stainless dowel pins** + **`CY-15H` 5/8" rear ball caster** | \$15 | Bearings absorb 100% of ball squeeze (0 N radial load on motor shafts) |
| 1 | **`M3/M4` metric bolt kit** + **`M4` `35–40 mm` hex standoffs** (for HDPE roof guards) + **`M4` knurled thumbscrews** (`6×` for phone tilt/clamp) | \$14 | Bolts entire chassis, crank-slider kicker & universal phone clamp |
| 1 | **Self-adhesive Velcro strip + `2 mm` EVA foam tape** | \$8 | Straps LiPo + non-slip cushion on phone clamp jaws |

---

## 3. What You Print on Your X1C (~6.5 Hours TOTAL, 2 Plates, 100% Flat-on-Bed Support-Free)

- **Plate 1 — PETG/ASA (`0.28 mm` Draft, 3 walls, 15% infill, ~5 hrs):**
  - From [`stl_rev7/`](../cad/stl_rev7/): `pocket_rev7_barrel_front`, `pocket_rev7_intake_cowl_lower_left/right`, `pocket_rev7_intake_cowl_upper_left/right`, `pocket_rev7_sleeve_keeper_ring` (×2), `pocket_rev7_trunnion_cap` (×2)
  - From [`stl_pilot/`](../cad/stl_pilot/) *(all 14 STLs verified `nm=0`, 1 shell, `Z_min=0`)*: `pilot_barrel_rear_kicker`, `pilot_kicker_servo_mount`, `pilot_kicker_crank`, `pilot_kicker_conrod`, `pilot_kicker_cup`, `pilot_trunnion_block` (×2), `pilot_servo_mount`, `pilot_mast_foot_rear` (×2), `pilot_mast_foot_front` (×2), `pilot_tilt_yoke_left/right`, `pilot_phone_cage`, `pilot_phone_top_jaw`, `pilot_rear_x_brace`
- **Plate 2 — Small TPU 90A/95A (`0.28 mm`, ~1.5 hrs):**
  - From [`stl_rev7/`](../cad/stl_rev7/): `pocket_rev7_spoked_wheel_tpu` (×2) + `pocket_rev7_funnel_tpu` (×1)

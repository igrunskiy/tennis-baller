# OP-COURT POCKET — Easy-Order Pilot #1 Shopping List (Amazon Prime + Home Depot)

> **Goal:** Order every part in **1–2 days (Amazon Prime / Home Depot same-day)** — zero 3-week AliExpress hunts, zero rare closed-loop belts, zero custom spot-welded packs, zero printed drive wheels or sealed enclosures!  
> **Pilot #1 Total:** **~\$165–185 all-in** *(depends on whether you already own a LiPo charger, M3 screws, or Wago nuts)*  
> **Zero Firmware Changes:** Every swap below preserves the exact verified Rev 7.1 voltage (`11.1 V` nom, `9.9 / 10.2 / 10.5 V` LVC), pinout, and kinematics!

---

## 1. Same-Day Hardware Store Run (Home Depot / Lowe's / Target) — ~\$16

| Item | Exact Spec to Grab | Est. USD | Replaces (Why It's Easier) |
|---|---|---:|---|
| **Flat Chassis Deck** | **1/4" (`6 mm`) Baltic birch plywood project panel** OR **\$5 HDPE plastic cutting board** — cut to **`240 × 192 mm`** | $5.00 | Replaces **8 hours** of printing `base_pod` + `pod_lid_u`! |
| **Mast & Spine Rod** | **ONE `1/4"` (`6.35 mm`) × 48" aluminum rod** *(or `Ø6 mm` aluminum rod / hardwood dowel)* | $6.00 | Zero itchy fiberglass dust; cuts cleanly in 10 sec w/ mini tubing cutter! |
| **Flywheel Weights** | **36× M8 steel hex nuts** (zinc-plated, `18`/wheel) | $3.00 | Hardware store bin — zero online wait! |
| **Flexible Intake Wings** | **1× poly plastic binder cover** or **thin corrugated yard sign** (cut to 2× curved scoops) | $2.00 | Deletes 1.5 hrs of TPU wing prints + super easy to trim on court! |

---

## 2. Amazon Prime 1–2 Day Order — Exact Search Strings — ~\$145–160

### Motors, Wheels & Tilt Servo
| Qty | Exact Amazon Search Term | Est. USD | Pilot #1 Speed Win |
|---:|---|---:|---|
| 2 | **`25GA-370 12V 600 RPM motor 65mm wheel bracket kit`** *(600–1000 RPM, `4 mm` D-shaft)* | $24.00 | **Rubber tires + brass hubs + steel L-brackets included!** Deletes printed wheels & motor mounts! |
| 2 | **`RS-390 12V 10000 RPM DC motor`** *(pair, `Ø2.3 mm` shaft)* | $12.00 | Common kids ride-on motor, next-day Prime |
| 1 | **`JGA25-370 12V 300 RPM gearmotor`** | $11.00 | Pusher sled motor (`4 mm` D-shaft) |
| 1 | **`DS3218 20kg waterproof digital servo`** *(180°, metal gear)* | $12.00 | Exact Rev 7.1 tilt servo |
| 1 | **`M2 RC servo pushrod turnbuckle linkage 60-75mm`** | $7.00 | Twist to exact `66.0 mm` in 10 sec — **zero stiff wire bending!** |

### Zero-Solder Electronics & Battery
| Qty | Exact Amazon Search Term | Est. USD | Pilot #1 Speed Win |
|---:|---|---:|---|
| 1 | **`3S 11.1V 2200mAh LiPo battery XT60`** *(e.g. Zeee / Ovonic)* + **`B3 Pro 3S LiPo balance charger`** | $29.00 | **Next-day Prime!** Exact same `11.1 V` nom / `9.9 V` cutoff as 3S 18650 — zero voltage sag! *(Skip charger if you own one: `-$13`)* |
| 1 | **`XY-160D 7A dual motor driver`** *(Backup: **`Cytron MDD10A`**)* | $10.00 | Built-in screw terminals — zero soldering! *(Flip Motor B leads!)* |
| 1 | **`Cytron MDD3A dual motor driver`** *(Overnight Prime fallback: **`L298N dual H-bridge`**, `$6`, leave ENA/ENB jumpers ON!)* | $11.00 | Screw terminals + **built-in thumb test buttons** — exact same 4 pins (`25/26/27/14`)! |
| 1 | **`DRV8871 motor driver breakout`** *(for sled)* | $5.00 | Only 1 small board (`R_ILIM = 120 kΩ` or stock `30 kΩ` for gentle sled test) |
| 1 | **`ESP32 30-pin DevKit + screw terminal breakout shield`** | $11.00 | **ZERO pin soldering!** Strip wire, tighten screw, done! |
| 2 | **`LM2596` or `Mini560` DC-DC buck converter** *(set 1× to **`6.00 V`** for servo, 1× to **`5.00 V`** for ESP32)* | $7.00 | Screw-terminal versions available on Prime |
| 1 | **`Wago 221-415 5-port lever nut`** (small pack) + **`XT60 pigtail` + `15A inline blade fuse` + `rocker switch`** | $12.00 | **Snaps entire `11.1 V / GND` power bus together in 3 minutes — zero soldering!** |

### Plug-and-Play Sensors & Mechanical Basics *(All Prime!)*
| Qty | Exact Amazon Search Term | Est. USD | Pilot #1 Speed Win |
|---:|---|---:|---|
| 1 | **`FC-51` or `TCRT5000` IR obstacle sensor module 5-pack** | $6.00 | Pre-wired 3-pin modules (`5V / GND / OUT`) — zero bare-LED resistor soldering! |
| 1 | **`3144 Hall effect sensor module`** + **`4x2mm neodymium magnets`** | $7.00 | Pre-wired 3-pin module with built-in pull-up & status LED! |
| 1 | **`25V voltage detection sensor module`** *(5:1 divider)* | $5.00 | Screw-in `Vbat / GND` + plug-in `S` → `GPIO 34` — zero `56k/10k` resistor soldering! |
| 1 | **`KW11-3Z micro limit switch`** *(plus one `10 kΩ` resistor)* | $5.00 | Sled home switch (`GPIO 35`) |
| 1 | **`GT2 6mm open-ended timing belt 2m + 20T 4mm bore pulleys`** | $8.00 | **No hunting for a rare `528 mm` closed loop!** Cut open belt to length & clamp both ends into `pusher_sled`! |
| 1 | **`132-2GT-6 closed loop timing belt` (2-pack) + `16T GT2 pulley` (`2× 2.3mm` or `3mm` + `2× 8mm`)** | $10.00 | Launcher belts *(tip: `2.3 mm` bore pulleys are easiest as `3 mm` bore w/ thin brass shim sleeve or `RS-390` `2.3 mm` press-fit)* |
| 1 | **`608-2RS bearings` (10-pack) + `8mm x 60mm steel dowel pin` (2-pack) + `CY-16A ball transfer`** | $14.00 | Standard skateboard bearings & `CY-16A` caster *(or Home Depot `1"` mini caster `$3`)* |
| 1 | **`M3 & M4 metric bolt assortment` + `M4 knurled thumbscrews (6x)`** + **`Dupont jumper wires`** + **`Velcro + thin adhesive EVA foam strip`** | $12.00 | Bolts brackets cleanly onto deck, locks the `0°..–30°` phone tilt yoke & universal clamp (foam tape = zero-rattle grip on any phone!) |
| *(opt)* | **`Ulanzi ST-06 / metal 1/4-20 tripod phone clamp`** *(optional)* | $8.00 | Skip printing the orange top jaw — bolts right into the built-in center `1/4"-20` hole on `pilot_phone_cage`! |

---

## 3. What You Print on Your X1C for Pilot #1 (~6–6.5 Hours TOTAL, Just 2 Small Plates!)

- **Plate 1 — PETG/ASA (`0.28 mm` Draft, 3 walls, 15% infill, ~5 hrs):**
  - From [`stl_rev7/`](../cad/stl_rev7/): `pocket_rev7_barrel_front`, `pocket_rev7_barrel_rear`, `pocket_rev7_intake_cowl_lower_left/right`, `pocket_rev7_intake_cowl_upper_left/right`, `pocket_rev7_pusher_sled`, `pocket_rev7_sleeve_keeper_ring` (×2), `pocket_rev7_trunnion_cap` (×2)
  - From [`stl_pilot/`](../cad/stl_pilot/): `pilot_trunnion_block` (×2), `pilot_servo_mount` (×1), `pilot_mast_foot_rear` (×2), `pilot_mast_foot_front` (×2), `pilot_tilt_yoke_left` (×1), `pilot_tilt_yoke_right` (×1), `pilot_phone_cage` (×1), `pilot_phone_top_jaw` (×1), `pilot_rear_x_brace` (×1)
- **Plate 2 — Small TPU 90A/95A (`0.28 mm`, external spool, ~1.5 hrs):**
  - From [`stl_rev7/`](../cad/stl_rev7/): `pocket_rev7_spoked_wheel_tpu` (×2) + `pocket_rev7_funnel_tpu` (×1)

**Everything Deferred to Phase 2 (After Pilot #1 Passes on Court!):** Sealed `base_pod` & `pod_lid_u`, folding mast hinges, 3-LED status bar, piezo buzzer, rear Pause button, `5010` fan, clear polycarbonate phone guard, and printed TPU wings.

# OP-COURT POCKET Rev 7.1 — Pre-Print Safe Parts & Shopping List (BOM)

**Build Target:** Option A (`OP-COURT POCKET Rev 7.1`, 3-ball autonomous net ball boy — **ZERO feature loss + Red-Team safety + 12 m court-feedback kit!**)  
**Estimated Total:** **`~$179–183` ALL-IN *INCLUDING* `$6` wall charger, `$5.50` court-feedback kit & `$20–24` filament!** (`$159.00` hardware incl. optional `$3` PC guard; **`~$176–180`** w/o optional guard!)  
**Wrist Control Options:** **`$0`** w/ your **Apple Watch** (native app built, relays through docked iPhone!) — or **`+$12.00`** optional 2-button BLE wrist remote band  
**Optional Stress-Free Phone Setup:** **`~$90`** used iPhone SE (2nd/3rd gen) or Pixel 6a (keeps your personal phone safe in your pocket)

> Every dimension & rating below matches the **23 watertight zero-mirror STLs** in [`../cad/stl_rev7/`](../cad/stl_rev7/), the Rev 7.1 STL + **5 kHz multi-body Newtonian feed verifier**, and the hardened firmware in [`../firmware/src/main.cpp`](../firmware/src/main.cpp).

---

## 1. Motors, Servo & Motor Drivers ($70.50)

| Qty | Part | Exact Spec (Do Not Substitute!) | Est. USD |
|---:|---|---|---:|
| 2 | **Direct-Drive Wheel Gearmotors** | **`JGA25-370 12V 1000 RPM`** brushed metal gearmotor (`Ø25 × 50 mm`, `~88 g`) — mounted **transversely** at `X = +100 mm`, driving `Ø65 × 16 mm` front wheels **directly** (`0` bevel gears, `0` extra drive bearings!) | $18.00 |
| 2 | **Pinch / Toss Motors** | **`RS-390` `12V 9,500–10,500 RPM`** brushed (`Ø27.7 × 46.5 mm`, `R >= 1.4 Ω`, low-KV, inverted inside cowl recess!) | $12.00 |
| 1 | **Sled Feed Gearmotor** | **`JGA25-370 12V 300 RPM`** brushed (`Ø25 × 50 mm`, `88 g`, `-Y` side `@ u=254, Y=-70..-20`, native `12 mm` shaft!) | $10.00 |
| 1 | **Barrel Tilt Servo** | **`DS3218` `180° 20 kg`** waterproof metal-gear digital servo (`40 × 20 × 38.5 mm`, `49.5 mm` pitch) + `14 mm` horn (`20 × 5.01×` = **`100 kg·cm`**, `5.5×` safety margin!) | $10.00 |
| 1 | **Pinch Motor Driver** | **`XY-160D`** dual `7 A` cont / `15 A` peak MOSFET H-bridge (`55 × 55 × 16 mm`, `ENA/ENB` PWM + complementary `IN1/IN2` phase!) | $7.00 |
| 3 | **Drive & Sled Drivers** | **`DRV8871`** single-ch `3.6 A` H-bridge breakout (`24 × 20 × 6 mm`) — **`2×`** drive (`R_ILIM = 29 kΩ` → `2.2 A`) + **`1×`** sled (`R_ILIM = 120 kΩ` → `0.53 A / ~32 N`) | $7.50 |
| 1 | **Servo Buck** | **`6 V 5 A`** DC-DC buck regulator (`<= 33 × 22 × 18 mm`) for `DS3218` | $3.50 |
| 1 | **Logic Buck** | **`5 V 3 A`** mini buck (`22 × 17 × 5 mm`) for `ESP32`, sensors, LED bar, piezo & `5010` fan | $2.50 |

---

## 2. Spot-Welded `3S 18650` `XT60` Pack, Charger & Brain ($41.50)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 1 | **Pre-Welded `3S 18650` `XT60` Pack + `20 A` BMS** | **Spot-welded / soldered `3S 18650` `3000 mAh` high-drain pack** (Molicel `P28A` / Samsung `30Q`, `11.1 V` nom / `33.3 Wh` / **`~4.2 h` runtime**, **`~60 mΩ` total w/ `XT60` + `3S 20 A` BMS!** — *NO coil-spring holder! Zero bounce or melting under `10.6–12.4 A` dual `RS-390` surge!*) | $20.50 |
| 1 | **`3S` Wall Charger *(INCLUDED!)*** | **`12.6 V 2 A`** Li-ion wall charger (`5.5 × 2.1 mm` barrel plug) | $6.00 |
| 1 | **Microcontroller** | **ESP32-WROOM-32 DevKit** (`30`-pin, `51 × 28 mm`) | $4.50 |
| 1 | **Sensors** | `3×` IR break-beam (`u = 248` intake, `u = 298` exit, spare) + `SS41` Hall tach (`GPIO 21`) + `KW11` home switch (`GPIO 35`, `10k` pullup) | $5.00 |
| 1 | **Power Hardware** | `XT60` pigtail, `15 A` mini blade fuse, rocker E-stop switch, `56k/10k` divider, `20/22 AWG` silicone wire | $5.50 |

---

## 3. Hardware-Store Mechanical Kit, Belts, Epoxy-Potted `M8` Nuts & Single Rod ($33.50)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 36 | **Flywheel Weights + Epoxy** | **`M8` DIN 934 / ISO 4032 zinc-plated steel hex nuts** (`~5.2 g` ea — **`18×`/wheel**, `20.5 mm` deep pockets @ `R = 20.5 mm`, **`93.6 g`/wheel, `I_single = 7.00e-5 kg·m²`**) **+ `$1` 5-min epoxy/silicone** (pot & static-balance `< 0.1 g` to eliminate `130 Hz` camera jello!) | $3.00 |
| 1 | **Pinch Timing Belts** | `2×` **`132 mm` `GT2 6 mm`** closed-loop belts (`50.0 mm` CD, `u = 224 → 274`) + `4× 16T GT2` pulleys (`2× Ø2.3 mm` + `2× Ø8 mm`) | $7.00 |
| 1 | **Sled `GT2` Belt & Pulleys** | **`528 mm` `GT2 6 mm`** closed-loop belt (`u = 10..254`, offset `Y = -10.0 mm`) + `2× 20T GT2` pulleys (native `12 mm` shaft on `-Y` side!) | $5.00 |
| 4 | **Pinch Bearings** | **`608-2RS`** (`Ø22 × Ø8 × 7 mm`) — **4 drive bevel bearings DELETED!** | $3.50 |
| 1 | **Sealed Steel Rear Caster** | **`CY-16A` `Ø16 mm` steel ball-transfer unit** (`Ø24 × 16 mm`, `38 mm` `M3` thru-bolts — **zero PETG grit drag!**) | $3.00 |
| 1 | **Single Fiberglass Rod** | **ONE `Ø6 mm × 1.2 m`** hardware-store fiberglass rod (`306` spine + `2× 185` rear + `2× 121` front = **`918 mm` total!** X-brace & `99.15 mm` lock-stays are 3D-printed!) | $4.00 |
| 1 | **Tilt Pushrod** | **`Ø2 mm` steel music wire** bent Z-bend (`66.0 mm` exact c-to-c!) | $1.00 |
| 1 | **Fastener & Insert Kit** | `M3×5×4.6 mm` brass heat-set inserts, `M3×10/12/18`, `M3×42` wing bolts + PTFE washers, `M2.5×8`, `M2×8`, `Ø8 mm` D-flat pinch shafts (`60 mm`) | $7.00 |

---

## 4. Phone Cooling Fan, 12 m Court-Feedback Kit & Optional Guard ($13.50)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 1 | **Dead-Center Phone Fan** | **`5010` (`50 × 50 × 10 mm`) `5 V` silent brushless fan** — drops into bare `phone_z14_fan_ring` (`+56%` airflow area, shared w/ older brother `Rev Z14d`!) | $5.00 |
| 1 | **12 m 3-LED Status Bar + MOSFET** | **Plain `5 V` bright 3-LED strip** (`~45 × 10 mm`, non-addressable — driven via tiny logic MOSFET on **`GPIO 5`**) — zip-ties to front ledge on `phone_z14_sun_brim` facing court | $3.00 |
| 1 | **`85 dB` Active Piezo Buzzer** | **`5 V` `Ø12 × 9.5 mm` active piezo buzzer** (**`GPIO 15`**) — mounts under `pod_lid_u` rear acoustic grille (`X = -103.5, Y = -30.0`) | $1.50 |
| 1 | **Chassis `PAUSE / CLEAR JAM` Button** | **`12 mm` waterproof momentary push-button** + `10 kΩ` pull-up (**`GPIO 36 / VP`**, active-LOW) — mounts in `pod_lid_u` rear-left hole (`X = -103.5, Y = -74.0`) | $1.00 |
| 1 | **Optional Clear `3 mm` PC Sheet** | **`158 × 78 × 3.0 mm` clear polycarbonate** — slides into snap-on **`phone_z14_pc_guard`** during live rallies *(skip if using Net-Post Safe Park or `$90` used phone!)* | $3.00 |

*Optional Non-Watch Remote:* **`+$12.00`** 2-button BLE wrist band (skip if using the built-in `$0` Apple Watch companion app!).

---

## 5. 3D Printing Filament ($20–24 across 6–7 X1C Plates, 23 STL Files / 31 Printed Pieces)

- **Matte Chalk-White PETG / ASA** — `barrel_front`, `barrel_rear`, `intake_cowl_lower_left/right`, `intake_cowl_upper_left/right`, `phone_z14_skeleton_frame`, `phone_z14_sun_brim`, `phone_z14_fan_ring`, **`phone_z14_pc_guard` (optional)**
- **Matte Charcoal PETG / ASA** — `base_pod` (`240 × 192 mm`), `pod_lid_u`, `trunnion_cap` (`×2`), `sleeve_keeper_ring` (`×2`), `pusher_sled`, `phone_z14_mast_adapter`, `x_brace_printed` (`×2`), `lock_stay_printed` (`×2`)
- **Safety-Orange & Black TPU 90A/95A** *(external spool — never AMS!)* — `spoked_wheel_tpu` (`×2`, 18× `M8` hex pockets!), `drive_wheel` (`×2`, `Ø4.2` D-flat direct-drive!), `funnel_tpu`, `wing_link1_tpu` (`×2`), `wing_link2_tpu` (`×2`)

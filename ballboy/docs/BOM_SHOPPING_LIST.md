# OP-COURT POCKET Rev 6.5 — Parts & Shopping List (BOM)

**Build Target:** Option A (`OP-COURT POCKET Rev 6.5`, 3-ball autonomous net ball boy — smartphone brain, **motorized `GT2` indexed pusher sled**, 1-bounce baseline toss + close roll)  
**Estimated Total:** **`~$320–324` parts** *(exact itemized sum across Sections 1–5; `+$18` charger; `+$35–55` typical ship/tax)*  
**Optional Stress-Free Phone Setup:** **`~$90`** used iPhone SE (2nd/3rd gen) or Pixel 6a (keeps your personal phone safe in your pocket)

> Every dimension & rating below matches the **19 watertight zero-mirror STLs** in [`../cad/stl_rev6/`](../cad/stl_rev6/), the Rev 6.5 STL + **5 kHz multi-body Newtonian feed verifier**, and the hardened firmware in [`../firmware/src/main.cpp`](../firmware/src/main.cpp).

---

## 1. Motors, Servos & Motor Drivers ($133)

| Qty | Part | Exact Spec (Do Not Substitute!) | Est. USD |
|---:|---|---|---:|
| 2 | **Pinch / Launcher Motors** | **Low-KV `RS-390 12V` brushed DC (`9,500–10,500 RPM` no-load, `R >= 1.4 Ω`!)** — measure resistance w/ multimeter before wiring! (`Ø27.7 × 46.5 mm` can, `Ø2.3 mm` shaft w/ ground flat) | $16 |
| 2 | **Drive Gearmotors** | `JGA25-370 12V 1000 RPM` brushed DC gearmotor (`Ø25 × 50 mm` body, `Ø4 mm` D-shaft) | $24 |
| 1 | **Pinch Motor Driver** | **Cytron MDD10A** dual-channel `10 A` (`5–30 V`, Sign-Magnitude `PWM + DIR`, `84.5 × 62 × 20 mm`) — 1 `RS-390`/ch | $28 |
| 1 | **Drive Motor Driver** | **Cytron MDD3A** dual-channel `3 A` (`4–16 V`, `48.3 × 43.2 × 13 mm`) — upright in right cheek | $12 |
| 1 | **Barrel Tilt Servo** | **DS3235 180° 35 kg** waterproof metal-gear digital servo (`40 × 20 × 38.5 mm`, `49.5 mm` tab pitch) + `14 mm` `25T` aluminum horn (powered by **dedicated `6.5 V 5 A` buck** → `~31 kg·cm × 5.01×` = **`155 kg·cm`**!) | $24 |
| 1 | **Sled Feed Gearmotor** | **`JGA25-370 12V 300 RPM`** brushed metal gearmotor (`Ø25 × 50 mm`, `88 g`, transverse on **`-Y` side `@ u=254, Y=-70..-20`**, native `12 mm` shaft!) — drives `20T GT2` belt (`33.8 N` rated, `0.20 m/s`!) | $12 |
| 1 | **Sled Motor Driver** | **DRV8871** single-ch `3.6 A` H-bridge breakout (`24 × 20 × 6 mm`, **`R_ILIM = 120 kΩ` → `0.53 A` / `~32 N` backstop + `1900 ms` FW stall cutoff**, `GPIO 18/4`, active dynamic brake!) | $3 |
| 1 | **Dedicated Servo Buck** | **`6.5 V 5 A` DC-DC buck regulator** (`<= 33 × 22 × 18 mm`) for `DS3235` — zero ESP32 brownout! | $8 |
| 1 | **Logic Buck** | `5 V 3 A` synchronous buck (`<= 33 × 22 × 18 mm`) for ESP32, sensors, & `4010` fan | $6 |

---

## 2. Brain, Sensors & Power ($70)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 1 | **Controller Board** | **ESP32-WROOM-32 DevKit** (`30-pin` or `38-pin` USB-C, `<= 51 × 28 mm`) | $8 |
| 1 | **Battery Pack + BMS** | **4S 12.8 V 3000–3200 mAh LiFePO4** built as two `2S` saddle sticks (`4× 26650`, `70 × 28.5 × 53 mm`/side) + **`4S 20 A` LiFePO4 BMS** (`<= 70 × 36 × 7.5 mm`, fits dedicated right-cheek outer slot!) | $34 |
| 1 | **Flywheel Tach Sensor** | **`SS41` / `A3144`** Hall sensor (`GPIO 21`, `2-PPR` closed-loop PI) + `2× Ø3×2 mm` magnets *(optional 2nd sensor pocket molded on right cowl for future dual-tach)* | $5 |
| 2 | **Ball Sensors (Intake + Exit)** | `IR break-beam` (`5 mm` LED/RX pairs, fit molded `Ø5.2 mm` bores at `u = 248 / 298 mm`) | $6 |
| 1 | **Pocket Remote Clicker** | Bluetooth media/shutter button (pairs directly to docked phone) | $7 |
| 1 | **Switch, Fuse, Fan MOSFET & Wire** | `15 A` mini rocker, `XT60`, `20 A` inline blade fuse, logic-level `N-MOSFET` (`IRLZ44N` + `1N5819` flyback + `220 Ω` gate resistor for `GPIO 23` fan!), `100 nF` RC cap on `GPIO 34`, `56k/10k` `1%` divider, `14 AWG` + `22 AWG` silicone wire | $10 |

*(Separate shop item: **`4S 14.6 V 2 A` LiFePO4 smart charger** with `XT60` adapter — `~$18`.)*

---

## 3. Mechanical Hardware, `GT2` Sled Drive, Steel Sleeves, Belts & Carbon ($80)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 2 | **Flywheel Steel Rim Sleeves** | **Steel tube rings `OD 52 × ID 40 × 10 mm`** (`68.1 g` each, press-fit into `spoked_wheel_tpu` + **locked captive by `sleeve_keeper_ring` at solid `R = 16 mm` bolt circle!**) | $10 |
| 1 | **Motorized Sled `GT2` Drive + Home Switch** | **`528 mm` `GT2 6 mm` closed-loop belt** (`u=10..254`, `244 mm` CD, offset `Y = -10.0 mm`!) + **`2× 20T GT2` pulleys** (native `12 mm` shaft on **`-Y` side!**) + **`KW11` micro switch** (`GPIO 35`, `10k` pullup @ `u=18`) | $7 |
| 2 | **Pinch Timing Belts & Pulleys** | **Parallel-axis `GT2 6 mm` `132 mm` closed-loop belt** (`50.0 mm` CD, `u = 224 → 274 mm`, above upper deck `lx = -25..-31`!) + `4× 16T GT2` aluminum pulleys (`2× Ø2.3 mm` w/ flat + `2× Ø8 mm`) | $9 |
| 2 | **Drive Bevel Gear Pairs** | **`1:1` Module 1 (`M1`) `15T` steel bevel gears** (`PD 15 mm, OD 16.5 mm`, `Ø4 mm → Ø8 mm`, fits `20.0 mm` bevel chamber!) | $14 |
| 8 | **Bearings** | **`608-2RS` bearings** (`Ø22 × Ø8 × 7 mm`) — **`4` dual-straddled** for front drive axles + `4` for pinch shafts (`31 mm` well)! | $8 |
| 1 | **Rear Ball Caster** | **`CY-16A` `Ø16 mm` steel ball-transfer** (`Ø24 × 16 mm` body, `38 mm` bolt pitch, `Ø4.0 mm` heat-set bores!) | $4 |
| 1 | **Carbon Fiber Rods** | **`Ø6 mm` pultruded rod** (`1× 306 mm` exposed spine + `2× 185 mm` rear + `2× 121 mm` front) + **`Ø4.5 mm` rod** (`2× 179 mm` `70%` X-brace + `~141 mm` arched portal) + **`Ø5 mm` rod** (`2× 103 mm` twin rear lock-stays!) | $14 |
| 1 | **Tilt Pushrod** | `M3` threaded steel linkage + `2×` ball-joint clevis ends, set to **`66.0 mm`** exact center-to-center! | $4 |
| 1 | **Fastener & Insert Kit** | **`M3×5×4.6 mm` brass heat-set inserts** (`~30 pcs`), `M3×10/12/18`, **`M3×42` wing locknut bolts + PTFE washers**, `M2.5×8` (`RS-390` mount + `2 mm` aluminum spacer plate), `Ø8 mm` E-clips, `Ø8 mm` D-flat steel stub axles | $10 |

---

## 4. Frameless `4.0 mm` Polycarbonate Phone Shield & Side-Blown Cooling ($17)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 1 | **Clear Polycarbonate Sheet** | **`4.0 mm` (`~5/32"`) clear polycarbonate (Lexan)** cut to ONE **`174 × 88 mm`** rectangle — clamped all 4 sides in bolted `phone_shield_frame_rev6` (**ZERO center rib!**, `10 mm` air gap, `w_max = 1.97 mm`, `32.7 MPa` @ `67 mph`!) | $12 |
| 1 | **Phone Cooling Fan** | **`4010` (`40 × 40 × 10 mm`) `5 V` fan** — bolts flush onto `phone_cradle_rev6` right-rail heat-set bosses (`Y = -97.25..-111.25 mm`, **0% touchscreen, camera, or airflow blockage!**) | $5 |

---

## 5. 3D Printing Filament ($20–24 across 3 X1C Plates, 19 Zero-Mirror STLs)

- **Matte Chalk-White PETG / ASA** — `barrel_front`, `barrel_rear`, `intake_cowl_lower_left/right`, `intake_cowl_upper_left/right`, `phone_shield_frame_rev6`
- **Matte Charcoal PETG / ASA** — `base_pod`, `pod_lid_u`, `trunnion_cap` (`×2`), `sleeve_keeper_ring` (`×2`), `pusher_sled`, `phone_cradle_rev6`, `side_fan_duct_4010`
- **Safety-Orange & Black TPU 90A/95A** *(external spool — never AMS!)* — `spoked_wheel_tpu` (`×2`), `drive_wheel` (`×2`), `funnel_tpu`, `wing_link1_tpu` (`×2`), `wing_link2_tpu` (`×2`)

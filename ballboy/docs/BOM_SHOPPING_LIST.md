# OP-COURT POCKET Rev 5 — Parts & Shopping List (BOM)

**Build Target:** Option A (`OP-COURT POCKET Rev 5`, 3-ball autonomous net ball boy)  
**Estimated Total:** **`~$235–260` parts** (**`~$275–305` landed** with typical shipping/tax) + **`~$18`** charger  
**Optional Stress-Free Phone Setup:** **`~$90`** used iPhone SE (2nd/3rd gen) or Pixel 6a + **`~$10`** clear `3 mm` polycarbonate sheet (keeps your personal phone safe in your pocket)

> Every dimension below is matched directly to the 15 verified STLs in [`../cad/stl_rev5/`](../cad/stl_rev5/) and the verified firmware in [`../firmware/src/main.cpp`](../firmware/src/main.cpp).

---

## 1. Motors, Servos & Motor Drivers (~$108–120)

| Qty | Part | Exact Spec (Do Not Substitute Dimensions) | Est. USD |
|---:|---|---|---:|
| 2 | **Pinch / Launcher Motors** | `RS-390 12V` brushed DC motor, `~15,000–20,000 RPM` no-load, `Ø27.7 × 46.5 mm` can, `Ø2.3 mm` shaft, `2× M2.5` front mount holes (`16 mm` spacing) | $14 |
| 2 | **Drive Gearmotors** | `JGA25-370 12V 1000 RPM` brushed DC gearmotor (`Ø25 mm` gearbox, `Ø4 mm` D-shaft) | $24 |
| 1 | **Pinch Motor Driver** | **Cytron MDD10A** dual-channel `10 A` (`5–30 V`, Sign-Magnitude `PWM + DIR`, `84.5 × 56 × 20 mm`) — 1 `RS-390` per channel | $28 |
| 1 | **Drive Motor Driver** | **Cytron MDD3A** dual-channel `3 A` (`4–16 V`, `35 × 13 × 55 mm`) — fits upright in right cheek | $12 |
| 1 | **Barrel Tilt Servo** | **DS3235 180° 35 kg** waterproof metal-gear digital servo (`40 × 20 × 38.5 mm`) + `25T` aluminum servo horn | $24 |
| 1 | **1-Ball Gate Servo** | **MG90S** metal-gear micro servo (`22.8 × 12.2 × 28.5 mm`) | $5 |

---

## 2. Brain, Sensors & Power (~$68–76)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 1 | **Controller Board** | **ESP32-WROOM-32 DevKit** (`30-pin` or `38-pin` USB-C, `<= 51 × 28 mm`) | $8 |
| 1 | **Battery Pack** | **4S 12.8 V 3000–3200 mAh LiFePO4** built as two `2S` side sticks (`4× 26650` cells + `4S 20 A` LiFePO4 BMS + `XT60` plug) — fits left & right `2S` saddle cheeks (`70 × 29 mm` each) | $34 |
| 1 | **5 V Regulator** | `5 V 3 A` (or `5 A`) synchronous buck converter (`<= 36 × 20 mm`) for ESP32 & servos | $6 |
| 2 | **Flywheel Tach Sensors** | `SS41` / `A3144` digital Hall sensors + `4×` `Ø3 × 2 mm` neodymium magnets (`2` per wheel for `2-PPR` RPM lock) | $5 |
| 2 | **Ball Sensors (Intake + Exit)** | `IR break-beam` or compact `TCRT5000` / `E18` reflective optical modules (`3.3 V / 5 V` logic) | $6 |
| 1 | **Pocket Remote Clicker** | Any cheap Bluetooth media/shutter button (pairs directly to the docked phone) | $7 |
| 1 | **Power Switch, Fuse & Wire** | `15 A` mini rocker switch (`15 × 21 mm`), `XT60` panel connector, `20 A` inline blade fuse, `14 AWG` silicone wire (power), `22 AWG` jumper wire, `56 kΩ` + `10 kΩ` `1%` resistors (battery voltage divider) | $8 |

*(Separate shop item: **`4S 14.6 V 2 A` LiFePO4 smart charger** with `XT60` adapter — `~$18`.)*

---

## 3. Mechanical Hardware, Steel Rim Weights & Carbon Rods (~$42–50)

| Qty | Part | Exact Spec | Est. USD |
|---:|---|---|---:|
| 2 | **Flywheel Steel Rim Sleeves** | **Steel tube rings `OD 52 mm × ID 40 mm × 10 mm` wide** (`~68 g` each, press-fit upward into `spoked_wheel_tpu` — critical for `11 m` toss without motor bog!) | $10 |
| 2 | **Bevel Gear Pairs** | **`1:1` Module 1 (`M1`) steel bevel gears** (`15T` or `16T`, `Ø4 mm` motor bore → `Ø8 mm` wheel stub-axle bore, `2` sets = `4` gears) | $14 |
| 6 | **Bearings** | **`608-2RS` skateboard bearings** (`Ø22 × Ø8 × 7 mm`) — `2` for front drive wheels, `4` for pinch wheel shafts | $6 |
| 2 | **Motor Couplers** | **`2.3 mm → 8 mm` brass shaft couplers** (`20 mm` max length, fits open shroud coupler window) | $5 |
| 2 | **Pinch Shafts & Drive Stubs** | `Ø8 mm` steel rod cut to length (pinch shafts + front wheel stub axles) | $5 |
| 1 | **Rear Ball Caster** | **`Ø16 mm` steel ball-transfer unit** (`CY-16A` / `2-bolt` flange, fits sealed rear cupola) | $4 |
| 1 | **Carbon Fiber Rods** | **`Ø6 mm` pultruded carbon rod** (`1 m` length cut to: `1× 292 mm` barrel spine + `2× 232 mm` rear arch legs + `2× 182 mm` front arch legs — total `1.12 m`, order `2× 1 m` rods for spare) | $10 |
| 1 | **Tilt Pushrod** | `M3` threaded steel linkage + `2×` ball-joint clevis ends, set to **`54.76 mm`** center-to-center | $4 |
| 1 | **Fastener Kit** | `M3` brass heat-set inserts (`M3×5×4.6 mm`, `~20 pcs`), `M3` socket-head bolts (`M3×10`, `M3×12`, `M3×18`, `M3×36` w/ locknuts for wings), `M2.5×6` screws (`4×` for `RS-390` flange) | $8 |

---

## 4. 3D Printing Filament (~$18–24 consumed across 3 plates)

- **Matte Chalk-White PETG or ASA** (`~350 g`) — Plate 1 (barrel halves, pinch shrouds, phone clamp)
- **Matte Charcoal PETG or ASA** (`~380 g`) — Plate 2 (base pod, lid, trunnion caps, pusher sled, gate arm)
- **Safety-Orange + Black TPU 90A/95A** (`~220 g`) — Plate 3 (pinch wheels, drive wheels, funnel, 2-link compliant wings — feed from external spool, never AMS)

See [`../cad/README_PRINTING.md`](../cad/README_PRINTING.md) for the exact 3-plate Bambu Lab X1 Carbon slicing layout and step-by-step assembly order.

---

## 5. Snap-On Phone Shield & Sun-Cooling Kit (~$15, Optional — Recommended!)

| Qty | Part | Exact Spec (Matches `phone_shield_bezel.stl` & `fan_clip_4010.stl`) | Est. USD |
|---:|---|---|---:|
| 1 | **Clear Polycarbonate Sheet** | **`3.0 mm` (`1/8"`) clear polycarbonate (Lexan)** cut to ONE flat **`162 × 82 mm`** rectangle (score-and-snap from an `8×10"` sheet; **never acrylic** — acrylic shatters!) | $10 |
| 1 | **Phone Cooling Fan** | **`4010` (`40 × 40 × 10 mm`) `5 V` brushless axial fan** (`2-pin` JST, `~6.5 CFM`) + `4× M3×14` screws — wires to the `5 V` buck & clicks into `fan_clip_4010` | $5 |

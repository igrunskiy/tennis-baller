# TennisBot v5.1 (`Rev Z16`) — Audited Prototype #1 Shopping List (BOM)

**Estimated DIY Total:** **~$485** (range **$455–$535**, assuming your own iPhone + Bambu Lab X1 Carbon / 3D printer; **all 20 STLs verified `<= 245 mm`, `zmin = 0.00`, zero supports**).

---

## 1. Silent Drive & Mobility (~$185–$220)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| Gearless BLDC Hub Wheels | Ø115 mm (4.5") w/ built-in Hall sensors, 10 mm D-axle | 2 | $75–$90 | Whisper-quiet 42–45 dB cruising, tucked inside `|Y|=180` deck |
| Dual Mini VESC Controller | Makerbase DualFOC or Flipsky Mini Dual (UART 250 Hz) | 1 | $95–$115 | Silent FOC drive + 90-CPR tach (set battery limit `<= 8 A/side` in VESC Tool!) |
| Front Swivel Casters | **1.5" (Ø38 mm)** soft-rubber/TPR swivel (`50–53 mm` OAH) | 2 | $12–$16 | Rated for `<= 5 mm` hard-court cracks & twigs; sits under 45° self-supporting beveled domes |

## 2. Ball Pickup, Belt & Basket (~$85–$105)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| Amazon Tourna Ballport 80 | 13" × 9" × 12" matte-black basket w/ **stock U-wire legs** | 1 | $39 | Keeps waist-high `29.5"` standing feeding hopper mode + zero front knuckle pinch |
| Steel-Gear Roller Motor | **JGB37-520 / 37D** 12V 380 RPM brushed (`1.5–2.2 N·m` stall) | 1 | $14–$18 | Bare mount on 15 mm standoffs (clears GT2 pulley, handles 2 wet balls, 100% DRV8871 reverse-safe) |
| Intake Motor Driver | DRV8871 H-bridge breakout (`R_ILIM = 18–20 kΩ` → `3.2 A` limit) | 1 | $6–$8 | Instant reverse unjam on ball stall |
| Soft-Foam Pinch Belt + GT2 | 40 mm 20A foam belt (`R=16 mm` outer) + GT2 belts/pulleys/608ZZ/½" hex shaft/rubber flaps | 1 set | $26–$40 | Single-motor rigid 2-stage jackshaft (0 belts cross fold hinge) |

## 3. Battery, Safe High-Current E-Stop & Smart Phone Charging (~$65–$85)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| 4S LiFePO4 Battery + Charger | 12.8V 6Ah w/ `>= 20 A` BMS (150×65×94 mm, ~800 g) | 1 | $35–$50 | Safe in 140°F summer car trunk, 2,000+ cycles, 90–120 min runtime |
| Safe E-Stop + Heavy Bus | **`12–14 AWG`** silicone wire + **`20 A`** ATO blade fuse + **30–40 A DC automotive relay/MOSFET** triggered by 16 mm red mushroom E-stop | 1 set | $15–$18 | **P0 Safety Fix:** prevents 16 mm E-stop contact arc-welding & matches wire ampacity to fuse! |
| Dual 5V Bucks (Split Fan & USB-C) | (A) Always-on 5V 2A logic buck (ESP32 + `5010` fan); (B) 5V 3A USB-C buck w/ **`EN` pin → ESP32 `GPIO 27`** + right-angle USB-C cable | 2 | $14–$17 | **P0 Thermal Fix:** pausing USB-C charging `> 35%` in hot sun **keeps the `5010` fan running at 100%**! |

## 4. Lean 4-Sensor Stack, Brain & Phone Cooling (~$35–$48)
*(Cut 2× sun-blind VL53L1X lasers + 2× rain-exposed AS5600/PCA9546A wing pods = -$25+, -42 g, 0 external I2C wires!)*

| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| ESP32 DevKit + BNO085 IMU | ESP32-WROOM-32 + BNO085 9-DoF IMU (sealed inside E-box) | 1 set | $20–$26 | BLE telemetry + heading lock |
| Front 24 GHz mmWave Radar | HLK-LD2410C (`UART1 GPIO 25/26`, sun-proof) | 1 | $6–$8 | Detects players, legs & net posts in bright sun |
| Wing Contact Microswitches | KW11-3Z roller lever switches (inboard, weather-protected) | 2 | $2–$4 | Instant wall/fence contact trigger |
| Silent 50 mm Phone Fan | **50×50×10 mm (`5010`)** 5V quiet brushless fan (on always-on logic buck!) | 1 | $7–$10 | Centered 5 mm off iPhone back glass behind 2.4 mm ball-resistant cross-grille |

## 5. Deck, 3D Printing & Hardware (~$68–$92)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| 3 mm Dibond Base Deck | Aluminum-PE composite sheet (smooth rounded center bays + Velcro strap slots) | 1 | $20–$30 | Wipe-clean, rigid, light |
| Outdoor ASA + 95A TPU Filament | ~1.15 kg total (white ASA, charcoal ASA, orange 95A TPU via external spool) | 1.15 kg | $28–$35 | **20/20 STLs `<= 245 mm` Bambu X1C**, `zmin = 0.00`, zero supports (`cad/stl_v10_v51/`) |
| Hardware & Ergonomics | DIN 7991 M3 flush countersunk screws + M3 brass heat-set inserts, M4 knurled thumbscrews, captive M5 spring-pins, M5 bronze hinge bushings, 2× Ø5 mm fiberglass rods, padded Velcro carry strap, silicone phone tether | 1 set | $20–$27 | Zero screw protrusion into OLED glass, zero loose parts to drop in court grass |

---

## 3 One-Day Bench Tests Before Buying the Full List
1. **Chute Jig Test:** Feed 2 fresh/wet balls back-to-back up the `58–60 mm` pinch chute with the `JGB37-520` (`3.2 A` DRV8871 limit).
2. **95°F Heat-Lamp Phone Test:** Run CoreML + dimmed/black OLED overlay + `5010` fan (always-on buck) for 30 min under a 95°F heat lamp with USB-C charging gated **OFF**.
3. **Crack & Fence Drag Test:** Roll `1.5"` casters over `5 mm` court cracks and drag the `78 mm` tapered wing nose along a `2"` chain-link fence at `15°–90°`.

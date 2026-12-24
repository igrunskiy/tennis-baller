# TennisBot v5.1 (`Rev Z15`) — Prototype #1 Shopping List (BOM)

**Estimated DIY Total:** **~$470** (range **$440–$520**, assuming your own iPhone + access to a 3D printer; down ~$25+ after cutting sun-blind/rain-exposed sensors in `Rev Z15`).

---

## 1. Silent Drive & Mobility (~$185–$220)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| Gearless BLDC Hub Wheels | Ø115 mm (4.5") w/ built-in Hall sensors, 10 mm D-axle | 2 | $75–$90 | Whisper-quiet 42–45 dB cruising, tucked inside `|Y|=180` deck |
| Dual Mini VESC Controller | Makerbase DualFOC or Flipsky Mini Dual (UART 250 Hz) | 1 | $95–$115 | Silent FOC drive + 90-CPR tachometer (already coded in FW) |
| Front Swivel Casters | **1.5" (Ø38 mm)** soft-rubber/TPR swivel, 54 mm stack | 2 | $12–$16 | Proven to climb 8–10 mm court cracks & twigs under beveled domes |

## 2. Ball Pickup, Belt & Basket (~$80–$100)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| Amazon Tourna Ballport 80 | 13" × 9" × 12" matte-black basket | 1 | $39 | Swap 69 cm goalposts for rim-level padded loops (`-0.5 kg`, 0 net snag) |
| Reversible Roller Gearmotor | **25GA-370** 12V 380 RPM brushed (Ø25×54 mm, ~95 g) | 1 | $12–$15 | 100% safe with `DRV8871` H-bridge reverse unjamming (bench-test wet balls first!) |
| Intake Motor Driver | DRV8871 H-bridge breakout (20 kHz PWM, reversible) | 1 | $6–$8 | Instant reverse unjam on ball stall |
| Soft-Foam Pinch Belt + GT2 | 40 mm 20A foam belt + GT2 belts/pulleys/608 bearings/Ø8 shafts/rubber flaps | 1 set | $25–$38 | Single-motor rigid 2-stage jackshaft (0 belts cross fold hinge) |

## 3. Battery, Smart Phone Charging & Safety (~$55–$75)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| 4S LiFePO4 Battery + Charger | 12.8V 6Ah w/ ≥20A BMS (150×65×94 mm, ~800 g) | 1 | $35–$50 | Safe in 140°F summer car trunk, 2,000+ cycles, 90–120 min runtime |
| Smart 5V 3A USB-C Buck | 12V→5V 3A step-down **with `EN` pin** + right-angle USB-C cable | 1 | $10–$12 | ESP32 switches charging **OFF >35% battery** in hot sun (`-35–40%` phone heat!) |
| E-Stop + Blade Fuse + Wiring | Red 16 mm mushroom E-stop + 25A fuse + XT60 + 16 AWG silicone wire | 1 set | $10–$13 | Hard power cut on electronics box lid |

## 4. Lean 4-Sensor Stack, Brain & Phone Cooling (~$35–$48)
*(Cut 2× sun-blind VL53L1X lasers + 2× rain-exposed AS5600/PCA9546A wing pods = -$25+, -42 g, 0 external I2C wires!)*

| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| ESP32 DevKit + BNO085 IMU | ESP32-WROOM-32 + BNO085 9-DoF IMU (sealed inside E-box) | 1 set | $20–$26 | BLE telemetry + heading lock |
| Front 24 GHz mmWave Radar | HLK-LD2410C (`UART1 GPIO 25/26`, sun-proof) | 1 | $6–$8 | Detects players, legs & net posts in bright sun |
| Wing Contact Microswitches | KW11-3Z roller lever switches (inboard, weather-protected) | 2 | $2–$4 | Instant wall/fence contact trigger |
| Silent 50 mm Phone Fan | **50×50×10 mm (`5010`)** 5V quiet brushless fan | 1 | $7–$10 | Centered 5 mm off iPhone back glass (+56% airflow area) |

## 5. Deck, 3D Printing & Hardware (~$65–$90)
| Part | Spec | Qty | Est. USD | Notes |
| :--- | :--- | :---: | :---: | :--- |
| 3 mm Dibond Base Deck | Aluminum-PE composite sheet (smooth rounded center cutouts) | 1 | $20–$30 | Wipe-clean, rigid, light |
| Outdoor ASA + 95A TPU Filament | ~1.1 kg total (white ASA, charcoal ASA, orange 95A TPU) | 1.1 kg | $28–$35 | 21 flat-on-bed support-free STLs (`cad/stl_v10_v51/`) |
| Captive Hardware & Ergonomics | Captive M5 spring-pins, M5 bronze hinge bushings, 2× Ø5 mm fiberglass rods, padded Velcro carry strap, silicone phone tether | 1 set | $18–$25 | Zero loose parts to drop in court grass, `<45 s` pack-down |

---

## 3 One-Day Bench Tests Before Buying the Full List
1. **Chute Jig Test:** Feed 2 wet/dusty balls back-to-back up the 58 mm pinch chute with the `25GA-370` (if it stalls, step up to a `37D` brushed gearmotor).
2. **95°F Heat-Lamp Phone Test:** Run CoreML + full brightness + `5010` fan for 30 min under a 95°F heat lamp with USB-C charging **OFF vs ON**.
3. **Crack & Fence Drag Test:** Roll `1.5"` casters over `8 mm` cracks/twigs and drag the `78 mm` tapered wing nose along a `2"` chain-link fence at `15°–90°`.

# TennisBot V8.2 Low-Profile — Complete BOM & Shopping List

> **Aligned with:** `cad/v8_belt_assembly.scad` (V8.2 Low-Profile `42°` ramp, `500-2GT-10` belts, `50T` pulleys), `firmware/src/main.cpp` (Iteration 12 ESP32 Core 3.x + R11 electrical fixes), and `protocol/tennisbot_spec.json`.
>
> **Total DIY Cost:** **~$125–$165** (all-fast US shipping) or **~$95–$115** (hybrid AliExpress Choice + local battery) — comfortably under the **$200** target!
>
> **Order Strategy:** Buy **Phase 1 (~$21)** + filament first so you can print and pass the 50-ball pickup test on your **Bambu Lab X1 Carbon** before ordering the Phase 2 drive & battery parts.

---

## 1. Filament for Bambu Lab X1 Carbon (~$45–$60 if buying fresh spools)

| Item | Qty | Material / Color | Why | Direct Order Links |
| :--- | :---: | :--- | :--- | :--- |
| **Structural Filament** | 1–2 kg | **PETG HF** (Charcoal/Black + White for phone shade) *or* **ASA** (if stored in hot summer car trunk >55°C) | Zero-support chassis, slotted ramp, cheeks, pulleys, lift-out basket, screen shade | [Bambu Lab PETG HF](https://us.store.bambulab.com/products/petg-hf) · [Amazon PETG Search](https://www.amazon.com/s?k=PETG+1.75mm+filament+1kg) |
| **Flexible Filament** | 1× (250g–1kg) | **TPU 95A** (or **TPU 95A HF**, Optic Lime/Black) — **rear external spool ONLY, NOT AMS!** | 5× belt flaps + 2× asymmetric singulator funnel wings | [Bambu Lab TPU 95A HF](https://us.store.bambulab.com/products/tpu-95a-hf) · [MatterHackers TPU 95A HF](https://www.matterhackers.com/store/l/bambu-lab-tpu-hf-filament-175mm-1kg/sk/MRXC3F21) · [Amazon TPU 95A Search](https://www.amazon.com/s?k=TPU+95A+1.75mm+filament) |

---

## 2. Phase 1 — Belt Intake Bench Rig (~$21–$30 · Order First!)

| Item | Qty | Exact Spec (Must Match V8.2 CAD!) | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Timing Belts** | 2× | **`500-2GT-10`** closed-loop rubber fiberglass belt (`500 mm` pitch length, `250` teeth, `10 mm` wide — `250 ÷ 5 = 50T` exact!) | $5–$8 | [Amazon `500-2GT-10` Search](https://www.amazon.com/s?k=500-2GT+10mm+closed+loop+timing+belt) · [AliExpress `500-2GT-10` Search](https://www.aliexpress.com/w/wholesale-500-2GT-10mm-timing-belt.html) |
| **Belt Drive Motor** | 1× | **`JGA25-370` 12V 150 RPM** (130–170 RPM OK), metal gears, `4 mm` D-shaft | $6–$10 | [Amazon `JGA25-370 12V 150RPM` Search](https://www.amazon.com/s?k=JGA25-370+12V+150RPM+gear+motor) · [AliExpress Search](https://www.aliexpress.com/w/wholesale-JGA25-370-12V-150RPM.html) |
| **Shaft Coupler** | 1× | **`4 mm → 8 mm`** rigid aluminum set-screw shaft coupler (`L25 × D14 mm`) | $2–$5 | [eBay MECCANIXITY 4→8mm](https://www.ebay.com/itm/366379541796) · [Amazon `4mm to 8mm` Coupler Search](https://www.amazon.com/s?k=4mm+to+8mm+rigid+shaft+coupler+aluminum) |
| **Bearings** | 4× *(buy 10-pk)* | **`608ZZ`** shielded ball bearings (`8 × 22 × 7 mm`) | $4–$6 | [VXB Bearings `608ZZ`](https://vxb.com/products/100-pack-608zz-ball-bearings-8mm-by-22mm-by-7mm-sh) · [Amazon `608ZZ` 10-Pack Search](https://www.amazon.com/s?k=608ZZ+bearings+10+pack) |
| **Steel Shafts** | 2× | **`Ø 8 mm × 120 mm`** (or 150 mm cut down) smooth steel linear rod | $4–$6 | [Amazon `8mm x 120mm` Linear Rod Search](https://www.amazon.com/s?k=8mm+x+120mm+linear+motion+rod+steel) · Local hardware store |
| **Fasteners** | 1 kit | **M3** (`M3×10`, `M3×20`, nyloc nuts) + **M4** (`M4×25` tensioner screws + nuts) | $6–$9 *(reused in Phase 2)* | [Amazon M3/M4 Assortment + Nyloc Search](https://www.amazon.com/s?k=M3+M4+socket+head+screw+nyloc+nut+kit) |

---

## 3. Phase 2 — Drive, Electronics, Sensors & Power (~$95–$130)

*Updated to match sibling app/firmware thread (`firmware/src/main.cpp` Iteration 12 & R11 electrical fixes): `47k/10k + 100nF` divider, `15 A` fuse, top main power switch, **phone charging buck (`IP6505`) omitted by default** to avoid sun overheating!*

### Drive & Rolling Hardware
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Drive Motors** | 2× | **`JGB37-520` 12V 100–130 RPM** high-torque metal gearmotor (`6 mm` D-shaft) | $14–$22 | [eBay `JGB37-520` 12V](https://www.ebay.com/itm/316316012447) · [Amazon `JGB37-520 12V 110RPM` Search](https://www.amazon.com/s?k=JGB37-520+12V+110RPM+gear+motor) |
| **Drive Wheels + 6mm Hubs** | 2× | **`85–90 mm` non-marking** light-gray/silicone/rubber robot wheels + `6 mm` aluminum mounting hubs *(avoid soft black rubber that marks painted courts)* | $14–$22 | [Pololu Universal 6mm Hubs](https://www.pololu.com/category/137/pololu-universal-mounting-hubs) · [RobotShop Pololu Silicone Wheels](https://www.robotshop.com/products/pololu-multi-hub-wheel-w-inserts-3mm-4mm-shafts-80x10mm-white-2-pack) · [Amazon `85mm` Robot Wheel + 6mm Hub Search](https://www.amazon.com/s?k=85mm+robot+wheel+6mm+coupling) |
| **Front Swivel Casters** | 2× | **`32 mm` (1.25") non-marking polyurethane (PU) swivel casters** *(do NOT use tiny metal ball casters — they jam on court sand & scratch paint)* | $6–$8 | [Amazon 1.25" Non-Marking PU Swivel Casters](https://www.amazon.com/s?k=1.25+inch+polyurethane+swivel+caster+non+marking) |

### Controller, Motor Drivers & Sensors
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **MCU** | 1× | **`ESP32-WROOM-32` DevKit** (30/38-pin, USB-C, CP2102) | $5–$10 | [Adafruit ESP32 Dev Board](https://www.adafruit.com/product/3269) · [Amazon `ESP32-WROOM-32` USB-C Search](https://www.amazon.com/s?k=ESP32-WROOM-32+DevKit+USB-C) |
| **Drive Motor Driver** | 1× | **`Cytron MDD3A`** Dual-Channel 3A (5A peak), 4–16 V *(native M1A/M1B PWM matching `firmware/src/main.cpp`)* | $10–$14 | [RobotShop Cytron MDD3A (US)](https://www.robotshop.com/products/cytron-3a-4-16v-dual-channel-dc-motor-driver) · [Botland MDD3A (EU)](https://botland.store/motor-drivers-modules/15819-cytron-mdd3a-dual-channel-16v-3a-motor-controller-5904422324841.html) |
| **Intake Motor Driver** | 1× | **`TB6612FNG`** Dual Motor Driver Breakout *(bridge channels A+B in parallel → `2.4 A` cont / `6.4 A` peak for V8.2 belt motor)* | $4–$10 | [Pololu TB6612FNG Carrier](https://www.pololu.com/product/713) · [SparkFun TB6612FNG w/ Headers](https://www.sparkfun.com/sparkfun-motor-driver-dual-tb6612fng-with-headers.html) · [RobotShop TB6612FNG](https://www.robotshop.com/products/pololu-dual-dc-motor-driver-1a-4-5v-3-5v-tb6612fng) |
| **Throat IR Counter** | 1× | **`5 mm` IR Break-Beam Sensor Pair** (`3.3–5.5 V`, open-collector NPN, fits our `5.2 mm` crest bores!) | $4–$6 | [Adafruit 5mm IR Break Beam (#2168)](https://www.adafruit.com/product/2168) · [Amazon 5mm IR Break Beam (`B0DX1FVDF2`)](https://www.amazon.com/dp/B0DX1FVDF2) |
| **Wall-Arm Switches** | 2× *(buy 5–10pk)* | **`KW11-3Z` SPDT Micro-Switch** with long hinge/roller lever | $3–$6 | [Amazon `KW11-3Z` Long Lever Search](https://www.amazon.com/s?k=KW11-3Z+micro+limit+switch+long+lever) |

### Power, Safety & Phone Clamp
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Battery (3S LiPo, XT60)** | 1× | **`3S 11.1V 3000–3300mAh`** LiPo w/ **native XT60 plug** (`≤ 140 × 45 × 26 mm` to fit Left Pod bay; ~45–60 min runtime) | $19–$32 | [CNHL 3300mAh 3S 40C XT60 (`136×44×24 mm`)](https://chinahobbyline.com/products/cnhl-3300mah-11-1v-3s-40c-lipo-battery-with-xt60-plug) · [Powerhobby 3000mAh 3S 50C XT60 (`101×35×26 mm`)](https://www.powerhobby.com/products/powerhobby-3s-11-1v-3000mah-50c-lipo-battery-w-xt60-connector-plug) · [Turnigy 3300mAh 3S Shorty XT60 (HobbyKing, `~110 mm`)](https://hobbyking.com/en_us/turnigy-3300mah-3s-11-1v-30c-shorty.html) · [Amazon `3S 11.1V 3300mAh XT60` Search](https://www.amazon.com/s?k=3S+11.1V+3300mAh+LiPo+XT60) |
| **LiPo Balance Charger** | 1× | **AC Balance Charger w/ XT60** (plugs straight into wall; skip if you already own an RC charger) + optional LiPo fire-safe bag | $16–$25 | [ToolKitRC M4AC 30W AC XT60 (GetFPV, ~$16)](https://www.getfpv.com/batteries/battery-chargers/toolkitrc-m4ac-30w-2-5a-compact-ac-balance-charger-xt60.html) · [SkyRC B6 Neo USB-C PD XT60 (RaceDayQuads)](https://www.racedayquads.com/products/skyrc-b6-neo-200w-10a-1-6s-dc-smart-charger-xt60) · [Amazon 3S LiPo Charger Search](https://www.amazon.com/s?k=3S+LiPo+balance+charger+XT60) |
| **5V Logic Buck** | 1× | **`MP1584EN` 5V Fixed (or Adjustable) 3A Buck** *(tune to `5.00 V` w/ multimeter if adjustable!)* | $2–$6 | [Amazon `MP1584` Fixed 5V Buck Search](https://www.amazon.com/s?k=MP1584EN+5V+fixed+buck+converter) |
| **Fuse + Main Switch** | 1 each | **`15 A` slow-blow inline blade fuse holder** + **20 A top-mounted main rocker/toggle switch** *(doubles as physical E-stop)* + **XT60 male pigtail** | $6–$8 | [Amazon 15A Inline Fuse + 20A Rocker + XT60 Search](https://www.amazon.com/s?k=XT60+pigtail+15A+inline+blade+fuse+20A+rocker+switch) |
| **Battery Sense Passives** | 1 set | **`47 kΩ`** resistor + **`10 kΩ`** resistor (`1/4 W` 1%) + **`100 nF` (0.1 µF)** ceramic capacitor *(exact match to `firmware/src/main.cpp` R11 fix!)* | $1–$3 | [Amazon Resistor + 100nF Cap Kit Search](https://www.amazon.com/s?k=47k+10k+resistor+100nF+capacitor+kit) |
| **Phone Clamp** | 1× | **Spring car phone clamp** with standard **`17 mm` ball socket** *(fits our printed `17 mm` ball head)* | $4–$7 | [Amazon 17mm Ball Socket Phone Clamp Search](https://www.amazon.com/s?k=17mm+ball+phone+mount+clamp+replacement) |
| **Wiring & Misc** | 1 lot | 16 AWG silicone wire (power), 22 AWG hookup wire (signals), Dupont jumpers, heat-shrink tubing | $8 | [Amazon 16AWG + 22AWG Silicone Wire Search](https://www.amazon.com/s?k=16AWG+22AWG+silicone+wire+kit) |

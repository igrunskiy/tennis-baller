# TennisBot V8.2 Low-Profile — Complete BOM & Shopping List

> **Aligned with:** `cad/v8_belt_assembly.scad` (V8.2 Low-Profile `42°` ramp, `500-2GT-10` belts, `50T` pulleys), `firmware/src/main.cpp` (Iteration 12 ESP32 Core 3.x + R11 electrical fixes), and `protocol/tennisbot_spec.json`.
>
> **Total DIY Cost:** **~$145–$185** (all-fast US shipping, incl. 5000mAh battery + phone cooling fan + wired charging dock) or **~$110–$135** (hybrid AliExpress Choice + local battery) — still comfortably under the **$200** target!
>
> **Order Strategy:** Buy **Phase 1 (~$21)** + filament first so you can print and pass the 50-ball pickup test on your **Bambu Lab X1 Carbon** before ordering the Phase 2 drive & battery parts.

---

## 1. Filament for Bambu Lab X1 Carbon (~$45–$60 if buying fresh spools)

| Item | Qty | Material / Color | Why | Direct Order Links |
| :--- | :---: | :--- | :--- | :--- |
| **Structural Filament** | 1–2 kg | **PETG HF** (Charcoal/Black + White for phone shade) *or* **ASA** (if stored in hot summer car trunk >55°C) | Zero-support chassis, slotted ramp, cheeks, pulleys, lift-out basket, screen shade | [Bambu Lab PETG HF](https://us.store.bambulab.com/products/petg-hf) · [Amazon PETG Search](https://www.amazon.com/s?k=PETG+1.75mm+filament+1kg) |
| **Flexible Filament** | 1× (250g–1kg) | **TPU 95A** (or **TPU 95A HF**, **Matte Black / Charcoal ONLY** — *never yellow/lime near intake, avoids vision false positives!* **Rear external spool ONLY, NOT AMS!**) | 5× belt flaps + 2× ±150 mm singulator wings + 4× phone-arch damper washers | [Bambu Lab TPU 95A HF](https://us.store.bambulab.com/products/tpu-95a-hf) · [MatterHackers TPU 95A HF](https://www.matterhackers.com/store/l/bambu-lab-tpu-hf-filament-175mm-1kg/sk/MRXC3F21) · [Amazon Black TPU 95A Search](https://www.amazon.com/s?k=black+TPU+95A+1.75mm+filament) |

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

## 3. Phase 2 — Drive, Electronics, Cooling, Sensors & Power (~$115–$155)

*Updated to match sibling app/firmware thread (`firmware/src/main.cpp` Iteration 12+ & R11 electrical fixes) + user Phase 2 upgrades: `3S 5000mAh` XT60 default battery, `12 V` 4010 phone cooling fan inside the white PETG shade hood, switchable wired `5 V / 2 A` USB-C hold-charging dock, `47k/10k + 100nF` divider, `15 A` fuse, and top main power switch.*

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

### Power, Cooling, Charging Dock & Safety
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Battery (3S LiPo, XT60)** | 1× | **`3S 11.1V 5000mAh`** *(default)* soft-case LiPo w/ **native XT60 plug** (`≤ 158 × 50 × 36 mm` to fit Phase 2 Left Pod; **~70–145 min** runtime, ~70–95 min with phone charging ON). *Lighter `3000–3300mAh` XT60 also fits w/ foam spacer.* | $28–$40 | [Turnigy Rapid 5000mAh 3S XT60 (`136×44×33.5 mm`, HobbyKing)](https://hobbyking.com/turnigy-rapid-5000mah-3s-11-1v-100c-lipo-battery-pack-w-xt60-connector.html) · [Gens Ace 5000mAh 3S XT60 (`154×43×25 mm`)](https://www.rcfox.de/en/GACE-GEA503S60X6GT-Gens-Ace-G-Tech-Smart-LiPo-Battery-5000-mAh-3S1P-111-V-60C-Softcase-XT60-Plug-JST-XH-Balance-Plug) · [Rhino 5000mAh 3S XT60 (`156×49×27 mm`, HobbyKing)](https://hobbyking.com/rhino-5000mah-3s-20c-lipo-battery-pack-w-xt60.html) · [Amazon `3S 11.1V 5000mAh XT60` Search](https://www.amazon.com/s?k=3S+11.1V+5000mAh+LiPo+XT60) |
| **LiPo Balance Charger** | 1× | **AC Balance Charger w/ XT60** *(plugs straight into wall; skip if you already own an RC charger; optional \$10 LiPo safe bag)* | $16–$48 | [ToolKitRC M4AC 30W AC XT60 (GetFPV, ~$16)](https://www.getfpv.com/batteries/battery-chargers/toolkitrc-m4ac-30w-2-5a-compact-ac-balance-charger-xt60.html) · [SkyRC B6 Neo USB-C PD XT60 (RaceDayQuads)](https://www.racedayquads.com/products/skyrc-b6-neo-200w-10a-1-6s-dc-smart-charger-xt60) · [Amazon 3S LiPo Charger Search](https://www.amazon.com/s?k=3S+LiPo+balance+charger+XT60) |
| **Phone Cooling Fan** | 1× | **`12 V 40×40×10 mm` (4010)** brushless cooling fan, 2-pin (`~0.10 A`, wires directly to switched 3S rail — no extra regulator; blows across phone back inside white PETG sun-hood) | $3–$5 | [Amazon `4010 12V` Brushless Cooling Fan Search](https://www.amazon.com/s?k=4010+12V+brushless+cooling+fan+2+pin) · [AliExpress `4010 12V` Fan Search](https://www.aliexpress.com/w/wholesale-4010-12v-fan.html) |
| **Phone Charging Dock** | 1 set | **`12 V → 5 V 2–3 A` USB-C buck** (`IP6505` / `SW3518` or fixed 5 V USB-C) + **short `90°` USB-C/Lightning cable** (`20–30 cm`) + **mini SPST toggle switch** *(wired only — never Qi wireless; flip OFF on extreme heat days)* | $7–$11 | [Amazon 12V to USB-C Buck Module Search](https://www.amazon.com/s?k=12V+to+5V+USB-C+buck+converter+module+IP6505) · [Amazon Short 90-Degree USB-C Cable Search](https://www.amazon.com/s?k=short+90+degree+USB-C+cable+1ft) |
| **5V Logic Buck** | 1× | **`MP1584EN` 5V Fixed (or Adjustable) 3A Buck** *(tune to `5.00 V` w/ multimeter if adjustable!)* | $2–$6 | [Amazon `MP1584` Fixed 5V Buck Search](https://www.amazon.com/s?k=MP1584EN+5V+fixed+buck+converter) |
| **Fuse + Main Switch** | 1 each | **`15 A` slow-blow inline blade fuse holder** + **20 A top-mounted main rocker/toggle switch** *(doubles as physical E-stop)* + **XT60 male pigtail** | $6–$8 | [Amazon 15A Inline Fuse + 20A Rocker + XT60 Search](https://www.amazon.com/s?k=XT60+pigtail+15A+inline+blade+fuse+20A+rocker+switch) |
| **Battery Sense Passives** | 1 set | **`47 kΩ`** resistor + **`10 kΩ`** resistor (`1/4 W` 1%) + **`100 nF` (0.1 µF)** ceramic capacitor *(exact match to `firmware/src/main.cpp` R11 fix!)* | $1–$3 | [Amazon Resistor + 100nF Cap Kit Search](https://www.amazon.com/s?k=47k+10k+resistor+100nF+capacitor+kit) |
| **Phone Clamp** | 1× | **Spring car phone clamp** with standard **`17 mm` ball socket** *(fits our printed `17 mm` ball head w/ `15° / 21° / 0°` detents)* | $4–$7 | [Amazon 17mm Ball Socket Phone Clamp Search](https://www.amazon.com/s?k=17mm+ball+phone+mount+clamp+replacement) |
| **Lift-Out Ball Basket *(Off-the-Shelf)*** | 1× | **Ventilated plastic or wire mesh organizer basket w/ handles**, target **`~12–12.5" L × 8–8.5" W × 4.3–4.7" H`** (`~305–320 × 200–215 × 110–120 mm`, holds ~20–26 balls; drops straight into Phase 2 parametric cradle w/ zero Phase 1 changes — **saves ~450 g PETG & ~8 hrs print time!**). *Or Sterilite Medium Ultra #1624 (`13.75×10.75×5"`, ~\$5, 30–35 balls) w/ wider parametric cradle + 10 mm front lip notch.* | $4–$10 | [Amazon `12x8x4.7` Perforated Basket w/ Handles Search](https://www.amazon.com/s?k=plastic+storage+basket+with+handles+perforated+12+x+8+x+4.7) · [Amazon `12x8x4.5` Wire Mesh Basket Search](https://www.amazon.com/s?k=wire+mesh+storage+basket+with+handles+12+x+8+x+5) · [Walmart Sterilite #1624 Medium Ultra (`13.75×10.75×5"`)](https://www.walmart.com/ip/Sterilite-Medium-Ultra-Basket-Plastic-White/25462106) |
| **V8.5 Folding Feeder Hinge Kit** | 1 set | **`2× M5×35 mm`** stainless hinge bolts + nyloc nuts + nylon washers (pivot `H=(62,134)`) + **`2× M4×30 mm`** knurled thumbscrews (bottom rigid driving lock) + **`2× M3`** wingnuts (`90°` phone arch fold) | $3–$5 | [Amazon M4 Knurled Thumbscrews + M5 Bolts Search](https://www.amazon.com/s?k=M4+knurled+thumb+screw+30mm+M5+nyloc+nut) · Local hardware store |
| **Optional Roll-Like-a-Dolly Handle** | 1× *(opt)* | **Replacement telescoping suitcase handle** (`130–240 mm` twin-tube or `Ø20 mm` pole) + `2× M8×30` bolts + `1× M4` wingnut *(reuses `2` of your `6` spare `608ZZ` bearings from Phase 1!)* | $10–$14 | [Amazon Replacement Telescoping Luggage Handle Search](https://www.amazon.com/s?k=replacement+telescoping+luggage+handle+suitcase) |
| **Wiring & Misc** | 1 lot | 16 AWG silicone wire (power), 22 AWG hookup wire (signals), Dupont jumpers, heat-shrink tubing | $8 | [Amazon 16AWG + 22AWG Silicone Wire Search](https://www.amazon.com/s?k=16AWG+22AWG+silicone+wire+kit) |

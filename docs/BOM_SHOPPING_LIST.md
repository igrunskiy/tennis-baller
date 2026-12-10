# TennisBot V8.8 MVP — Complete BOM & Shopping List

> **Aligned with:** `cad/v8_belt_assembly.scad` + `cad/v8_chassis_full.scad` (**V8.8 Zero-Blindspot MVP — `35/35` exact 3D CSG interference checks `0.00 mm³`**, all 13 adversarial blockers + 10 majors fixed), `firmware/src/main.cpp`, and `protocol/tennisbot_spec.json`.
>
> **Honest Total DIY Cost:**
> - **Core Hardware (excluding charger & filament):** **`~$148–$218`** (US shipping) — drops to **`~$125–$175`** with a `3S 3300 mAh` pack & AliExpress Choice.
> - **Full Turnkey (adding fresh filament `$45–$60` + AC balance charger `$16–$48` + optional phone USB-C dock `$7–$11`):** **`~$210–$325`**.
>
> **Order Strategy:** Buy **Phase 1 (~$28–$44)** + filament first so you can print and pass the 50-ball pickup test on your **Bambu Lab X1 Carbon** before ordering Phase 2 drive & battery parts.

---

## 1. Filament for Bambu Lab X1 Carbon (~$45–$60 if buying fresh spools)

| Item | Qty | Material / Color | Why | Direct Order Links |
| :--- | :---: | :--- | :--- | :--- |
| **Dark Structural Filament** | **1 kg** *(1 spool!)* | **ASA (Recommended for outdoor courts >50°C)** or **PETG HF** (Matte Black / Charcoal) | Zero-support chassis, pods, deck, `2.4 mm` torque beams, slotted ramp, cheeks, pulleys, phone arch, net brow (**`941 g` Dark ASA** — fits on **1 single `1 kg` spool!** Or `1,117 g` Dark PETG) | [Bambu Lab ASA](https://us.store.bambulab.com/products/asa) · [Bambu Lab PETG HF](https://us.store.bambulab.com/products/petg-hf) |
| **White Shade Filament** | 1× (250g–1kg) | **White PETG HF** or **White ASA** | Sun-reflecting pod lids, stiff 72 mm mast, 4010 fan hood (**`124 g`**) | [Bambu Lab White PETG HF](https://us.store.bambulab.com/products/petg-hf) |
| **Flexible Filament** | 1× (250g–1kg) | **Bambu TPU 95A HF (Recommended — 2× faster!)** or **TPU 95A** (Matte Black / Charcoal ONLY — Rear External Spool ONLY, NOT AMS!) | 5× belt flaps + 2× `412 mm` (`±206 mm`) uniform-52 mm Twin-Tip Sideways-Ski sweepers + 4× arch dampers (**`212 g`**) | [Bambu Lab TPU 95A HF](https://us.store.bambulab.com/products/tpu-95a-hf) · [Amazon Black TPU 95A Search](https://www.amazon.com/s?k=black+TPU+95A+1.75mm+filament) |

---

## 2. Phase 1 — Belt Intake Bench Rig (~$28–$44 · Order First!)

| Item | Qty | Exact Spec (Must Match V8.8 CAD!) | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Timing Belts** | 2× | **`500-2GT-10`** closed-loop rubber fiberglass belt (`500 mm` pitch length, `250` teeth, `10 mm` wide) | $5–$8 | [Amazon `500-2GT-10` Search](https://www.amazon.com/s?k=500-2GT+10mm+closed+loop+timing+belt) |
| **Belt Drive Motor** | 1× | **`JGA25-370` 12V 150 RPM** (130–170 RPM OK), metal gears, `4 mm` D-shaft | $6–$10 | [Amazon `JGA25-370 12V 150RPM` Search](https://www.amazon.com/s?k=JGA25-370+12V+150RPM+gear+motor) |
| **Shaft Coupler** | 1× | **`4 mm → 8 mm`** rigid aluminum set-screw shaft coupler (`L25 × D14 mm`) | $2–$5 | [Amazon `4mm to 8mm` Coupler Search](https://www.amazon.com/s?k=4mm+to+8mm+rigid+shaft+coupler+aluminum) |
| **Bearings (Sealed!)** | 4× *(buy 10-pk)* | **`608-2RS`** rubber-sealed ball bearings (`8 × 22 × 7 mm` — keeps clay/sand grit out!) | $5–$7 | [Amazon `608-2RS` 10-Pack Search](https://www.amazon.com/s?k=608-2RS+bearings+10+pack) |
| **Steel Shafts** | 2× | **`Ø 8 mm × 120 mm`** smooth steel linear rod (grind tiny flat for pulley M3 set screw!) | $4–$6 | [Amazon `8mm x 120mm` Linear Rod Search](https://www.amazon.com/s?k=8mm+x+120mm+linear+motion+rod+steel) |
| **Fasteners, Inserts & Rods** | 1 kit | **M3 Inserts (`24× M3×4–5 mm` brass heat-set):** `4×` pulleys, `6×` ramp, `4×` brow, `2×` motor bracket, `8×` pod lids. **M3 Screws + Nylocs:** `2× M3×6` (JGA25 gearbox-safe!), `12× M3×8` (JGB37), `23× M3×10` (`15×` belt saddles + `8×` lids), `8× M3×12` (`6×` ramp + `2×` bracket), `4× M3×14` (brow), `12× M3×16` (`4×` wings + `4×` tensioners + `4×` 4010 fan), `2× M3×25` (arch dampers), `2× M3×30` (mast/hood locks), `4× M3×65` (pulley joiners). **M4 Screws + Rods:** `8× M4×12` (caster plates), `22× M4×14` (pods/cheeks/bulkhead), `8× M4×16` (caster arches), `2× M4×25` (tensioner jack-screws), `2× M4×30` (mast/hood pivots), **`2× M4×240 mm` threaded rods** + nylocs (front beam). **M2.5:** `4× M2.5×16` + nuts (`KW11-3Z`). **M2:** `4× M2×8` (optional `VL53L1X`). | $12–$18 *(covers Phase 1 & 2)* | [Amazon M3/M4 Screw + Nyloc Kit](https://www.amazon.com/s?k=M3+M4+socket+head+screw+nyloc+nut+kit) · [M3 Brass Heat-Set Inserts](https://www.amazon.com/s?k=M3+heat+set+threaded+inserts+brass) · [M4×250mm Threaded Rod](https://www.amazon.com/s?k=M4+250mm+threaded+rod) |

---

## 3. Phase 2 — Drive, Electronics, Cooling, Sensors & Power (~$120–$180 core; +optional items)

### Drive & Rolling Hardware
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Drive Motors** | 2× | **`JGB37-520` 12V 100–130 RPM** high-torque metal gearmotor (`6 mm` D-shaft, `≤ 58 mm` body clears V8.8 Ø39 mm inner pod port!) | $14–$22 | [Amazon `JGB37-520 12V 110RPM` Search](https://www.amazon.com/s?k=JGB37-520+12V+110RPM+gear+motor) |
| **Drive Wheels + 6mm Hubs** | 2× | **`85–86 mm` non-marking** light-gray/silicone robot wheels (`≤ 26 mm` wide -> stays strictly inside V8.8 `412 mm` / `±206 mm` outer skis!) + `6 mm` aluminum hubs | $14–$22 | [Pololu Universal 6mm Hubs](https://www.pololu.com/category/137/pololu-universal-mounting-hubs) · [Amazon `85mm` Robot Wheel + 6mm Hub](https://www.amazon.com/s?k=85mm+robot+wheel+6mm+coupling) |
| **Front Swivel Casters** | 2× | **`25 mm` (1") heavy-duty non-marking PU swivel casters** (`36–38 mm` overall height, `20–36 × 20–30 mm` bolt pattern fits V8.8 universal X+Y arch slots; `Ø42 mm` swivel sweep!) | $6–$8 | [Amazon 1" Non-Marking PU Swivel Casters](https://www.amazon.com/s?k=1+inch+polyurethane+swivel+caster+non+marking) |

### Controller, Motor Drivers & Sensors
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **MCU** | 1× | **`ESP32-WROOM-32` DevKit** (30/38-pin, USB-C, CP2102) | $5–$10 | [Amazon `ESP32-WROOM-32` USB-C Search](https://www.amazon.com/s?k=ESP32-WROOM-32+DevKit+USB-C) |
| **Drive Motor Driver** | 1× | **`Cytron MDD3A`** Dual-Channel 3A (5A peak), 4–16 V | $10–$14 | [RobotShop Cytron MDD3A](https://www.robotshop.com/products/cytron-3a-4-16v-dual-channel-dc-motor-driver) |
| **Intake Motor Driver** | 1× | **`TB6612FNG`** Dual Motor Driver Breakout (bridge A+B in parallel → `2.4 A` cont / `6.4 A` peak) | $4–$10 | [Pololu TB6612FNG Carrier](https://www.pololu.com/product/713) |
| **Throat IR Counter** | 1× | **`5 mm` IR Break-Beam Sensor Pair** (`3.3–5.5 V`, open-collector NPN) | $4–$6 | [Adafruit 5mm IR Break Beam (#2168)](https://www.adafruit.com/product/2168) |
| **Wall-Arm Switches** | 2× *(buy 5–10pk)* | **`KW11-3Z` SPDT Micro-Switch** with long hinge/roller lever (drops vertically into V8.8 open-front U-pockets!) | $3–$6 | [Amazon `KW11-3Z` Long Lever Search](https://www.amazon.com/s?k=KW11-3Z+micro+limit+switch+long+lever) |
| **IR ToF Fence Sensors *(Optional Round-5)*** | 2× | **`GY-VL53L1X`** (or Pololu `VL53L1X`, `3.3 V` I2C, `15°` ROI) — bolts directly onto V8.8 forward-facing cheek flanges (`X=238, Y=±58, Z=105, ±6°`)! | $8–$12 *(opt.)* | [Amazon `GY-VL53L1X` Search](https://www.amazon.com/s?k=VL53L1X+TOF+sensor+module) |

### Power, Cooling, Basket & Safety
| Item | Qty | Exact Spec | Est. Cost | Where to Order |
| :--- | :---: | :--- | :---: | :--- |
| **Battery (3S LiPo, XT60)** | 1× | **`3S 11.1V 3300–5000 mAh`** soft-case LiPo w/ **native XT60** (`≤ 158 × 50 × 36 mm`; fits Left Pod cleanly below V8.8 Z=96 bulkhead bolts & behind front bay KCD1 rocker!). *Never charge inside pod!* | $20–$40 | [Amazon `3S 11.1V 3300mAh-5000mAh XT60` Search](https://www.amazon.com/s?k=3S+11.1V+LiPo+XT60+3300mAh+5000mAh) |
| **LiPo Balance Charger *(skip if owned)*** | 1× | **AC Balance Charger w/ XT60** (e.g. ToolKitRC M4AC) | $16–$48 *(opt.)* | [ToolKitRC M4AC 30W](https://www.getfpv.com/batteries/battery-chargers/toolkitrc-m4ac-30w-2-5a-compact-ac-balance-charger-xt60.html) |
| **Phone Cooling Fan** | 1× | **`12 V 40×40×10 mm` (4010)** brushless cooling fan, 2-pin | $3–$5 | [Amazon `4010 12V` Fan Search](https://www.amazon.com/s?k=4010+12V+brushless+cooling+fan+2+pin) |
| **Phone Charging Dock *(optional)*** | 1 set | `12 V → 5 V 2–3 A` USB-C buck + short `90°` cable + SPST toggle | $7–$11 *(opt.)* | [Amazon 12V to USB-C Buck](https://www.amazon.com/s?k=12V+to+5V+USB-C+buck+converter+module+IP6505) |
| **5V Logic Buck** | 1× | **`MP1584EN` 5V Fixed 3A Buck** (verify `5.00 V` w/ multimeter!) | $2–$6 | [Amazon `MP1584` Fixed 5V Buck](https://www.amazon.com/s?k=MP1584EN+5V+fixed+buck+converter) |
| **Fuse + Main Switch** | 1 each | **`15 A` inline blade fuse** + **20 A KCD1 rocker switch** + **XT60 male pigtail** | $6–$8 | [Amazon XT60 + 15A Fuse + 20A Rocker](https://www.amazon.com/s?k=XT60+pigtail+15A+inline+blade+fuse+20A+rocker+switch) |
| **Battery Sense Passives** | 1 set | **`47 kΩ`** + **`10 kΩ`** (`1/4 W` 1%) + **`100 nF`** ceramic cap (+ optional `10 kΩ` NTC for LiPo bay temp) | $1–$3 | [Amazon Resistor + Cap Kit](https://www.amazon.com/s?k=47k+10k+resistor+100nF+capacitor+kit) |
| **Lift-Out Ball Basket *(Off-the-Shelf)*** | 1× | **Rigid flat-bottom ventilated plastic basket — STRICT max size `≤ 208 mm W × 300–308 mm L × 110–115 mm H`, NO protruding end handles** (rigid bottom required to span open middle bay; holds ~18–21 balls cleanly below Z=136 crest!) | $4–$10 | [Amazon `12x8x4.5` Plastic Storage Basket](https://www.amazon.com/s?k=plastic+storage+basket+12+x+8+x+4.5) |
| **Wiring, Velcro, Glide Tape & Misc** | 1 lot | 16 AWG & 22 AWG silicone wire, heat-shrink, **1× 15 mm Velcro phone strap** (threads through V8.8 hood slots!), **optional UHMW/PTFE glide tape** for outer TPU ski faces (`μ ≈ 0.12` on fences) | $8–$12 | [Amazon Silicone Wire Kit](https://www.amazon.com/s?k=16AWG+22AWG+silicone+wire+kit) · [UHMW Slick Tape](https://www.amazon.com/s?k=UHMW+slick+tape+1+inch) |

*(Note: V8.8's `phone_fan_hood_4010` integrates the M4 + M3-detent mast yoke, 13 mm deep phone pocket, and Velcro retention slots — no separate `17 mm` car ball clamp needed!)*

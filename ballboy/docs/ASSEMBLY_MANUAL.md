# OP-COURT POCKET Rev 7.1 — Early Pilot #1 Fast-Track Assembly Manual

> **Goal:** Get a real, safe, working 3-ball net ball boy onto a tennis court **in one weekend afternoon (~4.5–5.5 hrs hands-on)** — skipping fancy polish until you prove real pickup, tossing, and phone/Watch control on court!  
> **Parts List:** [`BOM_SHOPPING_LIST.md`](./BOM_SHOPPING_LIST.md) | **Print Files (23 STLs):** [`../cad/stl_rev7/`](../cad/stl_rev7/)

![OP-COURT POCKET — Verified 3D CAD of Bare-Bones Flat-Deck Pilot #1 on Court](./renders/pilot_cad_step4_complete.png)

---

## 1. Bare-Bones Flat-Deck Pilot #1 (Fastest Path to Court — 2 Print Plates, ~4 hrs Build!)

Skip sealed boxes, printed tires, folding hinges, and Phase-2 polish until you test real ball pickup & tossing on court:

| Fast-Track Decision | Pilot #1 Approach | Time Saved |
|---|---|---:|
| **Exposed Flat Deck (No Sealed Box!)** | Cut one **`240 × 192 × 6 mm`** piece of **1/4" plywood or \$5 HDPE cutting board** using our **1:1 printable paper drill template** ([`pilot_deck_drill_template_1to1.pdf`](./pilot_deck_drill_template_1to1.pdf)) + bolt on 4 tiny support-free brackets from [`../cad/stl_pilot/`](../cad/stl_pilot/) | **-8.0 hrs printing!** |
| **Buy Real Rubber Wheels** | Order **`25GA-370` + `65 mm` rubber wheel + hub + steel L-bracket kits** on Amazon Prime (`~$12/side`) — better court grip, bolts straight onto plywood! | **-1.5 hrs TPU printing!** |
| **Easy-Order Parts (1–2 Day Prime)** | Use off-the-shelf **`3S 2200 mAh XT60` RC LiPo**, **open-ended `GT2` belt** (no rare `528 mm` loop), **Home Depot `1/4"` aluminum rod**, **`$1` plastic folder wings**, **Wago 221 lever-nuts**, **ESP32 screw shield**, and **3-pin plug-in sensor modules** ([`PILOT_SHOPPING_LIST.md`](./PILOT_SHOPPING_LIST.md)) | **-5.5 hrs bench work!** |
| **Skip Phase-2 Extras** | Skip folding hinges (rigid upright mast), 3-LED bar, piezo buzzer, rear Pause button, `5010` fan, and clear PC phone guard | **-2.5 hrs wiring & printing!** |

### 1:1 Printable Plywood / Cutting-Board Drill Template
Print [`pilot_deck_drill_template_1to1.pdf`](./pilot_deck_drill_template_1to1.pdf) on **US Letter Landscape at 100% Actual Size** (verify the `100.0 mm` ruler!), tape it onto your `240 × 192 × 6 mm` board, and drill every hole in 5 minutes:

![1:1 Printable Plywood Deck Drill Template](./diagrams/pilot_05_drill_template_preview.png)

- **Flat-Deck Pilot #1 Printing:** **Just 2 quick plates (~6–6.5 hours total at `0.28 mm` Draft!)** — Plate 1 PETG (~5 hrs: proud-mouth barrel, cowls, sled, 4 deck brackets, 2 side tilt yokes, pivotable phone cage, top jaw, rear X-brace) + Plate 2 TPU (~1.5 hrs: 2 weighted flywheels + upper mouth brow arch).
- **Flat-Deck Rod Cuts (from ONE `1/4"` × 48" Home Depot aluminum rod):** `1× 290 mm` (barrel spine) + `2× 262 mm` (rear legs) + `2× 183 mm` (front legs) = `1,180 mm` total! *(Fits inside one `1,219 mm` 48" rod with `39 mm` spare!)*

---

## 2. Work-Hour Estimate (Hands-On Time vs. Printing)

![Pilot #1 Work-Hour Estimate & Breakdown](./diagrams/pilot_04_work_hours_plan.png)

| Build Path | 3D Print Time | Hands-On Assembly | Best For |
|---|---:|---:|---|
| **Flat-Deck Exposed Pilot #1 (Recommended Now!)** | **~5–6 hrs** *(2 small plates @ 0.28 mm)* | **~3.5–4.5 hrs** | Getting on a real tennis court THIS weekend |
| **Full Printed Shell Pilot #1 (6 Plates)** | **~14–25 hrs** *(6 plates)* | **~5.0 hrs** | Clean enclosed body once Pilot #1 passes |
| **Full Phase-2 Build (Folding + LEDs + Fan + Solder)** | **~26–30 hrs** *(7 plates)* | **~10–12.5 hrs** | Daily bag-portable robot after court validation |

---

## 3. Complete Tools & Bench Supplies List

### Must-Have Tools (You Probably Own Most of These)
- [ ] **2.0 mm & 2.5 mm hex drivers** (for M2.5 / M3 bolts) + small **Phillips / flathead screwdriver** (for screw terminals)
- [ ] **Digital multimeter** *(NON-NEGOTIABLE — verify `5.00 V` & `6.00 V` before connecting the ESP32 or servo!)*
- [ ] **Wire stripper & cutter** (`18–24 AWG`)
- [ ] **Soldering iron** *(used lightly in Pilot #1: pressing 10 brass heat-set inserts + soldering 1 tiny `DRV8871` sled board + `10 kΩ` pull-up on the sled home switch!)*
- [ ] **Mini tubing cutter** (`\$5` hardware store — cuts `Ø6 mm` aluminum rod cleanly in 10 seconds with zero dust) — *or fine hacksaw + dust mask if using fiberglass rod*
- [ ] **Small needle-nose pliers** + **digital kitchen/gram scale** (`0.1 g` resolution for matching the two flywheels)

### Pilot #1 Fast-Track Consumables (~\$12–15 Total)
- [ ] **Wago 221 5-port lever-nuts** (`2×` — one for `+11.1 V`, one for `GND`; zero power-bus soldering!)
- [ ] **Small zip-ties** (`2.5 mm` wide — secures wires, rigid mast bracing, and sensors)
- [ ] **Thin electrical or masking tape** (1 wrap around M8 nut stacks for zero-epoxy snug fit in TPU pockets)
- [ ] **Superglue / CA glue** (for 2 tiny `Ø4 × 2 mm` Hall tach magnets on the left flywheel hub)
- [ ] **Pre-crimped female-to-ferrule/stripped Dupont jumper wires** (connects the 3 barrel sensors straight to the ESP32 screw terminals)

---

## 4. Verified Bambu Lab X1 Carbon Print Plates (5–6 Plates for Pilot #1)

![Verified Bambu X1C Print Plate Layouts](./diagrams/pilot_01_plate_layouts.png)

- **Slicer settings:** `0.4 mm` nozzle, `0.20 mm` layer, **4 walls**, **25% gyroid infill**.
- **PETG or ASA** for Plates 1–5; **TPU 90A/95A on the rear external spool** *(NEVER AMS!)* for Plate 6.
- **Skip for Pilot #1** *(grayed out above)*: `phone_z14_pc_guard`, `phone_z14_fan_ring`, `lock_stay_printed` (×2), and `x_brace_printed` (×2) — cuts printing down to **~24–25 hours** across **6 plates** (1-color TPU) or **7 plates** (Black + Orange TPU).
- **Optional 3-Hour Desk Test First:** Print ONLY the **orange-dashed `*` parts** first (`barrel_front`, `intake_cowl` ×4, `pusher_sled`, `sleeve_keeper_ring` ×2, `spoked_wheel_tpu` ×2) to prove flywheel balance, toss speed, and sled feed on a bench before printing `base_pod`!

---

## 5. Step-by-Step Mechanical Assembly (~3.1 Hours)

![Mechanical Side Cutaway, Rod Cut Guide & Flywheel Stack](./diagrams/pilot_02_mechanical_assembly.png)

### Step 1 — Drill the Flat Plywood/HDPE Deck, Bolt Brackets & Wheels *(40 min)*

![Step 1 — Exact 3D CAD: Drilled Flat Birch Deck, Bought Rubber Wheels, Brackets & Servo](./renders/pilot_cad_step1_deck.png)

1. Cut one **`240 × 192 × 6 mm`** piece of 1/4" Baltic birch plywood or a \$5 HDPE cutting board.
2. Tape [`pilot_deck_drill_template_1to1.pdf`](./pilot_deck_drill_template_1to1.pdf) (printed at **100% Actual Size**) straight onto the board, center-punch every crosshair, and drill:
   - `1× Ø25 mm` (1" spade bit) + `2× Ø3.5 mm` holes for the rear **`CY-16A` steel caster** (bolt ball-down!).
   - `14× Ø4.4 mm` (`M4`) holes for **`pilot_trunnion_block` (×2)**, **`pilot_servo_mount` (×1)**, and **`pilot_mast_foot_rear/front` (×4)**.
3. Bolt your two bought **`25GA-370` metal L-brackets + `65 mm` rubber wheels** onto the front left & right edges (aligning motor shafts on the orange `X = +100 mm` line so wheel axles sit at exact `32.5 mm` height!).
4. Bolt the **`DS3218 20 kg` tilt servo** into `pilot_servo_mount` (`4× M3` screws). **Wait until Step 5 (`0° Park`) before attaching the servo horn and `66.0 mm` RC turnbuckle!**
5. Cut **ONE `1/4"` (`6.35 mm`) × 48" aluminum rod** with a mini tubing cutter into **5 straight pieces** (`1,180 mm` total — `39 mm` spare!):
   - **1× `290 mm`** (barrel top spine rod)
   - **2× `262 mm`** (rear mast legs into the rear tilt-yoke sockets)
   - **2× `183 mm`** (front mast legs into the front tilt-yoke sockets)

### Step 2 — Build Flywheels, 3-Ball Barrel & Motorized Pusher Sled *(1.6 hr)*

![Step 2 — Exact 3D CAD: Proud-Mouth 3-Ball Barrel, Horizontal Nut-Weighted Flywheels, GT2 Belts & Pusher Sled](./renders/pilot_cad_step2_barrel.png)
*(Exact 3D CAD shown with upper white motor cowl covers removed: notice how both spinning rubber rollers pop `10 mm` proud right out of the front barrel mouth for instant ball bite, while the smooth outer cowl walls guard the sides against the tennis net!)*

1. **Weighted flywheels (`×2`):** Stack **3 steel M8 hex nuts** (`18` nuts/wheel = `93.6 g` steel), wrap **1 thin turn of masking/electrical tape** around each stack for a zero-epoxy snug fit inside the 6 pockets of `spoked_wheel_tpu`, match the two wheels within `0.1–0.2 g` on a gram scale, and bolt on **`sleeve_keeper_ring`** (`3× M3 × 10`). Superglue **2 tiny `Ø4 × 2 mm` magnets 180° apart** on the left flywheel hub.
2. **Join barrel & spine sled:** Bolt `barrel_front` and `barrel_rear` together (roll a ball through to verify smooth seam), drop **`pusher_sled`** on top, and slide the **`290 mm` aluminum spine rod** through both end brackets and sled bushings.
3. **Motorized sled drive (`-Y` left side):** Bolt the `JGA25-370 300 RPM` motor onto `barrel_front`, fit `2× 20T GT2` pulleys, loop **open-ended `GT2 6 mm` belt** around both pulleys (cut to length & clamp both ends cleanly into `pusher_sled`'s belt slot!), and mount the **`KW11` home switch** at the rear stop.
4. **Horizontal flywheels & inverted `RS-390` motors:** Press **`4× 608-2RS`** bearings into the white intake cowls, seat both `RS-390` motors vertically (inverted) inside `intake_cowl_lower_left/right` with `16T GT2` pulleys, fit both horizontal flywheels on `Ø8 × 60 mm` shafts with `16T GT2` pulleys + **`2× 132 mm GT2`** belts, and bolt on `intake_cowl_upper_left/right`. Spin by hand to confirm zero rub.
5. **Sensors & front brow/wings:** Clip in the **3 plug-in barrel sensors** (intake IR beam behind flywheels, exit IR beam ahead of flywheels, `3144` Hall tach facing left flywheel magnets), snap the slim orange **`funnel_tpu`** upper brow arch onto the mouth, and bolt/tape your **2 cut plastic-folder wings** onto the front brackets!

---

## 6. Exposed Zero-Solder Electronics & Wiring (~1.0 Hour)

![Step 3 — Exact 3D CAD: Exposed Flat-Deck Electronics Layout](./renders/pilot_cad_step3_wiring.png)

![Zero-Solder Pilot #1 Wiring & Power Bus Schematic](./diagrams/pilot_03_wiring_schematic.png)

### Step 3 — Velcro Modules on the Open Deck & Snap Together the Power Bus
1. **Mount cleanly in the 2 open zones** (keep the center barrel swing zone clear of tall parts!):
   - **Left open zone:** `3S 2200 mAh XT60` RC LiPo battery (Velcro strap), inline **`15 A` mini blade fuse**, **Main Rocker E-Stop**, and **ESP32 inside its `\$3` green screw-terminal shield**.
   - **Right open zone:** **2× Wago 221 5-port lever-nuts** (`+11.1 V` & `GND`), **`MDD3A`** dual wheel driver *(or `L298N` overnight fallback)*, **`XY-160D`** dual launcher driver, **`DRV8871`** sled driver, and both **`6 V` & `5 V` buck converters**.
2. **MANDATORY MULTIMETER CHECK:** Flip power ON *(with ESP32 & servo UNPLUGGED!)* and verify **`6.00 V`** on the servo buck and **`5.00 V`** on the logic buck. Flip power OFF.
3. **Connect motors:**
   - **Left & Right `RS-390` → `XY-160D`:** **PHYSICALLY REVERSE MOTOR B (`+` / `-`) LEADS** so both flywheels throw balls outward!
   - **Left & Right `25GA-370` wheels → `MDD3A`** screw terminals *(press its built-in thumb test buttons right now to verify both wheels spin!)*.
   - **Sled `JGA25-370 300 RPM` → `DRV8871`** outputs (`R_ILIM = 120 kΩ`).
   - **`DS3218` servo** power → **`6.00 V` buck** (NOT 5 V!), signal → `GPIO 17`.
4. **Screw signal wires into the ESP32 Screw-Terminal Shield** (exact pin map in schematic above):
   - Drive: `GPIO 25, 26` (Left) / `GPIO 27, 14` (Right)
   - Launcher (`XY-160D`): `GPIO 13` (`ENA`), `GPIO 32` (`ENB`), `GPIO 16` (`IN1/IN3`), `GPIO 33` (`IN2/IN4`)
   - Sled: `GPIO 18, 4` + **`KW11` home switch** on `GPIO 35` *(add one `10 kΩ` pull-up resistor between `GPIO 35` and `3.3 V`!)*
   - Required plug-in sensors: **Intake IR** (`GPIO 22`), **Exit IR** (`GPIO 19`), **Hall Tach** (`GPIO 21`), **`5:1` Voltage Module** (`GPIO 34`)
   - **Skip for Pilot #1:** Leave `GPIO 23` (fan), `GPIO 5` (LED), `GPIO 15` (piezo), and `GPIO 36` (rear button) empty — zero firmware changes needed!

---

## 7. Final Mate, Flash & First Court Pilot (~45 min)

![Step 4 — Exact 3D CAD: Finished Flat-Deck Pilot #1 with Proud Rollers, Dual-Sided 0° to -30° Tilt Yoke & Universal Open-Sides Phone Clamp](./renders/pilot_cad_step4_complete.png)

![Step 4 Rear View — Universal 60–92 mm Slotted Phone Clamp, Dual Tilt Yokes, Curved Lock Slot & Upper Rear X-Brace](./renders/pilot_cad_step4_rear.png)

![Step 4 Close-Up — Universal Open-Sides 0° to -30° Tilting Phone Holder (Front, Rear & Empty Clamp)](./renders/pilot_cad_phone_holder_closeup.png)

### Step 4 — Seat Barrel, Dual-Sided `0° .. -30°` Tilt Yoke & Universal Phone Clamp
1. Route barrel wires through the trunnion centerline so they flex gently across `-8° .. +26°`, drop the barrel trunnions into **`pilot_trunnion_block` (×2)**, and bolt down **`trunnion_cap` (×2)**.
2. Slide the **`2× 262 mm`** rear rods into `pilot_mast_foot_rear` and **`2× 183 mm`** front rods into `pilot_mast_foot_front`, lock each with an `M3` pinch screw, and plug the tops into **`pilot_tilt_yoke_left` & `pilot_tilt_yoke_right`** (lock with `M3` pinch screws).
3. Zip-tie or bolt **`pilot_rear_x_brace`** across the upper half of the two rear rods (`+25 mm` clear above the tilted barrel) — zero sideways sway!
4. Mount **`pilot_phone_cage`** between the two side tilt yokes using **4× `M4` thumbscrews** (2 pivot bolts + 2 lower curved-slot locking bolts). Dial any downward pitch from **`0°` to `-30°`** using the engraved `10°` dots (`-15°` is a great starting point!) and tighten all 4 thumbscrews.
5. Stick thin foam/rubber grip tape onto the top & bottom jaws, set **ANY iPhone or Android** (`60–92 mm` tall, any width, `6–18 mm` thick — even in a thick case, with USB-C port & all camera bumps completely clear!) onto the lower shelf, slide **`pilot_phone_top_jaw`** down along the twin `32 mm` rear slots, and tighten both rear `M4` thumbscrews! *(Or skip the printed jaw and bolt any \$8 metal tripod phone clamp straight into the built-in center `1/4"-20` hole!)*

### Step 5 — Flash Firmware & 10-Minute Bench Smoke Test *(No Balls First!)*
1. Flash `ballboy/firmware/` via PlatformIO (`pio run -t upload`).
2. Power on at `0° Park` (`1186 µs`), **now** slip the `14 mm` horn onto the `DS3218` servo and snap in the **`66.0 mm` RC turnbuckle** with the barrel level!
3. Open the Flutter app (**BallBoy tab**) and check all 6 points:
   - [ ] Battery reads **`~11.1–12.6 V`** accurately.
   - [ ] Manual drive nudges **forward / left / right** cleanly (swap drive leads on `MDD3A` if reversed).
   - [ ] Tilt moves smoothly between **`-8° Pickup`**, **`0° Park`**, and **`+26° Launch`** (twist the RC turnbuckle 1 turn if level `0°` is slightly off!).
   - [ ] Pusher sled retracts cleanly in Pickup mode and stops on the `KW11` home switch.
   - [ ] **Close Roll (`1,800 RPM`)** spins **both** flywheels **outward** with live tach RPM; Pickup spins both **inward**.
   - [ ] Feed 1 dry tennis ball → pulls into tube → test **Close Roll** on carpet → aim into a net/curtain for **Return Toss** (`6,500 RPM`, ~11 m 1-bounce)!

### Step 6 — Take It to the Court! (Pilot #1 Test Script)
1. **Park behind the net post** (`~30 cm` clear) so stray rallies can't hit the phone.
2. **Test 1 (Static Net Scoop):** Drop 3 balls against the net tape; tap **Dart / Scoop** — verify clean pickup with zero net snag.
3. **Test 2 (1-Bounce Return):** Stand at the service line / baseline; tap **Ball** on your Apple Watch (or phone) — verify clean 1-ball feed, zero double-feeds, and dial in distance with the **±12% Wind/Damp Trim** slider.
4. **Write down what surprised you on court** — only AFTER Pilot #1 passes, decide which Phase-2 polish upgrades (folding mast, 3-LED bar, piezo chirp, rear Pause button, `5010` fan) are actually worth adding!

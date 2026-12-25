# OP-COURT POCKET Rev 7.1 — Early Pilot #1 Fast-Track Assembly Manual

> **Goal:** Get a real, safe, working 3-ball net ball boy onto a tennis court **in one weekend afternoon (~4.5–5.5 hrs hands-on)** — skipping fancy polish until you prove real pickup, tossing, and phone/Watch control on court!  
> **Parts List:** [`BOM_SHOPPING_LIST.md`](./BOM_SHOPPING_LIST.md) | **Print Files (23 STLs):** [`../cad/stl_rev7/`](../cad/stl_rev7/)

![OP-COURT POCKET Rev 7.1 — Pickup Mode](./renders/op_court_pocket_pickup.jpg)

---

## 1. How We Optimized This for Early Pilot #1 (Speed-to-Court!)

Instead of spending **~12.5 hours** soldering tiny resistors, epoxying 36 loose nuts, and tuning folding hinges before your first court test, Pilot #1 makes **3 smart fast-track calls** *(every shell cutout stays printed so you can bolt on Phase-2 upgrades later without reprinting!)*:

| Decision | What We Do for Pilot #1 | Time Saved | Cost Impact |
|---|---|---:|---:|
| **Skip Phase-2 Extras** | Skip folding mast hinges (bolt mast rigid upright), skip 3-LED bar, 85 dB piezo buzzer, rear Pause button, `5010` fan (for cool test sessions), and optional clear PC guard | **~2.5 hrs** | **-\$13.50** |
| **Swap to Zero-Solder Wiring** | Use a **\$3 ESP32 30-pin screw-terminal shield**, **\$10 MDD3A** screw-terminal drive board (has built-in manual test buttons!), **\$1.50 pre-made 5:1 voltage sensor**, and **\$4 Wago 221 lever-nuts** for the power bus | **~3.0 hrs** | **+\$12.50** |
| **Skip Messy Prep** | Use **\$6 `Ø6 mm` aluminum rod** + mini tubing cutter (zero fiberglass dust), a **\$2 M2 RC adjustable turnbuckle** (zero wire-bending), and **thin tape-wrap snug press-fit** for the M8 flywheel nuts (zero epoxy cure wait!) | **~2.0 hrs** | **+\$4.00** |
| **Net Pilot #1 Result** | **Same core robot on court, ~60% faster build, nearly identical price!** | **~7.5 hrs saved!** | **~\$182–188 all-in** |

---

## 2. Work-Hour Estimate (Hands-On Time vs. Overnight Printing)

![Pilot #1 Work-Hour Estimate & Breakdown](./diagrams/pilot_04_work_hours_plan.png)

| Build Stage | Pilot #1 Fast-Track | Full Solder Build | What You're Doing |
|---|---:|---:|---|
| **1. Rod Cuts, Inserts & Prep** | **0.5 hr** | 1.5 hr | Cut 5 aluminum rod lengths, twist RC turnbuckle to `66.0 mm`, press 10 brass inserts |
| **2. Weighted Flywheels (×2)** | **0.6 hr** | 1.8 hr | Press 18× M8 nuts per wheel (tape-wrapped snug fit), bolt keeper rings, glue 2 tach magnets |
| **3. 3-Ball Barrel, Belts & Sled** | **1.3 hr** | 2.2 hr | Bolt barrel, fit `132 mm` & `528 mm` belts, inverted `RS-390`s, sled motor & 3 barrel sensors |
| **4. Base Pod, Wheels & Tilt Servo** | **0.7 hr** | 1.5 hr | Bolt `CY-16A` steel caster, slide in transverse direct-drive wheels, mount `DS3218` servo |
| **5. Zero-Solder Electronics & Wiring** | **1.1 hr** | 4.0 hr | Snap power bus into Wago 221 lever-nuts, verify `5.00 V`/`6.00 V`, screw leads into ESP32 shield |
| **6. Rigid Mast, Flash & Smoke Test** | **0.8 hr** | 1.5 hr | Bolt mast rigid upright, snap phone holder, flash firmware, run 6-point no-ball bench test |
| **TOTAL HANDS-ON BENCH TIME** | **~5.0 hrs** *(4.5–5.5 h)* | **~12.5 hrs** | **One comfortable Saturday afternoon!** |
| **Unattended 3D Printing** | **~24–26 hrs** | ~28–32 hrs | **5–6 Bambu X1C plates** (run Plates 1 & 3 overnight!) |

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

### Step 1 — Cut the 5 Rods, Prep Tilt Link & Press Inserts *(30 min)*
1. Cut **ONE `Ø6 mm × 1.2 m` aluminum rod** with a mini tubing cutter into **5 straight pieces** (`918 mm` used, `282 mm` spare):
   - **1× `306 mm`** (barrel top spine rod)
   - **2× `185 mm`** (rear mast legs)
   - **2× `121 mm`** (front mast legs)
2. Twist your **\$2 M2 RC adjustable turnbuckle** to **`66.0 mm` exact hole-to-hole** (no wire bending!).
3. Press **`M3 × 5 × 4.6 mm` brass heat-set inserts** (`~215 °C` PETG / `~245 °C` ASA) into:
   - `base_pod` (6 lid bosses + 4 barrel trunnion bosses = `10×`)
   - `barrel_front` / `barrel_rear` mating flanges + `phone_z14_mast_adapter` (`2×`).

### Step 2 — Build & Match the Two Weighted Flywheels *(35 min)*
1. Stack **3 steel M8 hex nuts** (`18` nuts per wheel = `93.6 g` steel) and wrap **1 thin turn of masking/electrical tape** around each 3-nut stack if loose, then press firmly into each of the 6 pockets of `spoked_wheel_tpu`. *(Zero epoxy mess or cure wait for Pilot #1! Once proven on court, you can optionally dab epoxy in Phase 2.)*
2. Weigh both wheels on a `0.1 g` scale — swap nuts between wheels so they match within **`0.1–0.2 g`**.
3. Bolt **`sleeve_keeper_ring`** onto each wheel face (`3× M3 × 10` bolts) to lock all 18 nuts solidly.
4. Superglue **2 tiny `Ø4 × 2 mm` magnets 180° apart** on the left flywheel hub (for the speed sensor).
5. Press **`4× 608-2RS`** bearings into the intake cowls and slide in the **`2× Ø8 × 60 mm` D-flat shafts** with a **`16T GT2` (Ø8 mm bore)** pulley on the bottom end of each shaft.

### Step 3 — Assemble the 3-Ball Barrel, Belts & Motorized Sled *(1.3 hr)*
1. Bolt `barrel_front` and `barrel_rear` together cleanly; roll a tennis ball through by hand to confirm zero seam snag.
2. Drop **`pusher_sled`** onto the top track and slide the **`306 mm` aluminum spine rod** through both end brackets and sled bushings. Confirm effortless one-finger sliding.
3. Mount the **`JGA25-370 300 RPM`** sled motor on the `-Y` left side of `barrel_front`, fit **`2× 20T GT2`** pulleys + **`528 mm GT2`** belt clamped into the sled grip slot, and mount the **`KW11` home limit switch** at the rear stop so the sled flag clicks it cleanly.
4. Seat both **`RS-390`** launcher motors **inverted** inside `intake_cowl_lower_left/right` with **`16T GT2` (Ø2.3 mm bore)** pulleys, loop the **`2× 132 mm GT2`** belts onto the flywheel pulleys, and bolt down `intake_cowl_upper_left/right`. Spin both wheels by hand to confirm zero rub.
5. Mount the **3 required barrel sensors** (intake IR beam just behind flywheels, exit IR beam just ahead of flywheels, `SS41` Hall sensor facing the left flywheel magnets).
6. Snap **`funnel_tpu`** onto the barrel mouth and bolt on the flared 2-link wings (`wing_link1_tpu` + `wing_link2_tpu`, `M3 × 42` bolts + PTFE washers).

### Step 4 — Assemble the Base Pod, Direct-Drive Wheels & Tilt Servo *(40 min)*
1. Bolt the sealed steel **`CY-16A`** rear ball caster into the bottom rear pocket of `base_pod` (`2× M3` thru-bolts, `38 mm` spacing).
2. Slide both **`JGA25-370 1000 RPM`** wheel motors transversely into the front cheek bays, bolt faceplates flush to the outer walls (`2× M3`, `17 mm` pitch), and press **`drive_wheel` (×2)** directly onto the D-flat shafts.
3. Bolt the **`DS3218 20 kg`** tilt servo into the rear bay (`49.5 mm` pitch). **Wait until Step 6 (powered at `0° Park`) before attaching the `14 mm` horn and `66.0 mm` RC turnbuckle!**

---

## 6. Zero-Solder Electronics & Wiring (~1.1 Hours)

![Zero-Solder Pilot #1 Wiring & Power Bus Schematic](./diagrams/pilot_03_wiring_schematic.png)

### Step 5 — Snap Together the Power Bus & Screw-Terminal Signals
1. **Power safety chain (`20 AWG` silicone wire):** Wire `3S 18650 XT60` pigtail → **`15 A` mini blade fuse** → **Main Rocker E-Stop Switch** → **Wago 221 5-port lever-nut (`+11.1 V`)**. Tie battery `-` to a second **Wago 221 5-port lever-nut (`GND`)**.
2. **Snap power feeds into the two Wago buses:**
   - `XY-160D` launcher driver (`+11.1 V` / `GND` screw terminals)
   - `MDD3A` dual wheel driver (`+11.1 V` / `GND` screw terminals) — *press its built-in manual test buttons right now to verify both front wheels spin smoothly!*
   - `DRV8871` sled driver (`VM` / `GND`, `R_ILIM = 120 kΩ` → `0.53 A` cap)
   - `6 V 5 A` buck converter & `5 V 3 A` buck converter
3. **MANDATORY MULTIMETER CHECK:** Flip power ON *(with ESP32 & servo UNPLUGGED!)* and verify **`6.00 V`** on the servo buck and **`5.00 V`** on the logic buck. Flip power OFF.
4. **Connect motors:**
   - **Left & Right `RS-390` → `XY-160D`:** **PHYSICALLY REVERSE MOTOR B (`+` / `-`) LEADS** so both flywheels spin outward together!
   - **Left & Right `JGA25-370 1000 RPM` → `MDD3A`** screw terminals.
   - **Sled `JGA25-370 300 RPM` → `DRV8871`** motor outputs.
   - **`DS3218` servo** power → **`6.00 V` buck** (NOT 5 V!), signal → `GPIO 17`.
5. **Screw signal wires into the `\$3` ESP32 Screw-Terminal Breakout Shield** (following the color-coded diagram above):
   - Drive (`MDD3A`): `GPIO 25, 26` (Left) and `GPIO 27, 14` (Right)
   - Launcher (`XY-160D`): `GPIO 13` (`ENA`), `GPIO 32` (`ENB`), `GPIO 16` (`IN1/IN3`), `GPIO 33` (`IN2/IN4`)
   - Sled (`DRV8871`): `GPIO 18, 4` + **`KW11` home switch** on `GPIO 35` *(include one `10 kΩ` pull-up resistor between `GPIO 35` and `3.3 V`!)*
   - Required sensors: **Intake IR** (`GPIO 22`), **Exit IR** (`GPIO 19`), **Hall Tach** (`GPIO 21`), **`5:1` Voltage Module** (`GPIO 34`)
   - **Skip for Pilot #1:** Leave `GPIO 23` (fan), `GPIO 5` (LED), `GPIO 15` (piezo), and `GPIO 36` (rear button) empty — zero firmware changes needed!

---

## 7. Final Mate, Flash & First Court Pilot (~50 min)

![OP-COURT POCKET Rev 7.1 — Launch Mode](./renders/op_court_pocket_launch.jpg)

### Step 6 — Seat Barrel, Rigid Mast & Phone Clamp
1. Route barrel wires right through the trunnion centerline (so they flex gently across `-8° .. +26°`), seat the barrel, and bolt on **`trunnion_cap` (×2)** + **`pod_lid_u`** (`6× M3 × 10`).
2. Assemble the **rigid Pilot #1 mast**: insert the `2× 185 mm` rear rods and `2× 121 mm` front rods into the base yokes and top crossbar, tighten bolts snug (and add 2 diagonal zip-ties if you skipped `x_brace_printed` for instant zero-wobble stiffness!).
3. Clamp **`phone_z14_mast_adapter`**, bolt **`phone_z14_skeleton_frame`**, and clip on **`phone_z14_sun_brim`**. Snap your phone straight into the side spring-latch!

### Step 7 — Flash Firmware & 10-Minute Bench Smoke Test *(No Balls First!)*
1. Flash `ballboy/firmware/` via PlatformIO (`pio run -t upload`).
2. Power on at `0° Park` (`1186 µs`), **now** slip the `14 mm` horn onto the `DS3218` servo and clip in the **`66.0 mm` RC turnbuckle** with the barrel level!
3. Open the Flutter app (**BallBoy tab**) and check all 6 points:
   - [ ] Battery reads **`~11.1–12.6 V`** accurately.
   - [ ] Manual drive nudges **forward / left / right** cleanly (swap drive leads on `MDD3A` if reversed).
   - [ ] Tilt moves smoothly between **`-8° Pickup`**, **`0° Park`**, and **`+26° Launch`** (twist the RC turnbuckle 1 turn if level `0°` is slightly off!).
   - [ ] Pusher sled retracts cleanly in Pickup mode and stops on the `KW11` home switch.
   - [ ] **Close Roll (`1,800 RPM`)** spins **both** flywheels **outward** with live tach RPM; Pickup spins both **inward**.
   - [ ] Feed 1 dry tennis ball → pulls into tube → test **Close Roll** on carpet → aim into a net/curtain for **Return Toss** (`6,500 RPM`, ~11 m 1-bounce)!

### Step 8 — Take It to the Court! (Pilot #1 Test Script)
1. **Park behind the net post** (`~30 cm` clear) so stray rallies can't hit the phone.
2. **Test 1 (Static Net Scoop):** Drop 3 balls against the net tape; tap **Dart / Scoop** — verify clean pickup with zero net snag.
3. **Test 2 (1-Bounce Return):** Stand at the service line / baseline; tap **Ball** on your Apple Watch (or phone) — verify clean 1-ball feed, zero double-feeds, and dial in distance with the **±12% Wind/Damp Trim** slider.
4. **Write down what surprised you on court** — only AFTER Pilot #1 passes, decide which Phase-2 polish upgrades (folding mast, 3-LED bar, piezo chirp, rear Pause button, `5010` fan) are actually worth adding!

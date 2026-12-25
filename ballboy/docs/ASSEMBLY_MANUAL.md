# OP-COURT POCKET Rev 7.1 — Step-by-Step Build & Assembly Manual

> **Build Target:** OP-COURT POCKET Rev 7.1 (`2.26 kg` empty / `2.64 kg` loaded, `380 × 261 × 190 mm` folded, `~$179–183` all-in).  
> **Parts List:** [`BOM_SHOPPING_LIST.md`](./BOM_SHOPPING_LIST.md) | **Print Files (23 STLs):** [`../cad/stl_rev7/`](../cad/stl_rev7/)

---

## Before You Start — Tools & Supplies
- **2.0 mm & 2.5 mm hex drivers** (for M2.5 / M3 bolts) + small needle-nose pliers
- **Soldering iron** + brass heat-set insert tip + lead-free solder + heat-shrink tubing
- **Digital multimeter** *(mandatory — verify 5.00 V and 6.00 V converters BEFORE plugging in the ESP32!)*
- **5-minute epoxy** (for potting the M8 flywheel weight nuts) + **digital gram scale** (`0.1 g` resolution for balancing the two flywheels)
- **Fine hacksaw or Dremel** + dust mask *(for cutting the single `Ø6 mm` fiberglass rod — cut outdoors or over a vacuum!)*
- **Small zip-ties** (`2.5 mm` wide) + superglue/CA glue (for sun brim & fan ring if desired)

---

## Part 1 — 3D Printing Plate Plan (Bambu Lab X1 Carbon)

Every piece fits inside a `245 × 245 mm` usable X1C bed (`<= 240 mm` max part) with `>= 6 mm` spacing.  
Across **23 STL files**, you will print **31 individual pieces** (30 if skipping the optional clear phone shield):

- **7 plates total** for the signature **2-color TPU** look (Black tires/flywheels + Safety-Orange funnel/wings).
- **6 plates total** if you print all 9 flexible TPU parts in **one single color**.
- **Recommended slicer settings:** `0.4 mm` nozzle, `0.20 mm` layer height, **4 walls**, **25% gyroid infill**.
  - **PETG or ASA** for Plates 1–5 *(ASA preferred if leaving the robot in a hot summer car trunk)*.
  - **TPU 90A or 95A** for Plates 6–7 — **ALWAYS feed TPU from the rear external spool, NEVER through the AMS!**

| Plate | Material | Parts to Place on Plate (with Qty) | Supports Needed? |
|---|---|---|---|
| **Plate 1** | Chalk-White PETG / ASA | `barrel_front` (×1), `barrel_rear` (×1), `intake_cowl_upper_left` (×1), `intake_cowl_upper_right` (×1), `phone_z14_sun_brim` (×1) | **Tree Supports (build plate only)** on `barrel_front` motor pocket & tiny edge on upper cowls; `barrel_rear` & `sun_brim` are support-free |
| **Plate 2** | Chalk-White PETG / ASA | `phone_z14_skeleton_frame` (×1), `phone_z14_fan_ring` (×1), `intake_cowl_lower_left` (×1), `intake_cowl_lower_right` (×1), `phone_z14_pc_guard` *(×1, optional)* | **Tree Supports (build plate only)** on phone holder parts; lower cowls are support-free |
| **Plate 3** | Charcoal PETG / ASA | `base_pod` (×1, `240 × 192 mm`), `x_brace_printed` (×2), `lock_stay_printed` (×2) | **ZERO supports** — all flat on bed |
| **Plate 4** | Charcoal PETG / ASA | `pod_lid_u` (×1, `240 × 192 mm` — includes rear button hole & piezo grille) | **ZERO supports** — flat 3 mm plate |
| **Plate 5** | Charcoal PETG / ASA | `phone_z14_mast_adapter` (×1), `pusher_sled` (×1), `sleeve_keeper_ring` (×2), `trunnion_cap` (×2) | **ZERO supports** — all flat on bed |
| **Plate 6** | Black **TPU 90A/95A** *(ext. spool)* | `drive_wheel` (×2), `spoked_wheel_tpu` (×2) | **ZERO supports** |
| **Plate 7** | Safety-Orange **TPU 90A/95A** *(ext. spool)* | `funnel_tpu` (×1), `wing_link1_tpu` (×2), `wing_link2_tpu` (×2) | **ZERO supports** *(or combine Plates 6 & 7 onto 1 single TPU plate if using 1 color!)* |

> **Smart Day-1 Bench Test Shortcut (~3 hours of printing):** Before printing all 7 plates, print just `spoked_wheel_tpu` (×2), `sleeve_keeper_ring` (×2), `barrel_front`, `intake_cowl_lower/upper`, and `pusher_sled` first. Test flywheel balance, noise, wet-ball sled feed, and battery voltage sag on your desk before committing filament to the rest!

---

## Part 2 — Step-by-Step Mechanical Assembly

### Step 1 — Cut the Fiberglass Rod & Bend the Tilt Wire
Cut **ONE `Ø6 mm × 1.2 m`** hardware-store fiberglass rod into **5 straight pieces** (`918 mm` total — `282 mm` spare):
1. **1× `306 mm`** — Barrel top spine rod (guides the pusher sled)
2. **2× `185 mm`** — Rear folding mast legs (left & right)
3. **2× `121 mm`** — Front folding mast legs (left & right)

*(Tip: wrap masking tape around each cut mark before sawing so the fiberglass doesn't splinter, and sand the cut ends smooth.)*

Next, cut and bend **`Ø2 mm` steel music wire** into a **Z-bend pushrod** measuring **`66.0 mm` exact center-to-center** between the two end pins. This links the tilt servo horn to the rear of the barrel.

---

### Step 2 — Install Brass Heat-Set Inserts (`M3 × 5 × 4.6 mm`)
Set your soldering iron to `~210–220 °C` (PETG) or `~245 °C` (ASA) and press inserts flush and straight into the `Ø4.0 mm` bosses:
- **`base_pod` (10 inserts total):**
  - **6×** top lid screw bosses (2 rear + 4 side cheek bosses)
  - **4×** trunnion cap bosses (2 left + 2 right around the barrel pivot saddles)
- **`barrel_front` & `barrel_rear`:** mating flange holes and cowl mounting bosses.
- **`phone_z14_mast_adapter`:** `2×` rear phone-holder mounting bosses.

---

### Step 3 — Build & Static-Balance the Weighted Flywheels (Critical!)
This step is what gives OP-COURT POCKET its smooth 11 m toss **without shaking the phone camera**:
1. Take both **`spoked_wheel_tpu`** wheels and **36× steel M8 hex nuts** (`18` nuts per wheel = `3` nuts stacked in each of the `6` hex pockets).
2. Mix a small batch of 5-minute epoxy and lightly coat the walls of all 6 pockets so the nuts can never rattle loose at 6,500 RPM.
3. Press **3 stacked M8 nuts** firmly to the bottom of each pocket.
4. **Static balance check:** Weigh each completed wheel on a `0.1 g` scale — swap individual nuts if needed so both wheels weigh within `0.1 g` of each other, and spin each wheel freely on an `Ø8 mm` shaft in a `608` bearing; if one side consistently drops to the bottom, add a tiny drop of epoxy on the opposite pocket before curing.
5. Lock the nuts in place by bolting one **`sleeve_keeper_ring`** onto each wheel face (`3× M3 × 10` bolts).
6. Press **`4× 608-2RS`** bearings into the upper and lower pockets of the left/right intake cowls, and slide the two **`Ø8 × 60 mm` D-flat shafts** through each flywheel with a **`16T GT2` (Ø8 mm bore)** pulley on the bottom end of each shaft.

---

### Step 4 — Assemble the 3-Ball Barrel, Launcher Motors & Pusher Sled
1. **Join the barrel halves:** Bolt `barrel_front` and `barrel_rear` together cleanly, confirming a tennis ball rolls smoothly inside with zero lip or snag.
2. **Slide in the spine & pusher sled:** Place **`pusher_sled`** over the top track slot and slide the **`306 mm` fiberglass spine rod** through both barrel end brackets and the sled's linear bushings. Confirm the sled slides effortlessly end-to-end by hand with zero binding.
3. **Install the motorized sled drive (`-Y` left side of barrel):**
   - Bolt the **`JGA25-370 12 V 300 RPM`** gearmotor onto the `-Y` side bracket of `barrel_front`.
   - Fit **`2× 20T GT2` pulleys** (one on the motor shaft at the front, one idler at the rear) and loop the **`528 mm GT2`** belt cleanly around both pulleys, clamping the belt teeth into the `pusher_sled` belt grip slot.
   - Mount the **`KW11` home limit switch** at the rear stop pocket so the sled's side flag clicks the switch cleanly when fully retracted.
4. **Install the inverted launcher motors & belts:**
   - Seat the two **`RS-390`** motors **inverted** inside the lower cowl recesses (`intake_cowl_lower_left/right`) so their shafts point upward into the belt bay, and fit a **`16T GT2` (Ø2.3 mm bore)** pulley on each motor shaft.
   - Loop the two **`132 mm GT2`** belts between each `RS-390` pulley and its flywheel shaft pulley, then bolt on `intake_cowl_upper_left/right` so the upper `608` bearings seat cleanly.
   - Spin both flywheels by hand — confirm zero rubbing against the cowl walls.
5. **Install the barrel sensors & orange front intake:**
   - Seat the **intake IR beam** (just behind the pinch wheels), **exit IR beam** (just ahead of the pinch wheels), and **Hall speed sensor** (reading 2 small magnets glued 180° apart on the left flywheel hub).
   - Snap **`funnel_tpu`** onto the front mouth of the barrel.
   - Assemble the left and right ski-tip wings (`wing_link1_tpu` + `wing_link2_tpu`) using **`M3 × 42` bolts + PTFE washers** so the wings pivot smoothly to fold flat and flare outward (`248 mm` tip-to-tip) when open.

---

### Step 5 — Build the Base Pod, Direct-Drive Wheels & Tilt Servo
1. **Rear caster:** Drop the sealed steel **`CY-16A`** ball-transfer caster into the bottom rear pocket of `base_pod` and secure with `2× M3` thru-bolts (`38 mm` spacing).
2. **Transverse direct-drive wheels (zero bevel gears!):**
   - Slide both **`JGA25-370 12 V 1000 RPM`** gearmotors sideways into the front cheek bays (`X = +100 mm`) through the internal tail-support rings.
   - Bolt each motor faceplate flush to the outside cheek wall (`2× M3` bolts, `17 mm` pitch).
   - Press each TPU **`drive_wheel`** straight onto its motor's D-flat shaft (`1.5 mm` clear of the outer pod wall).
3. **Tilt servo (`DS3218 20 kg`):**
   - Bolt the `DS3218` servo sideways into the rear bay mounting bosses (`49.5 mm` pitch).
   - **STOP — DO NOT ATTACH THE SERVO HORN YET!** You will power the servo at `0° Park` (`1186 µs`) during Step 6/8 before locking on the `14 mm` horn and `66.0 mm` Z-bend pushrod so it never slams past its end stops!

---

## Part 3 — Electronics & Wiring (Safe Bench Order!)

### Component Placement Inside `base_pod`
- **Left cheek cavity:** Spot-welded **`3S 18650 XT60`** battery pack (`20 A` BMS built-in), `2× DRV8871` drivers (Left Drive + Sled), `6 V 5 A` servo buck, `5 V 3 A` logic buck, and **`ESP32-WROOM-32` DevKit**.
- **Right cheek cavity:** `1× DRV8871` driver (Right Drive) + main power rocker switch + inline `15 A` mini blade fuse + `56 kΩ / 10 kΩ` battery voltage divider.
- **Rear bay:** **`XY-160D`** dual launcher MOSFET driver + `DS3218` tilt servo.
- **Top lid (`pod_lid_u`):**
  - Nut-mount the **`12 mm` waterproof `PAUSE / CLEAR JAM` push-button** in the rear-left hole.
  - Zip-tie the **`5 V` `85 dB` active piezo buzzer** facing straight upward under the rear acoustic grille.

### Step 6A — Power Rails First (Multimeter Gate!)
1. Wire the battery `XT60` pigtail → **`15 A` inline blade fuse** → **main power rocker switch** → main `11.1 V` power bus (`20 AWG` silicone wire).
2. Feed the `11.1 V` bus to:
   - `XY-160D` power input (`+11.1 V` / `GND`)
   - All `3× DRV8871` motor drivers (`VM` / `GND`)
   - `6 V 5 A` buck input → **verify `6.00 V` on multimeter** → feeds ONLY `DS3218` tilt servo!
   - `5 V 3 A` buck input → **verify `5.00 V` on multimeter** → feeds `ESP32` `VIN/5V`, IR sensors, Hall sensor, `5010` fan, 3-LED bar, and piezo buzzer!
3. Connect **all `GND` rails together** into one solid common ground.
4. Set `DRV8871` current-limit resistors (`R_ILIM`):
   - **Left & Right drive drivers:** `29 kΩ` (`2.2 A` motor limit)
   - **Pusher sled driver:** `120 kΩ` (`0.53 A` / `~32 N` gentle ball-safe cap)

### Step 6B — Exact ESP32 Pinout Map (Zero Collisions Verified by CI!)

| Subsystem | Part / Signal | ESP32 GPIO | Wiring Note |
|---|---|---:|---|
| **Left Drive Wheel** | `DRV8871` #1 (`IN1 / IN2`) | `25`, `26` | `R_ILIM = 29 kΩ` (`2.2 A`) |
| **Right Drive Wheel** | `DRV8871` #2 (`IN1 / IN2`) | `27`, `14` | `R_ILIM = 29 kΩ` (`2.2 A`) |
| **Launcher Flywheels** | `XY-160D` (`ENA`, `ENB`, `IN1/IN3`, `IN2/IN4`) | `13`, `32`, `16`, `33` | **Physically reverse Motor B leads** so both wheels spin outward together for toss! |
| **Barrel Tilt Servo** | `DS3218 20 kg` signal | `17` | Powered from **`6 V 5 A` buck** (NOT 5 V!) |
| **Pusher Sled Motor** | `DRV8871` #3 (`IN1 / IN2`) | `18`, `4` | `R_ILIM = 120 kΩ` (`0.53 A`) |
| **Sled Home Switch** | `KW11` microswitch | `35` | Input-only — add **external `10 kΩ` pull-up to `3.3 V`**, switch closes to `GND` |
| **Phone Cooling Fan** | `5010` `5 V` fan MOSFET gate | `23` | Active-HIGH logic MOSFET |
| **Intake / Exit IR** | Break-beam receivers | `22`, `19` | Internal pull-up, `LOW` when ball blocks beam |
| **Wheel Speed Tach** | `SS41` Hall sensor | `21` | `2` pulses per revolution on left flywheel |
| **Battery Voltage** | `56 kΩ` (to `Vbat`) / `10 kΩ` (to `GND`) divider | `34` | Input-only ADC (`12.6 V` → `1.91 V`) |
| **12 m 3-LED Status Bar** | Plain `5 V` LED strip MOSFET gate | `5` | Active-HIGH logic MOSFET (`5 V` supply) |
| **85 dB Chirp Buzzer** | `5 V` active piezo buzzer | `15` | Active-HIGH (`+` to GPIO 15 or via small transistor, `-` to `GND`) |
| **Rear Pause / Clear Jam** | `12 mm` waterproof push-button | `36` (`VP`) | Input-only — add **external `10 kΩ` pull-up to `3.3 V`**, button closes to `GND` |

---

## Part 4 — Final Mechanical Assembly (Barrel, Mast & Phone Mount)

### Step 7 — Seat the Barrel, Lid & Folding Mast
1. **Route barrel wires neatly** along the barrel underside right through the pivot centerline so they flex gently without stretching when the barrel tilts from `-8°` to `+26°`.
2. **Seat the barrel trunnions** into the `base_pod` pivot saddles and bolt down both **`trunnion_cap`** pieces (`4× M3 × 12` bolts into heat-set inserts).
3. **Bolt on `pod_lid_u`** (`6× M3 × 10` bolts) after double-checking no wires are pinched under the lid edges.
4. **Assemble the folding mast:**
   - Insert the **`2× 185 mm` rear rods** and **`2× 121 mm` front rods** into the printed pivot knuckles and bolt the mast bases into the `base_pod` rear and front yokes (`M4` pivot pins/bolts).
   - Snap on **`x_brace_printed` (×2)** across the rear legs (eliminates side-to-side wobble) and **`lock_stay_printed` (×2)** (locks the mast rigid when upright, flips flat when folding).
5. **Attach the shared `Rev Z14d` phone mount & 3-LED status bar:**
   - Clamp **`phone_z14_mast_adapter`** onto the top mast crossbar.
   - Bolt **`phone_z14_skeleton_frame`** to the adapter (`2× M3` bolts).
   - Attach **`phone_z14_sun_brim`** on top and **`phone_z14_fan_ring`** with the **`5010` `5 V` silent fan** dead-center behind the phone's processor.
   - Zip-tie the **plain `5 V` 3-LED status bar** onto the front court-facing ledge of `phone_z14_sun_brim` and tuck its 2-wire cable through the rear-left brim notch straight down the left mast leg into `pod_lid_u`.
   - *(Optional for live rallies)* Slide a `158 × 78 × 3.0 mm` clear polycarbonate sheet into **`phone_z14_pc_guard`** and snap it over the phone frame.

---

## Part 5 — Flash Firmware & 5-Minute Smoke-Test (No Balls First!)

1. **Flash ESP32 firmware:** From `ballboy/firmware/`, build and upload with PlatformIO (`pio run -t upload`). *(For your very first test on USB power without the battery connected, you can flash the USB bench environment first.)*
2. **Verify `0°` Tilt Before Linking Pushrod:** Power on the robot with the barrel level (`0°`). The `DS3218` servo moves to its Park angle (`1186 µs`). Now slip on the `14 mm` horn and connect the **`66.0 mm` Z-bend pushrod** between the horn and rear barrel lever.
3. **Run the 6-Point Bench Checklist (Open Flutter App → BallBoy Tab):**
   - [ ] **Battery voltage** reads accurately (`~11.1–12.6 V` on a fresh `3S 18650` pack).
   - [ ] **Rear Pause / Clear Jam button** chirps the piezo and toggles the status LED bar cleanly (confirm pressing the sled home switch does NOT trigger Pause!).
   - [ ] **Tilt check:** Command Pickup (`-8°`), Park (`0°`), and Launch (`+26°`) — barrel moves smoothly in `~0.45 s` with zero mechanical binding.
   - [ ] **Pusher sled check:** Command Pickup — sled retracts smoothly until it clicks the `KW11` home switch and stops cleanly.
   - [ ] **Flywheel direction check (keep hands clear!):** Tap **Close Roll** first (low speed, `1,800 RPM`) — confirm **both** flywheels spin **outward** toward the front mouth and the speed sensor reports live RPM. Tap Pickup — confirm both spin **inward** (`1,150 RPM`).
   - [ ] **First ball test:** Feed 1 dry tennis ball in Pickup mode → confirm it pulls cleanly into the tube and ball count increments to `1`. Aim into a soft curtain/net and tap **Close Roll**, then **Return Toss** (`6,500 RPM`, ~11 m 1-bounce)!

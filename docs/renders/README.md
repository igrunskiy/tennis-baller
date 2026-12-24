# TennisBot — Current Design Gallery (`OP-COURT 01` · `v5.1 Rev Z15` · Team-Audited Prototype #1)

Ultra-compact **TennisBot `v5.1 Rev Z15`** (`~$470` DIY — see [`docs/BOM_SHOPPING_LIST.md`](../BOM_SHOPPING_LIST.md)): **whisper-quiet tucked hub wheels + Dual Mini VESC**, **reversible `25GA-370` roller gearmotor** (`DRV8871` reverse-unjam safe), **proven `1.5"` soft-rubber front casters** in sleek beveled domes, **smooth wipe-clean deck, chute, hood & tapered `78 → 60 mm` fence-proof wings** (honeycomb kept only on the upper tower), **rim-level padded Ballport carry loops** (no 69 cm goalposts!), **lean 4-sensor stack** (zero sun-blind lasers or rain-exposed wing pods), and a **`~41 g` flip-proof phone clamp** with a `+3 mm` raised OLED screen rim, **centered `50 mm` quiet fan**, 1-second right-side snap-latch, and auto-smart USB-C charging (`OFF >35%` in hot sun).

👉 **[View All Live Animations (1-Piece Fold + Basket Lift-Out + How Balls Fill + Net-Glide Arch + Wings)](animations.md)**

---

## 1. Photorealistic Court Photos (`OP-COURT 01 Rev Z15`)

### Court-Ready Open Mode (Smooth Tapered 78→60 mm Wings + Rim-Level Carry Loops + Centered 50 mm Fan!)
The deck ends right behind the Tourna Ballport 80 — no awkward rear tail, no sky-high wire handles, no side walls.

![OP-COURT 01 Rev Z15 Open](images/op_court_01_rev_z_open.jpg)

### Rear View (Stubby Clean Back + Open Touchscreen)
Moving the battery and electronics to the sides leaves the rear completely clean, while the rounded white sun brim shades the tilted OLED touchscreen from overhead sun.

![OP-COURT 01 Rev Z14d Rear](images/op_court_01_rev_z9_rear.jpg)

### Macro Close-Up: Ultra-Light Skeleton Phone Clamp, Centered `50 mm` Fan Ring & 1-Second Snap-Latch Lock
All 3 rear iPhone Pro cameras sit 100% open under the thin rounded (`R12`) white sun-cap brim, the bare **centered `50 mm` (`5010`) quiet fan ring** stands `5 mm` off the hot back glass with wide-open air on all 4 sides, a **springy right-side snap-latch tab** clicks shut behind the phone so it stays locked even in a flip-over, and a right-angle USB-C cable charges it on the left.

![OP-COURT 01 Rev Z14d Phone Mount Close-Up](images/op_court_01_rev_z13h_phone_closeup.jpg)

### 1-Piece Fold & Car-Trunk Mode (`~9.5 lb` Empty Chassis!)
Lift out the basket (it stays 100% full of 65 balls in your trunk!), pop off the phone cradle (2 thumbscrews), pull 2 front lock pins to fold the **entire front pickup + cheeks + roller + motor + rigid GT2 belt + tower + net arch backward as ONE solid unit**, then pull 2 quick-pins to tip both `60 mm` curved white wings on-edge **inside the two empty side channels** right along the folded tower, and lock `Wing → Tower → Wing` together with one orange Velcro carry handle. **Zero belts cross any hinge, zero loose parts, zero added size — `18.8" × 14.2" × 9.3"`!**

![OP-COURT 01 Rev Z13h 1-Piece Fold Carry](images/op_court_01_rev_z_carry.jpg)

### Lift It Out — Straight Up, Nothing in the Way
Grab both handles and lift. The small soft rubbery flap at the back of the white hood bends out of the way and springs back flat.

![OP-COURT 01 Lift-Out](images/op_court_01_rev_z8_liftout.jpg)

### Standing Practice Feeding Hopper (`29.5"` Stock Tourna Ballport 80)
Flip the stock wire handles down into legs and feed balls from waist height while the empty robot sits parked behind it.

![OP-COURT 01 Standing Ballport 80](images/op_court_01_rev_z_hopper.jpg)

---

## 2. Exact 3D CAD Reference (`cad/v10_v51_curvestrap.scad`)

| Court-Ready Open Mode | Rear View (Direct Tower Phone Mount) | Lift-Out Animation |
| :---: | :---: | :---: |
| ![3D CAD Open](images/rev_z_cad_open.png) | ![3D CAD Rear](images/rev_z8_cad_rear.png) | ![Lift-out](images/rev_z8_liftout.gif) |

| Standing Ballport 80 | 2-Piece Carry / Trunk Mode | Deck From Above (Side Power Bays + Honeycomb) |
| :---: | :---: | :---: |
| ![3D CAD Standing Hopper](images/rev_z_cad_hopper.png) | ![3D CAD Carry Chassis](images/rev_z_cad_carry.png) | ![3D CAD Deck Top](images/rev_z8_cad_deck_top.png) |

---

## 3. Exact 1:1 Size Check — Robot vs. Standard 30" 6-Racket Tennis Bag

| Dimension | **TennisBot `Rev Z13b`** | **Standard 6-Racket Tennis Bag** | Difference |
| :--- | :---: | :---: | :--- |
| **Length (Open / Carry)** | **`24.6"`** open / **`18.8"`** carry (`9.3"` tall!) | **`30.0"`** | **5.4"–11.2" shorter** than the bag! |
| **Robot Width (Basket Width)** | **`14.2"`** (`360 mm`) / **`9.0"`** Ballport | **`10.5"`** (`267 mm`) | zero side walls, zero wheel guards |
| **Autonomous Fill** | **`~55–62` level / `~70` heaped** | — | Off-the-shelf **\$39 Amazon Tourna Ballport 80** |
| **Carry Split (2-Piece)** | **`~9.5 lb` chassis + `~11 lb` full Ballport** | — | Featherweight 2-piece lift, fits any sedan trunk |

| Top-Down 1:1 Footprint vs. 30" Bag | Side-by-Side Size Summary |
| :---: | :---: |
| ![Top-down vs bag](images/true_scale_vs_bag_top.png) | ![Size summary vs bag](images/true_scale_vs_bag_34.png) |

### Fold-Down Tower + Slide-In Wings Animation (`Rev Z12`)

![Rev Z12 fold animation](images/rev_z11_fold_anim.gif)

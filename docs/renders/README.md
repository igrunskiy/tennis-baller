# TennisBot — Current Design Gallery (`OP-COURT 01` · `v5.1 Rev Z9` · Honeycomb Lightweight + No Mast Bar)

Ultra-light **TennisBot `v5.1 Rev Z9`** design — **hexagonal honeycomb mesh** across the flat `3 mm` deck, elevator tower plates, chute back wall, front hood slope, and lower cheeks; **NO separate phone holder bar or side diagonal braces** (the white phone cradle bolts straight onto the top of the tower!); rear wheels tucked into rounded deck slots (zero side walls, zero wheel guards); and the **\$39 Amazon Tourna Ballport 80** lifts straight up by its own stock handles with nothing in the way.

👉 **[View All Live Animations (Basket Lift-Out + How Balls Fill + Net-Glide Arch + Wings)](animations.md)**

---

## 1. Photorealistic Court Photos (`OP-COURT 01 Rev Z9`)

### Court-Ready Open Mode (Honeycomb Frame + Phone Bolted Straight to Tower)
Zero separate mast poles, zero diagonal brace rods, zero side walls. The phone sits right on top of the white hood roof, and the Tourna Ballport lifts straight out by its stock handles.

![OP-COURT 01 Rev Z9 Open](images/op_court_01_rev_z_open.jpg)

### Rear View (Direct Tower Phone Bracket + Honeycomb Tower & Deck)
A tiny bolt-on angled bracket (`18 g`) locks the phone cradle onto the top of the tower with 2 thumbscrews. The electronics box across the back stays sealed to keep rain and clay dust out.

![OP-COURT 01 Rev Z9 Rear](images/op_court_01_rev_z9_rear.jpg)

### 2-Piece Carry & Car-Trunk Mode (`~9.6 lb` Empty Chassis!)
Lift out the basket, pop off the phone cradle (2 thumbscrews, 3 seconds), and nest the curved white front wings inside the honeycomb deck bay.

![OP-COURT 01 Rev Z9 2-Piece Carry](images/op_court_01_rev_z_carry.jpg)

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

| Standing Ballport 80 | 2-Piece Carry / Trunk Mode | Deck From Above (Honeycomb Mesh) |
| :---: | :---: | :---: |
| ![3D CAD Standing Hopper](images/rev_z_cad_hopper.png) | ![3D CAD Carry Chassis](images/rev_z_cad_carry.png) | ![3D CAD Deck Top](images/rev_z8_cad_deck_top.png) |

---

## 3. Where `Rev Z9` Saved Weight (Est. **`~0.65 kg` / `~1.4 lb`** Lighter Than Z8!)

| Change | Cut Volume | Approx. Saving |
| :--- | :---: | :---: |
| Honeycomb flat deck (3 mm composite, solid rim/beams/wheel rings) | −79 cm³ (−20%) | **~111 g** |
| Honeycomb lower cheek blocks (×2, 18 mm thick) | −173 cm³ (−35%) | **~185 g** |
| Honeycomb elevator tower side plates (×2) | −50 cm³ (−30%) | **~53 g** |
| Honeycomb chute back wall (`16 mm` hex, balls glide right over) | −50 cm³ (−43%) | **~54 g** |
| Honeycomb white hood front slope | −24 cm³ (−18%) | **~26 g** |
| **Deleted separate phone holder bar** (2 carbon tubes, 4 collets, hinges, braces, pins, bridge) → tiny `18 g` tower bracket | −125 cm³ + hardware | **~220 g** |

*Kept sealed on purpose:* the electronics box (rain & clay dust would fry the boards) and the soft rubbery drop flap.

**Total printed parts dropped `23 → 20`!**

---

## 4. Exact 1:1 Size Check — Robot vs. Standard 30" 6-Racket Tennis Bag

| Dimension | **TennisBot `Rev Z9`** | **Standard 6-Racket Tennis Bag** | Difference |
| :--- | :---: | :---: | :--- |
| **Length (Open / Carry)** | **`27.6"`** open / **`23.5"`** carry | **`30.0"`** | **2.4"–6.5" shorter** than the bag |
| **Robot Width (Basket Width)** | **`14.2"`** (`360 mm`) / **`9.0"`** Ballport | **`10.5"`** (`267 mm`) | zero side walls, zero wheel guards |
| **Autonomous Fill** | **`~55–62` level / `~70` heaped** | — | Off-the-shelf **\$39 Amazon Tourna Ballport 80** |
| **Carry Split (2-Piece)** | **`~9.6 lb` chassis + `~11 lb` full Ballport** | — | Featherweight 2-piece lift, fits any sedan trunk |

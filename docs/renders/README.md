# TennisBot — Current Design Gallery (`OP-COURT 01` · `v5.1 Rev Z8` · Lighter Open Deck + Straight-Up Ballport 80 Lift-Out)

Ultra-light, zero-clutter gallery of the **TennisBot `v5.1 Rev Z8`** design — **thin flat `3 mm` open deck** (now with a big weight-saving window under the basket), rear wheels tucked into rounded deck slots (no side walls, no wheel guards, `14.2"` wide), off-the-shelf **\$39 Amazon Tourna Ballport 80** that **lifts straight up by its own stock handles with nothing in the way**, **top-drop soft-foam belt elevator** with a **soft rubbery drop flap**, **whisper-quiet gearless hub wheels**, and **matte chalk-white flexible plastic front wings**.

👉 **[View All Live Animations (Basket Lift-Out + How Balls Fill + Net-Glide Arch + Wings)](animations.md)**

---

## 1. Photorealistic Court Photos (`OP-COURT 01 Rev Z8`)

### Court-Ready Open Mode (Ballport 80 with Its Stock Handles Up)
The Ballport sits on the flat deck with its own wire handles locked up, ready to grab. No side walls, no wheel guards — the thin deck edge wraps around the tucked rear wheels.

![OP-COURT 01 Rev Z8 Open](images/op_court_01_rev_z_open.jpg)

### Lift It Out — Straight Up, Nothing in the Way
Grab both handles and lift. The only thing above the basket is a small soft rubbery flap at the back of the white hood — it bends out of the way and springs back flat. Lowering the basket back in works the same way.

![OP-COURT 01 Rev Z8 Lift-Out](images/op_court_01_rev_z8_liftout.jpg)

### Standing Practice Feeding Hopper (`29.5"` Stock Tourna Ballport 80)
Flip the stock wire handles down into legs and feed balls from waist height while the empty robot sits parked behind it.

![OP-COURT 01 Standing Ballport 80](images/op_court_01_rev_z_hopper.jpg)

### 2-Piece Carry & Car-Trunk Mode (`~11 lb` Empty Chassis on Orange Webbing Strap)
With the basket out, the curved white wings slide off and nest inside the deck, the camera pillars fold forward, and the orange strap sits right over the balance point.

![OP-COURT 01 Rev Z8 2-Piece Carry](images/op_court_01_rev_z_carry.jpg)

---

## 2. Exact 3D CAD Reference (`cad/v10_v51_curvestrap.scad`)

| Court-Ready Open Mode | Rear View (Crosswise Battery Strip) | Lift-Out Animation |
| :---: | :---: | :---: |
| ![3D CAD Open](images/rev_z_cad_open.png) | ![3D CAD Rear](images/rev_z8_cad_rear.png) | ![Lift-out](images/rev_z8_liftout.gif) |

| Standing Ballport 80 | 2-Piece Carry / Trunk Mode | Deck From Above (Weight-Saving Window) |
| :---: | :---: | :---: |
| ![3D CAD Standing Hopper](images/rev_z_cad_hopper.png) | ![3D CAD Carry Chassis](images/rev_z_cad_carry.png) | ![3D CAD Deck Top](images/rev_z8_cad_deck_top.png) |

---

## 3. Where `Rev Z8` Saved Weight (Estimate ≈ `0.2 kg` / `0.4 lb`)

| Change | Approx. Saving |
| :--- | :---: |
| One big rounded window in the deck under the basket (2 thin ribs keep it stiff) | ~50 g |
| Lighter elevator side plates (thin web + rim + one rib) | ~65 g |
| Hood side walls deleted (the elevator plates are the walls now) | ~25 g |
| Lighter E-stop / electronics box (thinner walls) | ~45 g |
| Bolt-on rear bumper → thin rubbery strip | ~20 g |
| Deck 15 mm longer at the back (so the battery fits crosswise and the basket lifts clear) | +~20 g |

**Bigger savings still on the table (need your OK):** short printed carry loops instead of the Ballport's steel handle-legs (~`0.5 kg`), and a lighter Li-ion battery instead of LiFePO4 (~`0.4 kg`).

---

## 4. Exact 1:1 Size Check — Robot vs. Standard 30" 6-Racket Tennis Bag

| Dimension | **TennisBot `Rev Z8`** | **Standard 6-Racket Tennis Bag** | Difference |
| :--- | :---: | :---: | :--- |
| **Length (Open / Carry)** | **`27.6"`** open / **`23.5"`** carry | **`30.0"`** | **2.4"–6.5" shorter** than the bag |
| **Robot Width (Basket Width)** | **`14.2"`** (`360 mm`) / **`9.0"`** Ballport | **`10.5"`** (`267 mm`) | zero side walls, zero wheel guards |
| **Autonomous Fill** | **`~55–62` level / `~70` heaped** | — | Off-the-shelf **\$39 Amazon Tourna Ballport 80** |
| **Carry Split (2-Piece)** | **`~11 lb` chassis + `~11 lb` full Ballport** | — | 2-piece lift, fits any sedan trunk |

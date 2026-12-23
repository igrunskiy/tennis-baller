# OP-COURT POCKET Rev 6.3 (`ballboy/`)

**Option A — Smartphone-Brain 3-Ball Autonomous Net Ball Boy** (`~$312–316` itemized parts / `+$18` charger, Bambu Lab X1 Carbon printable, tennis-bag portable, **1-bounce `11.0 m` baseline toss + `4.8 m` service toss + `3.6 m` close roll**).

| Pickup (`-8°`) — Inverted RS-390 & 132 mm GT2 | Return Toss (`+26°`) — `11.0 m` Bounce |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.3 Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Rev 6.3 Launch](docs/renders/cad_pocket_launch.png) |

| Folded Capsule (`380 × 245 × 179 mm`) | Rear Gusseted Mast & Outward-Draining Louvers |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.3 Folded](docs/renders/cad_pocket_folded.png) | ![OP-COURT POCKET Rev 6.3 Rear](docs/renders/cad_pocket_rear.png) |

Interactive 360° Zero-WebGL 3D CAD Viewer: [`docs/ballboy_rev6_3d_viewer.html`](docs/ballboy_rev6_3d_viewer.html)  
Full shopping list: [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md) · Print & build guide: [`cad/README_PRINTING.md`](cad/README_PRINTING.md)

---

## Verified Rev 6.3 Specs (20 Zero-Mirror STLs · Exact Verified Checks)
- **Folded Size & Weight:** **`380 × 245 × 179 mm`** (`15.0 × 9.6 × 7.0 in`, wings tucked `+1.25 mm` outside `106 mm` tires!), **`2.57 kg` dry / `2.96 kg` loaded** (verified against live STL volumes in `verify_ballboy_cad.py`!).
- **Zero-Overlap Dual-Bearing Drivetrain (`X = +100 mm`, `23.5 mm` straddle):** Closed `2.5 mm` front cheek walls (`X = 115.5..118`), inner/outer **`608-2RS`** housings w/ `1.6 mm` axial shoulders straddling a **`20.0 mm` `1:1 M1 15T` bevel chamber**, driven by **`50 mm` `JGA25-370 12V 1000 RPM`** motors at `X = 35..85 mm`. True **`MDD3A` (`48.3 × 43.2 × 13 mm`)** & **`MDD10A` (`84.5 × 62 × 20 mm`)** datasheet bays, **`CY-16A`** `M3` through-bolts, `Ø8 mm` D-flat axles, `2.80 m/s` governed sprint, `a_tip = 6.25 m/s²`, `~4.8 h` runtime.
- **Open Side Constant-Force Drum & Dual Dedicated `MG90S` Gates (`ID = 72 mm`):** **`3.5 N` 301SS spring drum** (`Y = +16, lx = -42, u = 248`, open `+Y` drop-in, clear of `Ø6.2` rod!) pulls Dyneema cord down spine to **`pusher_sled`** (`[-37,-30]` tab!). **Two dedicated `MG90S` single-finger gates @ `28°`** (`F = GPIO 18 u = 238.0`, `R = GPIO 4 u = 180.7` → **`9.98 mm` global zero-double-feed window**, sequenced out-of-phase FIRE, both lift clear for `-8°` pickup!).
- **Parallel-Axis `GT2 132 mm` Cowled Pinch Head (Zero Stilts, Zero Skew!):** `31.0 mm` wheel well (`lx = -15.5..+15.5`), shared `lx = -15.5` split plane, **parallel-axis `RS-390` (`9,500–10,500 RPM`, `R >= 1.4 Ω`)** recessed on `4.0 mm` flange driving `16T→16T` **`132 mm` `GT2 6 mm` belt (`50.0 mm` exact CD)** **above the flat upper deck (`lx = -25..-31`!)**. `sleeve_keeper_ring` locks the `68.1 g` sleeves at solid **`R = 16.0 mm`** bolt circle.
- **Bounded `5.01×` `DS3235` 4-Bar Tilt (`6.5 V 5 A` Dedicated Buck):** `r_h = 14.0 mm`, `L_rod = 66.0 mm`, **`Y`-facing `49.5 mm`-pitch tab bosses**, **horn strictly inside `X ∈ [-114.1, -90.5 mm]`**, **`5.01×` torque ratio @ `-8°`** (`155 kg·cm` @ `6.5 V`!), `450 ms` smooth slew (`843 / 1186 / 2158 µs`), stepped `trunnion_cap` pockets (`Z_loc = 70.5 mm`), hollow `Ø10 mm` wire bore, **outward-draining `-35°` rear louvers!**
- **High-Gusset YZ Mast, Bridged `4.0 mm` Frameless PC Shield & Flush `4010` Fan:** Upper triangular gussets clear folded barrel by `> +15 mm`. Low ground-skimming wings (`lx = 0, h = 32 mm, Y_REAR = 110.5` → `Z_bottom <= 35 mm` @ `-8°`, `+1.25 mm` outside drive tires when folded, `5.5°` tip sep = `8.4 mm > 6.5 mm`!). `phone_cradle_rev6` (`172 mm` rugged-case jaw!) flush-bolted to **4-edge clamped `4.0 mm` clear PC shield** (**zero center rib!**, `w_max = 1.97 mm`, `32.7 MPa` @ `67 mph`) + `X-Z` `side_fan_duct_4010` (`Y = -92.5..-106.5`).
- **Hardened Firmware (`firmware/`):** Sequenced dual-gate `GPIO 18` + `GPIO 4` (`HOLD`/`PICKUP`/`FIRE`), gated `kPinIntakeIr` counting (only active pickup, stops at 3 balls), `tilt_settled` passed into `step()`, zero boot jump (`kTiltParkUs = 1186`), `GPIO 21` `2-PPR` Hall tach, Sign-Magnitude `MDD10A`, `7/7` host safety tests passing!

# OP-COURT POCKET Rev 6.4 (`ballboy/`)

**Option A — Smartphone-Brain 3-Ball Autonomous Net Ball Boy** (`~$314–318` itemized parts / `+$18` charger, Bambu Lab X1 Carbon printable, tennis-bag portable, **1-bounce `11.0 m` baseline toss + `4.8 m` service toss + `3.6 m` close roll**).

| Pickup (`-8°`) — Lowered 222 mm Mast & Lock-Stays | Return Toss (`+26°`) — `11.0 m` Bounce |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.4 Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Rev 6.4 Launch](docs/renders/cad_pocket_launch.png) |

| Folded Capsule (`380 × 245 × 188 mm`) | Rear 70% X-Brace, Arched Portal & Bolted Fan |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.4 Folded](docs/renders/cad_pocket_folded.png) | ![OP-COURT POCKET Rev 6.4 Rear](docs/renders/cad_pocket_rear.png) |

Interactive 360° Zero-WebGL 3D CAD Viewer: [`docs/ballboy_rev6_3d_viewer.html`](docs/ballboy_rev6_3d_viewer.html)  
Full shopping list: [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md) · Print & build guide: [`cad/README_PRINTING.md`](cad/README_PRINTING.md)

---

## Verified Rev 6.4 Specs (20 Zero-Mirror STLs · 53 Verified Checks)
- **Folded Size & Weight:** **`380 × 245 × 188 mm`** (`15.0 × 9.6 × 7.4 in`, wings tucked `+1.25 mm` outside `106 mm` tires!), **`2.56 kg` dry / `2.95 kg` loaded** (verified against live STL volumes in `verify_ballboy_cad.py`!).
- **Zero-Overlap Dual-Bearing Drivetrain (`X = +100 mm`, `23.5 mm` straddle):** Closed `2.5 mm` front cheek walls (`X = 115.5..118`), inner/outer **`608-2RS`** housings w/ `1.6 mm` axial shoulders straddling a **`20.0 mm` `1:1 M1 15T` bevel chamber**, driven by **`50 mm` `JGA25-370 12V 1000 RPM`** motors at `X = 35..85 mm`. True **`MDD3A` (`48.3 × 43.2 × 13 mm`)** & **`MDD10A` (`84.5 × 62 × 20 mm`)** datasheet bays, **`CY-16A`** `M3` through-bolts, `Ø8 mm` D-flat axles, `2.80 m/s` governed sprint, `a_tip = 6.25 m/s²`, `~4.8 h` runtime.
- **Jam-Proof `56 mm` Guided Pusher Sled & Dual `MG90S` Gates (`ID = 72 mm`):** Exposed **`Ø6.0 mm` carbon spine rod (`lx = -47.5 mm`, end bosses `u = 0..10` & `298..310`)** carries a **`56.0 mm` external dorsal sled carriage** (**binding ratio `0.064` cord / `0.509` ball-center @ `μ = 0.30` < `0.65`**, **zero internal 3-ball stack lost!**, `+11.2 mm` clear of `28°` `MG90S` gates!). Open `+Y` **`3.5 N` 301SS spring drum** (`u = 248`) pulls Dyneema cord at `lx = -41.5` (`e = 6.0 mm`). **Two dedicated `MG90S` single-finger gates @ `28°`** (`F = GPIO 18 u = 238.0`, `R = GPIO 4 u = 180.7`, `9.98 mm` window, `130 ms` pre-pinch!).
- **Parallel-Axis `GT2 132 mm` Cowled Pinch Head (Zero Stilts, Zero Skew!):** `31.0 mm` wheel well (`lx = -15.5..+15.5`), shared `lx = -15.5` split plane, **inverted `RS-390` (`9,500–10,500 RPM`, `R >= 1.4 Ω`)** seated in bottom `5 mm` recess leaving `4.0 mm` flange so shaft reaches `lx = -32.5` above deck into `16T→16T` **`132 mm` `GT2 6 mm` belt (`50.0 mm` CD)**; **`60 mm` `Ø8 mm` D-flat pinch shafts**.
- **Bounded `5.01×` `DS3235` 4-Bar Tilt (`6.5 V 5 A` Dedicated Buck):** `r_h = 14.0 mm`, `L_rod = 66.0 mm`, `Y`-facing `49.5 mm`-pitch `45°`-ribbed bosses, horn strictly inside `X ∈ [-114.1, -90.5 mm]`, **`5.01×` torque ratio @ `-8°`** (`155 kg·cm` @ `6.5 V`!), `450 ms` slew (`843 / 1186 / 2158 µs`), stepped `trunnion_cap` pockets, outward-draining `-35°` rear louvers!
- **Lowered `222 mm` Rock-Solid Mast (`-47 mm`!), `70%` X-Brace, Dual-Point Cradle Lock & M3-Bolted `4010` Fan:** Optical lens center **`275 mm`** (`>= +10 mm` clear of `+26°` barrel/gates/drum!). **`70%` full-span diagonal X-brace (`f = 0.30..1.00`) + `+24 mm` arched portal yoke** (`+7.5 mm` clear across ALL `101` fold steps!). **Twin articulated `Ø5 mm` rear cradle lock-stays** (`58 mm` vertical sep above crossbar → quick-pin detent lugs at `f = 0.70`, fold flat along rails — **zero clipboard wobble!**). **`172 mm` rugged-case phone jaw** flush-bolted to **4-edge clamped `4.0 mm` clear PC shield** (**zero center rib!**, `w_max = 1.97 mm`, `32.7 MPa` @ `67 mph`) + **`2× M3`-bolted `side_fan_duct_4010`** (`Z = 26 & 80`, **external ears outside `Ø36` bore**, `0%` touchscreen/camera/airflow blockage!).
- **Hardened Firmware (`firmware/`):** Sequenced dual-gate `GPIO 18` + `GPIO 4` (`130 ms` pre-pinch), gated `kPinIntakeIr` counting (stops at 3 balls), `tilt_settled` interlock, zero boot jump (`kTiltParkUs = 1186`), `GPIO 21` `2-PPR` Hall tach, Sign-Magnitude `MDD10A`, `7/7` host safety tests passing!

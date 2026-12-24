# OP-COURT POCKET Rev 6.6 (`ballboy/`)

**Option A — Smartphone-Brain 3-Ball Autonomous Net Ball Boy** (`~$309–313` itemized parts / `+$18` charger, Bambu Lab X1 Carbon printable, tennis-bag portable, **shared older-brother `Rev Z14d` skeleton phone holder + `5010` fan**, **motorized `GT2` indexed pusher sled + 1-bounce `11.0 m` baseline toss + `4.8 m` service toss + `3.6 m` close roll**).

| Pickup (`-8°`) — Rev Z14d Phone Holder & GT2 Sled | Return Toss (`+26°`) — `11.0 m` Bounce |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.6 Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Rev 6.6 Launch](docs/renders/cad_pocket_launch.png) |

| Folded Capsule (`380 × 245 × 190 mm`) | Rear 70% X-Brace, Arched Portal & Open Touchscreen |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.6 Folded](docs/renders/cad_pocket_folded.png) | ![OP-COURT POCKET Rev 6.6 Rear](docs/renders/cad_pocket_rear.png) |

Interactive 360° Zero-WebGL 3D CAD Viewer: [`docs/ballboy_rev6_3d_viewer.html`](docs/ballboy_rev6_3d_viewer.html)  
Full shopping list: [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md) · Print & build guide: [`cad/README_PRINTING.md`](cad/README_PRINTING.md)

---

## Verified Rev 6.6 Specs (20 Zero-Mirror STLs · Shared `Rev Z14d` Holder · 5 kHz Launch Proof)
- **Folded Size & Weight:** **`380 × 245 × 190 mm`** (`15.0 × 9.6 × 7.4 in`, wings tucked `+1.25 mm` outside `106 mm` tires!), **`2.55 kg` dry / `2.93 kg` loaded** (live STL-volume-derived mass verified in `verify_ballboy_cad.py`, **~120 g lighter** from `Rev Z14d` swap!).
- **Shared Older-Brother `Rev Z14d` Open-Skeleton Phone Holder + Dead-Center `5010` Fan (`-120 g`, `-$11`!):** Exact port of `cad/v10_v51_curvestrap.scad` (`b7a62fc`): **1-second `+Y` slide-in w/ `34 mm` living-flex ASA snap-latch + thumb-pull ear** (6-way flip-proof hold, zero screws!), open `-Y` right-angle USB-C, 100% open `-X` rear touchscreen, **trimmed `43 mm` rounded (`R12`) sun brim** (`+8.9 mm` clear folded above upper `GT2` belt!), and **bare `54 × 54 × 9.6 mm` fan ring for a dead-center `5010` `5 V` silent fan** (`+56%` airflow area, `5.0 mm` open air gap all 4 sides!). Mates onto `Ø13` crossbar + **`99.15 mm` exact constant-length twin `Ø5 mm` lock-stays (`Y = ±60.0`)** via flat-on-bed `phone_z14_mast_adapter` (`2× M3 @ ±18 mm`).
- **Motorized `GT2` Indexed Pusher Sled (Fixes Rev 6.4 Uphill Stall!):** Transverse **`JGA25-370 12V 300 RPM`** on **`-Y` side (`u = 254, lx = -48.5, Y = -70..-20`, native `12 mm` shaft!)** + **offset `Y = -10.0 mm` `20T GT2` `528 mm` belt (`u = 10..254`)** + **`DRV8871` H-bridge** (`GPIO 18/4`, `R_ILIM = 120 kΩ` → `~0.53 A / ~32 N` backstop!) + **`KW11` home switch (`GPIO 35`)** + **`56 mm` external dorsal spine carriage** (`0.064` belt / `0.509` ball binding `< 0.65`). **5 kHz multi-body proof:** **100% 1-ball launch (`3/3` dry & wet, `+26°` & `0°`, `+55..58 mm` Ball #2 margin, `75–91×` brake retention!)**.
- **Zero-Overlap Dual-Bearing Drivetrain (`X = +100 mm`, `23.5 mm` straddle):** Closed `2.5 mm` front walls, dual `608-2RS` (`20.0 mm` `M1 15T` bevel chamber), `50 mm` `JGA25-370 1000 RPM` at `X = 35..85`, `MDD3A`, `MDD10A`, `4S 20 A BMS`, `DRV8871` above dual bucks, `CY-16A` `M3` thru-bolts, `2.80 m/s` governed sprint, `a_tip = 6.25 m/s²`, `~4.8 h` runtime.
- **Parallel-Axis `GT2 132 mm` Cowled Pinch Head:** `31.0 mm` wheel well (`lx = -15.5..+15.5`), inverted **`RS-390` (`9,500–10,500 RPM`, `R >= 1.4 Ω`)** in bottom `5 mm` recess (`4.0 mm` top flange, shaft reaches `lx = -32.5`) driving `16T→16T` **`132 mm` `GT2` belt (`50.0 mm` CD)**; `60 mm` `Ø8 mm` D-flat pinch shafts.
- **Hardened Firmware (`firmware/`):** `DRV8871` sled state machine (`ADVANCE → Exit IR → 20 ms ACTIVE BRAKE → 75 ms / 6 mm BACKOFF`, `1900 ms` exit window, immediate E-STOP/disconnect/jam cutoff, `RS-390` pickup pull & slew gated on `sled_homed`!), `GPIO 21` `2-PPR` Hall tach, `7/7` host safety tests passing!

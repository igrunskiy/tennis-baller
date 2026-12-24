# OP-COURT POCKET Rev 6.5 (`ballboy/`)

**Option A — Smartphone-Brain 3-Ball Autonomous Net Ball Boy** (`~$320–324` itemized parts / `+$18` charger, Bambu Lab X1 Carbon printable, tennis-bag portable, **motorized `GT2` indexed pusher sled + 1-bounce `11.0 m` baseline toss + `4.8 m` service toss + `3.6 m` close roll**).

| Pickup (`-8°`) — Motorized GT2 Sled & 222 mm Mast | Return Toss (`+26°`) — `11.0 m` Bounce |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.5 Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Rev 6.5 Launch](docs/renders/cad_pocket_launch.png) |

| Folded Capsule (`380 × 245 × 188 mm`) | Rear 70% X-Brace, Arched Portal & Bolted Fan |
| :---: | :---: |
| ![OP-COURT POCKET Rev 6.5 Folded](docs/renders/cad_pocket_folded.png) | ![OP-COURT POCKET Rev 6.5 Rear](docs/renders/cad_pocket_rear.png) |

Interactive 360° Zero-WebGL 3D CAD Viewer: [`docs/ballboy_rev6_3d_viewer.html`](docs/ballboy_rev6_3d_viewer.html)  
Full shopping list: [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md) · Print & build guide: [`cad/README_PRINTING.md`](cad/README_PRINTING.md)

---

## Verified Rev 6.5 Specs (19 Zero-Mirror STLs · 5 kHz Multi-Body Launch Proof)
- **Folded Size & Weight:** **`380 × 245 × 188 mm`** (`15.0 × 9.6 × 7.4 in`, wings tucked `+1.25 mm` outside `106 mm` tires!), **`2.62 kg` dry / `3.00 kg` loaded** (live STL-volume-derived mass verified in `verify_ballboy_cad.py`!).
- **Motorized `GT2` Indexed Pusher Sled (Fixes Rev 6.4 Uphill Stall!):** Replaces the `3.5 N` spring drum + `2× MG90S` gates (`0 N` uphill push!) with a transverse **`JGA25-370 12V 300 RPM`** gearmotor on the **`-Y` side (`u = 254, lx = -48.5, Y = -70..-20`, native `12 mm` shaft, `+5.0 mm` clear of `RS-390` belt!)** + **offset `Y = -10.0 mm` `20T GT2` `528 mm` belt (`u = 10..254`, zero spine/carriage/shaft interference!)** + **`DRV8871` H-bridge** (`GPIO 18/4`, `R_ILIM = 120 kΩ` → `~0.53 A / ~32 N` backstop!) + **`KW11` home switch (`GPIO 35`)** riding on the **`56 mm` external dorsal spine carriage** (`0.064` belt / `0.509` ball binding @ `μ = 0.30` < `0.65`!). **5 kHz multi-body proof (`sim_ball_feed_physics.py`):** **100% 1-ball launch (`3/3` dry & wet, `+26°` & `0°`, `0%` stall, `0%` double-feed, `+55..58 mm` Ball #2 margin, `75–91×` stopped-wheel brake retention!)**.
- **Zero-Overlap Dual-Bearing Drivetrain (`X = +100 mm`, `23.5 mm` straddle):** Closed `2.5 mm` front walls, dual `608-2RS` (`20.0 mm` `M1 15T` bevel chamber), `50 mm` `JGA25-370 1000 RPM` at `X = 35..85`, `MDD3A`, `MDD10A`, `4S 20 A BMS`, `DRV8871` above dual bucks, `CY-16A` `M3` thru-bolts, `2.80 m/s` governed sprint, `a_tip = 6.25 m/s²`, `~4.8 h` runtime.
- **Parallel-Axis `GT2 132 mm` Cowled Pinch Head:** `31.0 mm` wheel well (`lx = -15.5..+15.5`), inverted **`RS-390` (`9,500–10,500 RPM`, `R >= 1.4 Ω`)** in bottom `5 mm` recess (`4.0 mm` top flange, shaft reaches `lx = -32.5`) driving `16T→16T` **`132 mm` `GT2` belt (`50.0 mm` CD)**; `60 mm` `Ø8 mm` D-flat pinch shafts.
- **Bounded `5.01×` `DS3235` 4-Bar Tilt (`6.5 V 5 A` Dedicated Buck):** `r_h = 14.0 mm`, `L_rod = 66.0 mm`, `45°`-ribbed `Y = 40.0` bosses, horn strictly inside `X ∈ [-114.1, -90.5 mm]`, `843 / 1186 / 2158 µs`, stepped `trunnion_cap` pockets, outward-draining `-35°` rear louvers!
- **Lowered `222 mm` Mast, `70%` X-Brace, `102.9 mm` Lock-Stays, `4.0 mm` PC Shield & Bolted `4010` Fan:** `Z_lens = 275 mm`, `+24 mm` arched portal (`>= +2.5 mm` clear over upper `GT2` belt across `101` fold steps), **exact constant-length `102.9 mm` twin `Ø5 mm` lock-stays** (`58 mm` vertical separation!), `172 mm` rugged-case jaw + 4-edge clamped `4.0 mm` PC shield (**zero center rib!**) + flush **`Y = -97.25`** `2× M3`-bolted `side_fan_duct_4010`.
- **Hardened Firmware (`firmware/`):** `DRV8871` sled state machine (`ADVANCE → Exit IR → 20 ms ACTIVE BRAKE → 75 ms / 6 mm BACKOFF`, `1900 ms` exit window, immediate E-STOP/disconnect/jam cutoff, `RS-390` pickup pull gated on `sled_homed`!), `GPIO 21` `2-PPR` Hall tach, `7/7` host safety tests passing!

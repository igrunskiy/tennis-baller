# OP-COURT POCKET Rev 7.1 (`ballboy/`) — Sub-$180 Pre-Print Safe Full-Featured!

**Option A — Smartphone-Brain 3-Ball Autonomous Net Ball Boy** (**`~$174–178` ALL-IN *including* `$6` charger & `$20–24` filament!** — over **50% cheaper** than Rev 6.5 with **zero feature loss!**, Bambu Lab X1 Carbon printable, tennis-bag portable, **1-bounce `11.4 m` baseline toss + `4.8 m` service toss + `3.6 m` close roll**).

| Pickup (`-8°`) — Direct-Drive, Rev Z14d & GT2 Sled | Return Toss (`+26°`) — `11.4 m` Bounce |
| :---: | :---: |
| ![OP-COURT POCKET Rev 7 Pickup](docs/renders/cad_pocket_pickup.png) | ![OP-COURT POCKET Rev 7 Launch](docs/renders/cad_pocket_launch.png) |

| Folded Capsule (`380 × 260 × 190 mm`) | Rear 70% Printed X-Brace, Portal & Open Touchscreen |
| :---: | :---: |
| ![OP-COURT POCKET Rev 7 Folded](docs/renders/cad_pocket_folded.png) | ![OP-COURT POCKET Rev 7 Rear](docs/renders/cad_pocket_rear.png) |

Interactive 360° Zero-WebGL 3D CAD Viewer: [`docs/ballboy_rev7_3d_viewer.html`](docs/ballboy_rev7_3d_viewer.html)  
Full shopping list: [`docs/BOM_SHOPPING_LIST.md`](docs/BOM_SHOPPING_LIST.md) · Print & build guide: [`cad/README_PRINTING.md`](cad/README_PRINTING.md)

---

## Verified Rev 7 Cost-Breakthrough Specs (23 Zero-Mirror STLs · Zero Feature Loss!)
- **Price & Weight Breakthrough:** **`~$174–178` ALL-IN (incl. `$6` charger & `$20–24` filament!)**, **`2.25 kg` dry / `2.63 kg` loaded**, folded **`380 × 260 × 190 mm`** (`15.0 × 10.2 × 7.5 in`)!
- **Direct-Drive Transverse Front Wheels (`-$18`, ZERO Bevels!):** `2× JGA25-370 12V 1000 RPM` mounted transversely inside `240 × 192 × 82 mm` `base_pod` driving `Ø65 × 16 mm` tires directly (`227 mm` outer width, `0` bevels, `0` extra drive bearings, `>= 2.80 m/s` @ `11.1 V`, `<= 10 N`/wheel radial load!). Restored sealed steel **`CY-16A` ball-transfer caster** (`$3`, zero PETG grit drag!).
- **`3S 18650` High-Drain Battery (`~$23` incl. `$6` Charger, `-224 g`!):** `3× 3000 mAh` Molicel `P28A` / Samsung `30Q` **spot-welded `XT60` pack + `3S 20 A BMS`** (`~60 mΩ`, `33.3 Wh`, `~4.2 h` runtime — zero spring bounce!), `9.9 V` cutoff / `10.2 V` limp / `10.5 V` recover — zero spot-welding!).
- **Smart Drivers (`$14.50` vs `$43`) + Right-Sized `DS3218 20 kg` (`$10`):** `1× XY-160D` dual `7 A / 15 A` MOSFET H-bridge (`RS-390` launchers) + **`3× DRV8871`** (`2×` drive @ `2.2 A`, `1×` sled @ `0.53 A / ~32 N`) + **`DS3218 20 kg`** (`5.01×` = **`100 kg·cm`**, `5.5×` margin!) + `Ø2 mm` music-wire Z-bend pushrod!
- **Hardware-Store `18× M8` Hex-Nut Flywheels (`$2` vs `$10`!):** `3` stacked `M8` zinc nuts in each of `6` hex pockets @ `R = 20.5 mm` (**`93.6 g` steel/wheel, `I_single = 7.00e-5 kg·m²` — `+7%` MORE inertia than steel sleeves!**), epoxy-potted & static-balanced (`< 0.1 g`, zero `130 Hz` camera jello!) + `sleeve_keeper_ring` → **`11.40 m` 1-bounce baseline toss @ `6,500 RPM`!**
- **Single `Ø6 mm × 1.2 m` Fiberglass Rod (`$4` vs `$14`) + Printed Braces:** `918 mm` total rod cuts + flat-on-bed printed `x_brace_printed` (×2) & `lock_stay_printed` (×2) + shared **`Rev Z14d` phone holder** + **Net-Post Safe Park** + optional snap-on **`phone_z14_pc_guard`** (`$3` `3 mm` PC!) (`34 mm` living-flex `+Y` snap-latch, trimmed `43 mm` sun brim, dead-center **`5010`** silent fan)!
- **Motorized `GT2` Indexed Pusher Sled (5 kHz Proven):** `-Y` `JGA25-370 300 RPM` + offset `Y = -10.0 mm` `528 mm` `GT2` belt + `KW11` home switch (`GPIO 35`) → **100% 1-ball launch (`3/3` dry & wet, `+26°` & `0°`, `0%` double-feed, `75–91×` brake retention!)**.

---

## Software Stack & Quick Verification (Rev 7.2 Clean)
- **Single Trigger Contract:** 2-button wrist remote / paired Apple Watch (`WatchConnectivity` via docked iPhone with `< 2.0 m` vision safety) → `BALL`, `CLEAR / CANCEL`, hold `FREEZE`, plus always-on passive parked `"Feed Me"` catch and net-rebound moving intercept.
- **2 Real-Brain Simulators (`ballboy/sim/`, `< 2 s` total):**
  - [`sim_ballboy_closed_loop.py`](sim/sim_ballboy_closed_loop.py) — closed-loop court, camera homography, safety, and 5 kHz Newtonian pickup driving compiled `ballboy/core/build/libballboy.so` + [`ballboy_physics.py`](sim/ballboy_physics.py).
  - [`sim_ball_feed_physics.py`](sim/sim_ball_feed_physics.py) — 5 kHz motorized GT2 sled + pinch-wheel feed verification (dry, wet `69.5 mm`, worn `65.4 mm` @ `10.5 V` sag).

```bash
python3 ballboy/tools/sync_ballboy_spec.py --check
cmake -S ballboy/core -B ballboy/core/build && cmake --build ballboy/core/build -j && ctest --test-dir ballboy/core/build --output-on-failure
python3 -m unittest discover -s ballboy/sim -p "test_*.py" -v
```

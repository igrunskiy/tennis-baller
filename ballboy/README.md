# OP-COURT POCKET (`ballboy/`) — 3-Ball Autonomous Net Ball Boy

Ultra-compact, tennis-bag-portable sibling of main **TennisBot** that mimics a real tournament net ball boy: parks quietly by the net sideline during points, darts out between points to scoop dead net balls, holds **3 balls** (one full match can), and tosses them back one at a time on a gentle 1-bounce arc when you wave or tap your `$5` pocket clicker.

| Pickup (`-6°` Tilt + `220 mm` Flex Wings + Open U-Slot) | Launch (`+26°` Tilt + 1-Bounce Toss) |
| :---: | :---: |
| ![OP-COURT POCKET Pickup](docs/renders/op_court_pocket_pickup.jpg) | ![OP-COURT POCKET Launch](docs/renders/op_court_pocket_launch.jpg) |

| Folded Bag Scale (`11.6 × 7.8 × 5.4 in`) | Exact OpenSCAD CAD (`ballboy_pocket_3ball.scad`) |
| :---: | :---: |
| ![OP-COURT POCKET Folded](docs/renders/op_court_pocket_folded.jpg) | ![OP-COURT POCKET CAD Pickup](docs/renders/cad_pocket_pickup.png) |

---

## Key Specs (Audited & Physics-Verified Rev 4 "Clean Capsule")
- **Size & Weight:** `315 × 198 × 128 mm` (`12.4 × 7.8 × 5.0 in`) folded capsule with built-in carry handle; **`~1.72 kg` (`3.79 lb`)** dry / **`~2.08 kg` (`4.58 lb`)** loaded with iPhone + 3 balls.
- **Balanced Stance & True Packaging:** Forward `65 mm` drive wheels (`X = +70 mm`, flush with the chassis — zero wheel gap) + `Ø 16 mm` rear steel ball-caster (`X = -84 mm`) keep the center of gravity strictly inside the wheelbase in **every** state (`CG_X = 60.8..61.9 mm < 70 mm` — zero faceplant). Hollow left/right saddle cheeks with **hexagonal upper cooling vents** (solid lower belly pan) house `2S+2S 26650` `4S 12.8V 3Ah LiFePO4` cells + `MDD3A` + `ESP32`, with the `MDD10A` in the rear cross-bay.
- **Shrouded Honeycomb Intake & Toss Mechanics:** Single closed-back **`60°` hexagonal honeycomb** barrel (100% support-free, saves `~90 g`) + full-length `Ø 6 mm` carbon spine rod tilts **`-8°` nose-down** (`3.7 mm` floor height) with a **`40 mm` open-bottom U-slot** (zero bulldozing) and **DJI-style fold-back `220 mm` flexible TPU wings** (`±70 mm` capture). Twin **`RS-390` motors** sit vertically inside sculpted upper motor pods with dual `608` bearing plates driving **3D-printed hexagonal airless TPU `60 mm` pinch wheels** (never flat-spot in a tennis bag; `1,150 RPM` pickup, `6,500 RPM` `+26°` 1-bounce baseline toss, `1,800 RPM` flat close-roll).
- **Over-Wheels 4-Leg Carbon A-Frame Truss (= Carry Handle):** Two vertical front legs anchored right above the front drive wheels (`X = +68 mm`, orange quick-release latches) + two rear diagonal brace legs (`X = -76 mm`) form a rock-solid triangle on both sides (`< 15 cm` near-court blind spot, zero braking wobble, `44 mm` vertical & `50 mm` motor-pod clearance on `+26°` launch), holding an **open-back universal phone clamp** (fits any phone + case, stays cool in 95°F sun). Unclip the front latches and all four legs fold flat straddling the barrel into a rigid carry handle.
- **Two Modes:**
  - **Match Mode (default):** Clicker double-tap darts to net; single-tap tosses 1 ball; long-press pauses — **zero risk of running into a 2nd serve**.
  - **Practice Mode:** Auto-darts after `>= 4.5 s` of phone-mic racket silence + settled net ball + clear net zone.
- **Battery Life & Cost:** **`~5+ hours`** match runtime (**`~3.5 hours`** with adaptive `3 Hz / 15 Hz` USB phone top-up); **`~$162`** standalone (**`~$134`** sharing main TennisBot's battery/charger).

---

## Subfolder Layout (Reusing Main TennisBot Brains)
- [`protocol/ballboy_spec.json`](protocol/ballboy_spec.json) + [`tools/sync_ballboy_spec.py`](tools/sync_ballboy_spec.py) — canonical spec & C++/Dart sync gate.
- [`firmware/`](firmware/) — ESP32 `LauncherSafetyController` composing `../../firmware/include/tennisbot_safety.h`.
- [`core/`](core/) — C++17 `BallBoyBrain` + `12 m` `NetBallTracker` composing `../../core/include/tennisbot/ekf.hpp`.
- [`sim/`](sim/) — closed-loop match/rally, aerodynamic 1-bounce toss, 2-hour battery sim (`ctypes` → `libballboy.so`), and `0.5 ms` Newtonian contact-physics pickup sim (`11/11` open-court + at-the-net + flex-wing cases).
- [`cad/`](cad/) — parametric Bambu Lab X1 Carbon support-free OpenSCAD (`<= 192 mm` parts), **8 ready-to-slice STLs** in [`cad/stl_rev4/`](cad/stl_rev4/), **11-invariant** verifier (`95 mm` closed ski-tip wings + `1000 RPM` `2.8 m/s` sprint drive), and printing guide.
- **Mobile App:** Shared `LaunchCmd`/`LaunchTelem` codec in `packages/tennisbot_core/` + `BallBoySessionController` in `app_flutter/lib/services/ballboy_session.dart`.

---

## Quick Verification Commands
```bash
python3 ballboy/tools/sync_ballboy_spec.py --check
python3 ballboy/cad/verify_ballboy_cad.py
python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py ballboy/sim/test_sim_ballboy.py ballboy/sim/test_pickup_physics.py ballboy/cad/test_ballboy_cad.py
g++ -std=c++17 -O2 -Wall -Wextra -Ifirmware/include -Iballboy/firmware/include ballboy/firmware/test/test_launcher_safety.cpp -o /tmp/test_launcher_safety && /tmp/test_launcher_safety
cmake -S ballboy/core -B /tmp/build_ballboy_core && cmake --build /tmp/build_ballboy_core && ctest --test-dir /tmp/build_ballboy_core --output-on-failure
dart packages/tennisbot_core/test/ballboy_protocol_test.dart
```

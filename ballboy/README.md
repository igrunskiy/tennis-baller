# OP-COURT POCKET (`ballboy/`) — 3-Ball Autonomous Net Ball Boy

Ultra-compact, tennis-bag-portable sibling of main **TennisBot** that mimics a real tournament net ball boy: parks quietly by the net sideline during points, darts out between points to scoop dead net balls, holds **3 balls** (one full match can), and tosses them back one at a time on a gentle 1-bounce arc when you wave or tap your `$5` pocket clicker.

| Pickup (`-6°` Tilt + `220 mm` Flex Wings + Open U-Slot) | Launch (`+26°` Tilt + 1-Bounce Toss) |
| :---: | :---: |
| ![OP-COURT POCKET Pickup](docs/renders/op_court_pocket_pickup.jpg) | ![OP-COURT POCKET Launch](docs/renders/op_court_pocket_launch.jpg) |

| Folded Bag Scale (`11.6 × 7.8 × 5.4 in`) | Exact OpenSCAD CAD (`ballboy_pocket_3ball.scad`) |
| :---: | :---: |
| ![OP-COURT POCKET Folded](docs/renders/op_court_pocket_folded.jpg) | ![OP-COURT POCKET CAD Pickup](docs/renders/cad_pocket_pickup.png) |

---

## Key Specs (Audited & Physics-Verified Rev 2)
- **Size & Weight:** `296 × 198 × 136 mm` (`11.6 × 7.8 × 5.4 in`) folded; **`~1.68 kg` (`3.70 lb`)** dry / **`~2.03 kg` (`4.48 lb`)** loaded with iPhone + 3 balls.
- **Pickup & Toss Mechanics:** Single sleek open-ribbed barrel tilts **`-6°` nose-down** (dropping the mouth lip to `3.9 mm` off the court) with a **`40 mm` open-bottom U-slot** under the front pinch wheels (so balls stay on the court until gripped — zero bulldozing) and **`220 mm` flexible `2 mm` TPU side wings** (`±70 mm` off-center capture, bend harmlessly against the net). Twin spring-gap `60 mm` soft side pinch wheels (`2× RS-390` brushed on a `10 A` `MDD10A` driver, `0 mA` idle drain, `1,150 RPM` pickup, `16.8°` wet-ball bite angle) pull dry, wet, or net-resting balls inside in `< 0.53 s`. Tilts **`+26°` nose-up** (`DS3235 35 kg·cm` servo, `2.03×` dynamic margin) and feeds 1 ball at a time via a dual-prong `MG90S` rocker gate for a clean `1.46 s` 1-bounce toss to the baseline (or stays flat `0°` to gentle-roll to players `< 5 m`).
- **Two Modes:**
  - **Match Mode (default):** Clicker double-tap darts to net; single-tap tosses 1 ball; long-press pauses — **zero risk of running into a 2nd serve**.
  - **Practice Mode:** Auto-darts after `>= 4.5 s` of phone-mic racket silence + settled net ball + clear net zone.
- **Battery Life:** Shares main TennisBot's `4S 12.8V 3Ah LiFePO4` pack (`~$28`) → **`~5+ hours`** match runtime (**`~3.5 hours`** with adaptive `3 Hz / 15 Hz` USB phone top-up), with `11.1 V` toss limp-home before `10.8 V` drive cutoff.
- **DIY Cost:** **`~$158`** standalone (**`~$130`** if sharing main TennisBot's battery & charger).

---

## Subfolder Layout (Reusing Main TennisBot Brains)
- [`protocol/ballboy_spec.json`](protocol/ballboy_spec.json) + [`tools/sync_ballboy_spec.py`](tools/sync_ballboy_spec.py) — canonical spec & C++/Dart sync gate.
- [`firmware/`](firmware/) — ESP32 `LauncherSafetyController` composing `../../firmware/include/tennisbot_safety.h`.
- [`core/`](core/) — C++17 `BallBoyBrain` + `12 m` `NetBallTracker` composing `../../core/include/tennisbot/ekf.hpp`.
- [`sim/`](sim/) — closed-loop match/rally, aerodynamic 1-bounce toss, 2-hour battery sim (`ctypes` → `libballboy.so`), and `0.5 ms` Newtonian contact-physics pickup sim (`11/11` open-court + at-the-net + flex-wing cases).
- [`cad/`](cad/) — parametric Bambu Lab X1 Carbon support-free OpenSCAD (`<= 186 mm` parts) + 8-invariant verifier + printing guide.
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

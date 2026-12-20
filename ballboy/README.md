# OP-COURT POCKET (`ballboy/`) — 3-Ball Autonomous Net Ball Boy

Ultra-compact, tennis-bag-portable sibling of main **TennisBot** that mimics a real tournament net ball boy: parks quietly by the net sideline during points, darts out between points to scoop dead net balls, holds **3 balls** (one full match can), and tosses them back one at a time on a gentle 1-bounce arc when you wave or tap your `$5` pocket clicker.

| Court-Ready (`0°` Pickup / `+26°` Toss) | Folded Tennis-Bag Scale (`10.7 × 6.5 × 5.2 in`) |
| :---: | :---: |
| ![OP-COURT POCKET Open](docs/renders/op_court_pocket_open.jpg) | ![OP-COURT POCKET Folded](docs/renders/op_court_pocket_folded.jpg) |

---

## Key Specs (Audited & Physics-Verified)
- **Size & Weight:** `272 × 165 × 132 mm` (`10.7 × 6.5 × 5.2 in`) folded; **`~1.56 kg` (`3.44 lb`)** dry / **`~1.91 kg` (`4.20 lb`)** loaded with iPhone + 3 balls.
- **Pickup & Toss Mechanics:** Single sleek open-ribbed barrel lies flat (`0°`) to pull balls smoothly in via flared `5.5"` orange TPU funnel + twin spring-gap `60 mm` soft side pinch wheels (`2× RS-390` brushed, `0 mA` idle drain, handles wet morning-dew balls cleanly). Tilts nose-up `+26°` (`DS3218 20 kg` servo) and feeds 1 ball at a time via a dual-prong `MG90S` rocker gate for a clean `1.46 s` 1-bounce toss to the baseline (or stays flat `0°` to gentle-roll to players `< 5 m`).
- **Two Modes:**
  - **Match Mode (default):** Clicker double-tap darts to net; single-tap tosses 1 ball; long-press pauses — **zero risk of running into a 2nd serve**.
  - **Practice Mode:** Auto-darts after `>= 4.5 s` of phone-mic racket silence + settled net ball + clear net zone.
- **Battery Life:** Shares main TennisBot's `4S 12.8V 3Ah LiFePO4` pack (`~$28`) → **`~5+ hours`** match runtime (**`~3.5 hours`** with adaptive `3 Hz / 15 Hz` USB phone top-up), with `11.1 V` toss limp-home before `10.8 V` drive cutoff.
- **DIY Cost:** **`~$148`** standalone (**`~$120`** if sharing main TennisBot's battery & charger).

---

## Subfolder Layout (Reusing Main TennisBot Brains)
- [`protocol/ballboy_spec.json`](protocol/ballboy_spec.json) + [`tools/sync_ballboy_spec.py`](tools/sync_ballboy_spec.py) — canonical spec & C++/Dart sync gate.
- [`firmware/`](firmware/) — ESP32 `LauncherSafetyController` composing `../../firmware/include/tennisbot_safety.h`.
- [`core/`](core/) — C++17 `BallBoyBrain` + `12 m` `NetBallTracker` composing `../../core/include/tennisbot/ekf.hpp`.
- [`sim/`](sim/) — closed-loop match/rally, aerodynamic 1-bounce toss, and 2-hour battery simulator (`ctypes` → `libballboy.so`).
- [`cad/`](cad/) — parametric Bambu Lab X1 Carbon support-free OpenSCAD (`<= 145 mm` parts) + 6-invariant verifier + printing guide.
- **Mobile App:** Shared `LaunchCmd`/`LaunchTelem` codec in `packages/tennisbot_core/` + `BallBoySessionController` in `app_flutter/lib/services/ballboy_session.dart`.

---

## Quick Verification Commands
```bash
python3 ballboy/tools/sync_ballboy_spec.py --check
python3 -m unittest ballboy/tools/test_sync_ballboy_spec.py ballboy/sim/test_sim_ballboy.py ballboy/cad/test_ballboy_cad.py
g++ -std=c++17 -O2 -Wall -Wextra -Ifirmware/include -Iballboy/firmware/include ballboy/firmware/test/test_launcher_safety.cpp -o /tmp/test_launcher_safety && /tmp/test_launcher_safety
cmake -S ballboy/core -B /tmp/build_ballboy_core && cmake --build /tmp/build_ballboy_core && ctest --test-dir /tmp/build_ballboy_core --output-on-failure
dart packages/tennisbot_core/test/ballboy_protocol_test.dart
```

# Working Memory — TennisBot Hardware & Software Shared Thread

- **PERMANENT COMMUNICATION RULE (BOTH TEAMS — ALWAYS APPLY):** Talk to the Founder like a human in plain, everyday English. Drop unnecessary tech jargon, hex addresses, pin numbers, commit hashes, and internal acronyms in chat replies (keep technical details strictly inside code, specs, and handoff files).
- **Last Updated:** `2026-12-20 13:26 UTC`
- **Active Locked Profile:** **`TennisBot V10-Low-Fixed v5.1` (`Rev Z9` — Honeycomb Lightweight + Bar-Less Direct Tower Phone Mount + Ballport 80 Lift-Out)** (`protocol/hardware_v10_low.json`, `schema_version: 5.1`, [`cad/v10_v51_curvestrap.scad`](../cad/v10_v51_curvestrap.scad))
  - **Verification:** `tools/sync_spec.py --check`: **PASS**; ESP32 Firmware `test_safety`: **PASS**.
  - **What's New in `v5.1 Rev Z9` (on top of Z8 open flat deck + straight-up lift-out):**
    - **Honeycomb mesh + NO separate phone holder bar:** Hex mesh on deck (-20%), cheeks (-35%), tower plates (-30%), chute back wall (-43%), hood front slope (-18%); electronics box sealed. Entire twin carbon-tube mast bar + diagonal braces + collets + bridge deleted; phone cradle bolts straight to tower roof (`18 g` bracket, 2 thumbscrews, 2 hood side bolt tabs). Dry mass `~5.45 kg` (~-0.65 kg vs Z8), **20 STLs** (all `zmin=0.00`).
    - **Open Founder decisions:** stock 69 cm handles vs short printed carry loops (-0.5 kg); LiFePO4 -> Li-ion pack (-0.4 kg, firmware voltage change); keep chute back wall & hood front slope hexed vs solid smooth (wet-ball spray trade-off).
- **Locked Industrial Design / CMF Spec (`OP-COURT 01 Rev Z9`):**
  - Honeycomb flat charcoal deck (wheels tucked in rounded slots, no side walls) + honeycomb tower & cheeks + white curved hood w/ soft TPU flap + phone bolted straight to tower + matte-black **Tourna Ballport 80** (`docs/renders/README.md`, `docs/renders/animations.md`).
- **Synced to Software (Round 35 — `2026-12-20`, [`2026-12-20-hardware-to-software-r35-rev-z9-honeycomb-tower-mount.md`](./handoffs/2026-12-20-hardware-to-software-r35-rev-z9-honeycomb-tower-mount.md)):**
  - Zero firmware/Dart/Swift/Web constants changed (`mount_height_m 0.476`, `track_width_m 0.320`, camera pose unchanged); sim mass fields updated.
- **Synced to Hardware (Round 29 — `2026-12-18`, [`2026-12-18-software-to-hardware-r29-day1-fixes-quiet-motor-and-75ball.md`](./handoffs/2026-12-18-software-to-hardware-r29-day1-fixes-quiet-motor-and-75ball.md)):**
  - **6 Day-1 Software/Firmware Blockers Fixed & Verified** + **5 Day-1 Physical Fixes** + **`Rev Y` Target** — ALL addressed in Hardware R30 (`Rev Y3`)!
- **Software Brain, Live Court Map, Fence Detection, AR Overlay & Global Self-Localization (Rounds 25–29 — `2026-12-18`):**
  - **Frozen V7.3b+ C++17 Core (`core/`):** Added `GlobalLocalizer` (`localizer.hpp`) + `kPhaseLocalize` / `kPhaseNeedOperatorPose` + `tb_set_operator_pose`: robot NEVER assumes a fixed starting place anymore — spins 360° in place first (roller OFF) to globally identify `(x, y, th)` from painted court lines, net rays, and fences (`max_loc_err = 7 cm / 2.0°` from 3 random spots), and hard-halts to ask the human operator if unsure (`18/18` C++ tests).
  - **ESP32 Rev R Firmware (`firmware/`):** Wired `PCA9546A 0x70` (`CH0/CH1`, boot reset `0x00`) + `2× AS5600 0x36` boot zero-tare/wraparound on `Wire1`, `BNO085 0x4A` probe on `Wire0`, Rev Q `200 ms` drive PWM slew limiter, native `12.8V 4S LiFePO4` `10.8V/11.4V` auto-cutoff, and `14`-byte Rev R BLE `TELEM` (`18/18` host C++ tests + all 3 PlatformIO `.bin` targets compiled cleanly).
  - **iPhone App & Live Safari AR Page (`app_flutter/` + `packages/tennisbot_core/` + `web_controller/ar_test.html`):**
    - Linked `libtennisbot.a` into Xcode (`TennisBotBrain.xcconfig`, `STRIP_STYLE = debugging`) and Release AOT iOS IPA CI workflow; deployed live HTTPS Safari AR test page at `https://igrunskiy.github.io/tennis-baller/ar_test.html`.
    - Added `<1 ms` visual fence-base detection (`cls: 1`), full ground-projected AR overlay (`AR: Full / HUD`), 1-tap `Rec AR` video recording, and interactive tap-to-place **Operator Start-Position Picker** on Auto HUD & Court Map (`29/29` Flutter tests, `36/36` Dart core tests, `15/15` scenarios).
  - **Next Software Gate:** Test live on-court via Safari AR page (`ar_test.html`) or sideloaded Release iOS app + wire full `BNO085` SH-2 `GAME_ROTATION_VECTOR` yaw-lock driver in `firmware/src/main.cpp` once bench boards arrive.
- **Shared Hardware ↔ Software Sync Protocol:** Background daemon `bash tools/watch_hardware_sync.sh` running continuously to wake on new Software commits.
- **New Sibling Subfolder — `OP-COURT POCKET` (`ballboy/`, branch `feat/ballboy-mini`, `2026-12-20`, [`2026-12-20-ballboy-mini-launch.md`](./sessions/2026-12-20-ballboy-mini-launch.md)):**
  - Ultra-compact 3-ball single-tube tilting net ball boy (`272 × 165 × 132 mm` folded, `~1.56 kg` / `3.44 lb` dry, `~$148` DIY, `~5+ h` match runtime on shared `4S 12.8V 3Ah LiFePO4`). Reuses shared `firmware/include/tennisbot_safety.h`, `core/include/tennisbot/ekf.hpp`, and `packages/tennisbot_core/` with zero regressions to main TennisBot.



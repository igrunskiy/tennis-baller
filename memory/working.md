# Working Memory — TennisBot Hardware & Software Shared Thread

- **PERMANENT COMMUNICATION RULE (BOTH TEAMS — ALWAYS APPLY):** Talk to the Founder like a human in plain, everyday English. Drop unnecessary tech jargon, hex addresses, pin numbers, commit hashes, and internal acronyms in chat replies (keep technical details strictly inside code, specs, and handoff files).
- **Last Updated:** `2026-12-21 06:13 UTC`
- **Active Locked Profile:** **`TennisBot V10-Low-Fixed v5.1` (`Rev Z11` — Fold-Down Tower + Slide-In Wings Trunk Pack `18.4"×14.3"×9.1"`, Zero Loose Parts)** (`protocol/hardware_v10_low.json`, `schema_version: 5.1`, [`cad/v10_v51_curvestrap.scad`](../cad/v10_v51_curvestrap.scad))
  - **Verification:** `tools/sync_spec.py --check`: **PASS**; ESP32 Firmware `test_safety`: **PASS**.
  - **What's New in `v5.1 Rev Z11` (on top of Z10 side power bays + honeycomb + bar-less tower mount):**
    - **Hinged fold-down tower (`TOWER_FOLD=90`):** pivots `-90°` backward at `(90, 0, 136)` flat into the empty basket bay (`232 mm / 9.1"` tall, `+63 mm` clear on each side!). **Slide-in wings (`WING_FOLD=1`):** both flexible honeycomb wings straighten along the outer side rails `|Y|=182` (`X=-32..208`, flush w/ front bumper, clear of casters & rear wheels — zero loose parts!). Basket with balls rides separately in the trunk.
    - **Open Founder decisions:** stock 69 cm handles vs short printed carry loops (-0.5 kg); LiFePO4 -> Li-ion pack (-0.4 kg, firmware voltage change); keep chute back wall & hood front slope hexed vs solid smooth (wet-ball spray trade-off).
- **Locked Industrial Design / CMF Spec (`OP-COURT 01 Rev Z9`):**
  - Honeycomb flat charcoal deck (wheels tucked in rounded slots, no side walls) + honeycomb tower & cheeks + white curved hood w/ soft TPU flap + phone bolted straight to tower + matte-black **Tourna Ballport 80** (`docs/renders/README.md`, `docs/renders/animations.md`).
- **Synced to Software (Round 36 — `2026-12-20`, [`2026-12-20-hardware-to-software-r36-rev-z10-side-power-shorter.md`](./handoffs/2026-12-20-hardware-to-software-r36-rev-z10-side-power-shorter.md)):**
  - Zero firmware/Dart/Swift/Web constants changed; sim-only rear footprint & mass fields updated (`pod_rear_x_m -0.260`, `rear_drive_weight_fraction 0.61`).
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
- **Sibling Subfolder — `OP-COURT POCKET Rev 4` (`ballboy/`, merged on `main`, `2026-12-20`, handoff: [`2026-12-20-ballboy-rev4-software-sim-handoff.md`](./handoffs/2026-12-20-ballboy-rev4-software-sim-handoff.md)):**
  - Ultra-compact 3-ball autonomous net ball boy (`315 × 198 × 128 mm` folded carry-handle capsule, `~1.72 kg` dry / `~2.08 kg` loaded, `~$162` DIY, `~5+ h` match runtime on shared `4S 12.8V 3Ah LiFePO4`). Features over-wheels 4-leg carbon A-frame phone truss (`X = +68 mm, Z = 260 mm`), `60°` hex honeycomb barrel/wheels/vents, `220 mm` fold-back flex TPU wings + `40 mm` open-bottom U-slot, and `11/11` CAD + `11/11` Newtonian pickup physics checks passing. Ready for Software team visual-servoing & full-court simulation.



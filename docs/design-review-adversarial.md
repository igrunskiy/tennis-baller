# Adversarial Design Review — App & Simulation Spec v1.0

- **Date:** 2026-12-09 · **Subject:** [`docs/app-requirements-and-design.md`](app-requirements-and-design.md) v1.0
- **Reviewers (read-only red team):** Safety & Robotics (pro) · Vision & Mobile Platform · Scope & Product · Fact-Checker
- **Raw reports:** [`docs/reviews/2026-12-09/`](reviews/2026-12-09/)

## 1. Verdict

**All four reviewers rejected v1.0 for implementation.** The core architecture survives: phone brain, BLE bridge, pure-Dart core, and an Apache-licensed model with a thin native plugin. Five things have to change before coding:

1. **The camera geometry is wrong.** At the 640 px model input a ball is only 8–16 px inside about 1–2 m, so the effective detection radius is about 2.5 m, not the whole court. The horizon sits at `cy≈0.31`, not `0.14`. At the person-stop trigger (0.89 m), only shoes and shins are in frame.
2. **The safety design has gaps that would hurt people.** There is no hardware E-stop. A frozen vision thread keeps sending stale BLE commands that the watchdog cannot see. Remote stop was deferred to Mode 2.0. The 80 ms stop KPI is physically impossible (real latency is about 150–270 ms).
3. **The build order breaks the hardware-first gate.** On top of that, the pickup is no longer locked: a separate review found that V7 does not work as drawn (see `memory/working.md`). Nose geometry, blind-spot coast and intake current all depend on that choice.
4. **The model shortlist fails its own rules.** YOLO26n and YOLOE-26n are AGPL, which clashes with the App Store. RF-DETR uses deformable attention (`grid_sample`), the same op that got D-FINE rejected. It also has an iPhone ANE FP16 wrong-box bug (rf-detr#1692) and needs a 2-graph LiteRT split (about 100 ms end-to-end on a Pixel 8a).
5. **Scope is about 3× too big for an MVP.** v1.0 is roughly 45–60 person-days; a lean cut is 16–22 person-days after hardware passes. The native plugin estimate of about 650 LOC is 4–6× low; expect 2.5–4.5k LOC.

## 2. Consolidated findings (deduplicated, severity-ranked)

| # | Sev | Theme | Finding (sources) | Required change |
|---|---|---|---|---|
| R1 | **Crit** | Geometry | Horizon `cy≈0.307` (4:3, 0.30 m, 21°), so the `cy<0.14` filter lets in balls from adjacent courts. 1° of pitch = 4.9 px and 3° of roll = 34 px. All thresholds are magic numbers tied to a ±1° mount (S-3, V-2, P-2, S-12) | Compute the horizon every frame from the IMU gravity vector. Express **every threshold in ground metres**. Put camera pose (height, pitch, offset to the intake) in `protocol/tennisbot_spec.json`. Add a pre-flight accelerometer tilt check (18–24° tolerance) and a 21° detent on the mount |
| R2 | **Crit** | Pixel budget | Ball px at 640: 8.2 @2 m, 3.4 @5 m, 2.1 @8 m, 1.4 @12 m. Spin-in-place plus the 15 s "empty court" rule returns to the cart early (V-1, S-14) | Capture 1920×1440. Run a full-res horizon-strip tile pass (3×640×192, giving 10 px @5 m and 6.4 px @8 m). Add an **exploration** behaviour (drive to a new vantage point). Measure recall vs distance on a real phone (E1). Trigger empty-court after ≥2 gyro-verified 360° scans, not after 15 s |
| R3 | **Crit** | Person safety | Low mount sees legs only. Per-frame FP of 1% gives ~9 false stops/min. At 5 FPS there are 1–2 frames before contact (S-1, S-3, V-4) | Train close-range shoes and legs. Slow to ≤30% on 1 hit; full stop on 2 of 3 hits. Scale stop distance with speed and FPS (≥1.3 m at T0). Manual-only resume if a person came within 0.8 m. **Evaluate a higher mount (≥0.42 m) or a flatter tilt (~15°)**, decided by E1/E6 |
| R4 | **Crit** | E-stop | `GPIO 23` is optional, normally-open and polled. Software ESTOP auto-clears. "Tap anywhere" means chasing a robot 30 cm off the ground (S-4, S-5) | **Mandatory latching NC mushroom switch that cuts motor VM.** ESTOP latches until an explicit clear. **Remote stop in MVP** (BLE HID clicker ~$3, watch, or a second phone) |
| R5 | **Crit** | Stale vision | The 350 ms watchdog only sees BLE arrival, not camera/NPU freshness (S-2) | Vision-freshness watchdog: `now − lastFrameTs > 250 ms` (350 ms at T2) → `FAULT(VISION_STALE)` and zero commands. Run the FSM synchronously on each frame, with no separate 66.7 ms timer |
| R6 | **Crit** | Sequencing | Phase 1A/1B are scheduled before the pickup is locked, and the pickup is now back open (V7 → Scoop-Flip / V6.1 belt) (P-1, P-4) | Re-sequence into gates (§4) |
| R7 | **Crit** | License | AGPL YOLO26/YOLOE vs the App Store (P-3, S-13, V-3, FC) | User decision D2. Default to an **Apache-2.0 CNN** (YOLOX-Tiny/S) |
| R8 | High | Model risk | RF-DETR: `grid_sample` deformable attention, ANE FP16 wrong boxes (#1692), LiteRT 2-graph + host top-300, native 384 px (gives 4.9 px @2 m) (V-3, FC) | Demote to "benchmark only". Drop it unless an Xcode Core ML report shows full ANE placement |
| R9 | High | FSM scoping | All 9 tiers are evaluated in every mode. A person near the cart or bench causes auto-resume drive-away or kills manual control (S-7) | Mode-scoped priority. MANUAL checks only ESTOP, link and battery. IDLE, PAUSED, READY and FAULT hard-lock (0,0,0) with no auto-resume |
| R10 | High | Net | The net box spans the frame and balls behind the mesh fall inside it, causing a CHASE↔AVOID_NET livelock. Blind coast inside `MotionSmoother` can drive spinning rollers into the mesh. AVOID_NET slew takes 311 ms (S-8, V-6) | Use net line/segmentation plus a "ball beyond net" rejection. Blacklist balls near the net for 8 s. Make BLIND_COAST an interruptible FSM state that is suppressed near the net. 1-tick drive zero on Tiers 1–5 |
| R11 | High | Electrical | TB6612 is under-rated for twin rollers (5–7 A stall). IR sits at the top so it misses a bottom wedge. A full basket gives a false CHUTE_JAM. The 100k/33k divider is outside the ADC linear range. No sag dwell. `vbat<3 V` "USB bench" turns a broken wire into a disabled cutoff (S-6, S-11, pickup review) | MDD3A/DRV8871 plus bulk capacitor, 15 A slow-blow fuse, current sense. 47k/10k divider + 100 nF + `esp_adc_cal`. 1 s dwell + 10.5 V latch. Bench detected via VBUS GPIO. Throat IR. Full basket → BASKET_FULL, not a jam. **Hand to the hardware conversation** |
| R12 | High | Thermal | Black screen faces the sun. Continuous charging adds about 2 W. A 30 s T3 cooldown thrashes. The T-tier mapping contradicts itself (S-9, V-M) | Reflective hood over the screen plus an air gap. Charging off by default. T3 cooldown ≥120 s. Collapse to 2 tiers: normal, and critical stop. Cap exposure at ≤1/500 s |
| R13 | High | Tracker | A 94°/s scan moves the ball 27 px/frame, so IoU is always 0. 1/60 s exposure gives 6.6 px blur (V-5, S-14) | Stop-and-look scanning (pause 150 ms every 30°) or gyro compensation. Time-based `maxAge`. `minHits=1` for balls at low FPS |
| R14 | High | BLE | iOS has no connection-priority API, so jitter false-trips the watchdog. RESET_BALL_COUNT edge race. No protocol version (S-10, P-7) | NimBLE preferred interval 7.5–15 ms. Watchdog 450 ms or CMD at 20 Hz. `reset_epoch` toggle. Block resume until `ball_count==0`. Protocol-version characteristic and handshake |
| R15 | High | Native plugin | LOC 4–6× low. Android (15,15) fps range often unsupported. Samsung ultra-wide only reachable via zoom ratio. YUV→RGB is a CPU copy. `VNCoreMLRequest` defaults to `.centerCrop` (106°→90°). `k1` double-corrects on iOS (V-9) | Re-estimate. One-OS spike first. `.scaleFill`. Use per-device intrinsics, not a fixed `k1` |
| R16 | High | Hidden cost | $99/yr Apple account, Mac CI, two test phones (P-8) | Distribution plan (decision D3) |
| R17 | Med | Ops | No flight recorder. NFRs can't be tested. No firmware flash or motor-polarity wizard (P-7, P-9, P-10) | JSONL ring-buffer log exportable via the share sheet. Measurable bench NFRs. Polarity-invert toggles |
| R18 | Med | Data | 640×480 JPEG capture rules out later high-res training. YOLOE pre-labels miss far balls (V-7) | Full-res capture. ≥2,000 frames. Stock COCO model as the Day-1 baseline. AprilTag for the cart if homing is kept |
| R19 | Med | Doc drift | `architecture.md` and the ADRs still describe a 4-state FSM, YOLOv11, 0.72 thresholds and the `TennisBot-V5` name. 640×640 letterboxing wastes 25% (S-12) | Reconcile into `tennisbot_spec.json`. Native 640×480 input |
| R20 | Low | Mount | Landscape polarity isn't locked (a 180° flip inverts steering). Open-loop skid drift (S-15) | One orientation, keyed in the CAD. ±30% slip in the sim |

## 3. Fact-check corrections to apply

| Claim in v1.0 / conventions | Correction |
|---|---|
| YOLO26 "100% CNN", NMS-free, 40.9 AP | Has C2PSA plus neck PSABlock **attention**. NMS-free is optional: **40.1** e2e (40.9 with NMS). "3–6 ms" was measured on an **Apple M4**, not an iPhone |
| YOLOE-26n as a phone candidate | Ships only as `-seg.pt` (mask/SAVPE overhead) and needs `mobileclip2_b` to bake prompts. Use it as an **offline pre-labeler only** |
| RF-DETR Nano ~22–26 ms | That figure is model-only on an S26. Pixel 8a is ~100 ms end-to-end with a 2-graph split. iPhone ANE FP16 gives wrong boxes (#1692). Nano–Large = Apache; Atto/Femto/Pico/XL/2XL = PML |
| D-FINE 150–450 ms | Measured only for **D-FINE-S** at 640. N and DEIMv2 are unbenchmarked |
| YOLO12 slow on ANE | Ultralytics cites CPU throughput, memory and training instability. The ANE claim comes from a third party |
| yolo-flutter-app#292 justifies a native plugin | Android `LensFacing.backWide` was merged in **PR #478 (Apr 2026)**. The plugin is still justified by headless OLED, AF/AE lock and the iOS ultra-wide |
| `US11033780B2` = Tennibot patent (`conventions.md`) | **Wrong.** It is owned by an individual and **expired** (fees not paid, 2025). Remove it |
| SeekerBot 6.5–8 kg, phone not mounted | 8 kg, $1,499 list / $999 sale. One retailer lists iPhone wide-angle compatibility |
| Tennibot $2,275–$3,500, tray | $2,275 standalone ($3,500 is the crossed-out MSRP). Easy-remove net bag |

## 4. Re-sequenced build order (gated)

```mermaid
flowchart LR
  G0a["Gate 0a: phone perception experiments E1-E7 (tripod, under 1 day each)"] --> G0c
  G0b["Gate 0b: pickup lock (Scoop-Flip / V7-fixed / V6.1) + electrical fixes R4 R11"] --> G0c
  G0c["Gate 0c: mount height/tilt + capture res + model family locked; spec.json v1"] --> G1
  G1["Gate 1: mounted data 2000+ full-res frames on locked chassis"] --> G2
  G2["Gate 2: lean core + 1-OS native plugin + 1 Apache model -> autonomous 10 balls"] --> G3
  G3["Gate 3: 2nd OS, hardening, field log; 25+ balls autonomous"] --> L["Later: sim_web, cart homing, Coach, Mode 2.0"]
```

Gate 0a counts as **hardware-gate work** because its results set the mount height and tilt, which go into the CAD:

| Exp | What | Decides |
|---|---|---|
| E1 | Tripod at 0.30 m and 0.45 m, tilt 15° and 21°. Balls at 1–12 m. Stock COCO `sports ball` at 640, 1280 and strip crops; 0.5x vs 1x lens | Mount, capture resolution, crop strategy |
| E2 | Distortion correction on/off; intrinsics dump on an iPhone and 2–3 Androids | Undistortion approach |
| E3 | Xcode Core ML performance report and LiteRT `benchmark_model`: YOLOX-S/Tiny, YOLO26n, RF-DETR-N | Model family |
| E4 | ~90°/s spin with gyro logging: blur and track continuity | Scan strategy, exposure cap |
| E5 | 45-min sun soak with the screen hood, charging on vs off | Thermal design |
| E6 | Legs-only person recall; 5 min of empty court → false stops/min | Person-stop policy |
| E7 | Balls behind and under the net | Net formulation |

The only software allowed before Gate 2 is `tennisbot_core`: the FSM, tracker and codec, with `dart test`, all parameterised in metres. It doesn't depend on the hardware, so it can't go stale.

## 5. Lean MVP cut-line (~16–22 pd after Gate 0)

- **In:**
  - FSM of about 8 states: IDLE, MANUAL, PAUSED, SCAN (stop-and-look + explore), CHASE, BLIND_COAST, WALL/NET_AVOID, FAULT, plus BASKET_FULL (pause and chime).
  - Vision-freshness watchdog, hardware and remote E-stop.
  - One Apache model, one OS first.
  - Pre-flight IMU tilt check, OLED HUD with audio, JSONL flight log, protocol handshake, motor-invert toggles.
  - Replay of real phone video through the core (Layer B, minimal).
- **Deferred:** Layer A browser sim and 2×2 split screen, return-to-cart and the `tennis_cart` class, Coach 50, tank mode, dataset ZIP studio, T1/T2 thermal tiers, Mode 2.0 depth/pose seams, YOLOE on the phone.

## 6. Decisions needed for sign-off (replaces spec §7)

- **D1. Accept the gated re-sequence (§4),** including running E1–E7 now in parallel with the pickup bench tests.
- **D2. Model license:**
  - (a) Apache-only. This is App Store safe and the recommended option.
  - (b) An AGPL open-source app, Android/sideload first.
  - (c) Buy an Ultralytics Enterprise license.
- **D3. Platform for the first spike and distribution:**
  - (a) Android APK first. No Mac needed and the cheapest option.
  - (b) iOS first. Needs a Mac and $99/yr.
- **D4. Safety hardware in MVP:** a mandatory latching NC E-stop on VM, plus which remote stop: BLE HID clicker, watch, or a second phone.
- **D5. Mount:** allow raising the phone to ≥0.42 m and/or a flatter tilt if E1/E6 show it is needed. This affects the pickup CAD.
- **D6. Electrical changes R11:** these go to the hardware conversation alongside the pickup lock.
- **D7. Simulator:** cut Layer A (browser) from the MVP and keep `dart test` plus real-video replay.

## 7. Decisions taken (2026-12-09)

| # | Decision | Rationale |
|---|---|---|
| D1 | **Accept the gates, slimmed down.** Gate 0a = E1 (pixel budget/recall vs distance, mount height), E3 (on-device latency), E5 (sun soak). E2/E4/E6/E7 fold into the Gate 1 data collection | Simplicity |
| D2 | **Permissive only (Apache/MIT/BSD code and weights)** — user | App Store safe |
| D3 | **iOS first** — user. CI on free GitHub Actions macOS runners (public repo). A free Apple ID works for installing on a device; $99/yr only for TestFlight | |
| D4 | **Skipped** — user. No dedicated E-stop or remote stop. Mitigations at no cost: a top-mounted main power switch, a latching software ESTOP, the vision-freshness watchdog, and the person-stop rules | $200 budget |
| D5 | **Mast height parametric 0.30–0.45 m** plus a tilt detent and a keyed orientation; E1 picks the value | Printed part, $0 |
| D6 | **Electrical fixes sent to the hardware thread** ([handoff](../memory/handoffs/2026-12-09-app-to-hardware.md)). Each is ≤$1 or firmware-only. A current sensor is replaced by a limit-switch timeout | $200 budget, simplicity |
| D7 | **Layer A browser sim cut.** Keep `dart test` plus real-video replay | Simplicity |
| — | **Resolution:** one CNN, near pass at 640×480 plus a full-res horizon-strip far pass ([ADR-0006](../memory/decisions/0006-vision-model-license-platform-hires.md)) | |

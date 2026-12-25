# Long-Term Conventions & Learned Lessons

> **Tier 3 (Long-Term Memory):** Durable engineering preferences, constraints, tooling quirks, and lessons promoted from short-term working memory or `/learn`. Legacy V1–V4 notes are archived in [`memory/archive/conventions-v1-v4-legacy.md`](../archive/conventions-v1-v4-legacy.md).

## Product & User Constraints (Non-Negotiable)
- **Two Sibling Robots, Shared Brain:**
  - **Main `TennisBot` (`V10-Low-Fixed v5.1` / `Rev Z15`):** Full-court autonomous ball collector (`Tourna Ballport 80` lift-out hopper, silent `Ø115 mm` hub wheels + Dual Mini VESC, reversible `25GA-370` intake, `1.5"` soft-rubber beveled swivel casters, 4-sensor stack: `ESP32 + BNO085 + LD2410C radar + 2× KW11 wing switches`, `~$470` DIY Proto #1).
  - **Sibling `OP-COURT POCKET` (`ballboy/`, `Rev 7.1`):** Tennis-bag-portable 3-ball net ball boy (`380 × 261 × 190 mm` folded, `2.26 kg` dry / `2.64 kg` loaded, direct-drive transverse front wheels, sealed steel `CY-16A` rear ball caster, spot-welded `3S 18650 XT60` battery + `$6` wall charger, motorized `528 mm GT2` indexed pusher sled, `18× M8` epoxy-potted nut flywheels, 12 m 3-LED/piezo/rear-button court-feedback kit, `~$179–183` all-in or `~$176–180` w/o optional `$3` PC guard; `$0` Apple Watch or `+$12` wrist band).
- **3D-Printable Simplicity (Bambu Lab X1 Carbon):** User owns a **Bambu Lab X1 Carbon (`256 × 256 × 256 mm` enclosed CoreXY + AMS)**. Design all parts for **minimal/zero supports**, keeping 1-piece structural plates `<= 245 mm` to clear the front-left filament-cutter exclusion zone. Print structural parts in **PETG / ASA** (for hot summer car trunks) and flexible parts in **TPU 90A/95A via the rear external spool** (never through the AMS).
- **Cross-Platform Smartphone Brain (iOS & Android):** Both robots share the **Rev Z14d white open-skeleton phone mount** (1-second `+Y` living-flex snap-latch, open rear touchscreen & `-Y` USB-C, dead-center `5010` 5 V silent cooling fan, rounded `R12` sun brim, plus optional snap-on `3 mm` polycarbonate shield on BallBoy). Run CoreML (iOS) / LiteRT (Android) through Flutter.
- **No Active Rotating Side Brushes:** Use passive flexible TPU wings only (smooth tapered `78 → 60 mm` wings on TennisBot; flared `248 mm` ski-tip wings on BallBoy).
- **IP / Patent Hygiene:** Reactive vision + manual lift-out basket avoids Tennibot's pending court-line digital mapping + net-mounted base station claims (`US20240218863A1`). Note (fact-check 2026-12-09): `US11033780B2` is expired (fee-related). This is not a freedom-to-operate opinion.

## Engineering & Review Conventions
- **Problem → Metric → Evidence First:** Define the real-world problem, measurable pass/fail metrics, and objective proof before changing CAD or code.
- **Hardware-First Prototyping Gate:** Prove mechanical ball pickup/toss on a real bench/court rig before deep vision/AI tuning.
- **Zero Bullshit Physics & Real Packaging:** Verify millimeter-grade packaging, real component datasheets, and true SI physics in Python *before* generating photorealistic renders. Renders must match CAD 1-to-1.
- **Zero-WebGL Visual Proof:** The AntiGravity app does not support WebGL. Every interactive 3D CAD viewer, cutaway, or court replay MUST follow [`.agents/skills/tennisbot-replay-rendering/SKILL.md`](../../.agents/skills/tennisbot-replay-rendering/SKILL.md) (pure 2D Canvas, `<= 440 px`, verified in Chrome DevTools with `0` console errors + screenshot check).
- **Tiered Review & Authorized Model Tiering:** Follow [`.agents/skills/first-principles-hardware-review/SKILL.md`](../../.agents/skills/first-principles-hardware-review/SKILL.md) — automated scripts + self-check for normal edits; multi-expert reviewers ONLY for major architecture changes or pre-print sign-off (max 2 rounds, git checkpoint each round). Use `flash` for routine lookups, doc edits, test runs, and 3D viewer checks; reserve main model (`inherit`/`pro`) for deep physics, packaging/DFM, and architecture sign-off.
- **Cross-Team Sync Gates:** Keep protocol/pin parity enforced automatically via `tools/sync_spec.py --check`, `ballboy/tools/sync_ballboy_spec.py --check` (includes unique ESP32 GPIO check + Swift iOS/Watch BLE wire-layout parity), and `.agents/scripts/memory_sync_hook.py`.

## Safety, Court & Hardware Constraints
- **Dead-Man Watchdog:** ESP32 MUST cut all motors if BLE commands stop for `> 250–350 ms` or on disconnect.
- **Bidirectional Jam Protection (BallBoy):** `600 ms` stall guard cuts flywheel power on BOTH inward pickup AND forward toss/roll (`|slew| > 40%` with `< 200 RPM`), plus `1900 ms` sled feed timeout.
- **Person & Net Safety:** Pause immediately when a person is too close; never run intake rollers in reverse-pull against a net; zero reverse-unjam drive surges on BallBoy.
- **Battery & High-Current Safety:** Never use coil-spring 18650 holders for high-current launchers — use spot-welded packs with `XT60` + `BMS` + inline blade fuse + main rocker E-stop switch (`3S 18650`: `9.9 V` cutoff / `10.2 V` limp / `10.5 V` recover on BallBoy; `4S LiFePO4`: `10.8 V / 11.4 V` on TennisBot).
- **Outdoor Smartphone Thermal Management:** Default **Cool Dimmed** docked screen (paired with 3-LED status bar + 85 dB piezo chirp on BallBoy), `5010` 5 V dead-center back fan, white sun brim, and `3 Hz` parked / `15 Hz` active vision pacing (and ESP32-switched USB-C charge gating above 35% in hot sun on TennisBot).
- **Acoustic Etiquette:** Use `20 kHz` PWM (zero audible motor whine) and spin rollers down to `0 RPM` when parked/scanning.

## Tooling & Build Notes
- Remote Antigravity cloud VMs run Linux (Ubuntu 24.04): ESP32 firmware tests, C++17 core tests, Python physics/CAD verifiers, OpenSCAD STL export, and Dart/Flutter unit tests run directly here; iOS `.ipa` builds, Xcode signing, and physical iPhone/Watch deployment require macOS.
- Keep `AGENTS.md` under `8 KB` and commit/push `memory/working.md` checkpoints at milestones.

## Learned Lessons
1. **ITF Tennis Ball Real Physics (`Ø 67.0 mm`, `65.4–68.6 mm` tol, `58 g`, `~80 N` @ 6–7 mm compression):**
   - Rigid pinch gaps stall small gearmotors — compliant spoked TPU 90A/95A wheels are mandatory to absorb worn `65 mm` through fresh `69.5 mm` balls.
   - Morning-dew wet balls drop felt-rubber friction from `μ ≈ 0.90` down toward `μ ≈ 0.35`; keep bite angle `α <= 20°` and always stress-test wet (`μ = 0.35`) in simulation.
2. **Motorized Indexed Sled Beats Spring-and-Gate Uphill (`OP-COURT POCKET` Rev 6.5 Lesson):**
   - A rear gate behind Ball #1 cuts spring push force to `0 N` on a `+26°` uphill barrel so Ball #1 rolls backward (`23.8 mm`) instead of feeding. A motorized offset `528 mm GT2` belt pusher sled + exit IR active brake delivers `3/3` reliable single-ball launches dry & wet with zero double-feeds.
3. **Spot-Welded Pack + Sealed Steel Caster + Epoxy-Potted Flywheel Weights (`Rev 7.1` Lesson):**
   - Coil-spring battery holders add `50–150 mΩ/cell` and melt or brown-out under `10–12 A` launch surges; bare printed plastic rear skids suffer heavy sand/grit drag on hard courts; loose `M8` flywheel nuts cause `130 Hz` camera vibration unless epoxy-potted and static-balanced (`< 0.1 g`).
4. **3D Preview Projection Gotcha:** In custom pure-2D-Canvas 3D viewers, verify Z-depth sign and equal X/Y focal scaling so spheres never render elliptical and Top/Bottom views never invert.
5. **Competitor Fact-Check:** SeekerBot 2.0 (`$999–$1,499`, `6.5–8 kg`) uses onboard compute; Tennibot Rover (`$2,275–$3,500`, 90 balls) uses dedicated hardware. Neither offers an open, 3D-printable sub-`$200` smartphone-brain DIY ball boy.

# Long-Term Conventions & Learned Lessons

> **Tier 3 (Long-Term Memory):** Durable engineering preferences, constraints, tooling quirks, and lessons promoted from short-term working memory or `/learn`.

## Product & User Constraints (Non-Negotiable)
- **Budget:** Must stay **under \$200 DIY** (targeting ~\$90–\$120 hybrid sourcing: buy 3S LiPo + charger locally to avoid hazmat shipping delays; order motors, drivers, ESP32, switches via AliExpress Choice; or ~\$155 all-local Amazon/Pololu).
- **3D-Printable Simplicity (Bambu Lab X1 Carbon):** User owns a **Bambu Lab X1 Carbon (`256 × 256 × 256 mm` enclosed CoreXY + AMS)**. Design all parts for **zero supports**, keeping 1-piece structural plates `≤ 245 mm` to clear the front-left filament-cutter exclusion zone. Print structural parts in **PETG** (or **ASA / PETG-CF** for hot summer car trunks) and flexible parts in **TPU 95A via the rear external spool** (never through the AMS).
- **Cross-Platform Mobile (Both iOS & Android Required):** Customer mounts their own smartphone on a car-style expandable arm (`17 mm` ball head + \$4 spring clamp), charging continuously via `90°` USB-C while docked. Push modern 2nm mobile NPUs (CoreML on iOS, LiteRT/TFLite on Android) while balancing complexity via Flutter.
- **No Ultrasonic Sensors:** Vision-only obstacle/net/person awareness, supplemented only by cheap mechanical switches (`2× KW11-3Z` arm micro-switches) and `1×` IR break-beam ball counter.
- **No Active Rotating Side Brushes:** Use passive flexible TPU wall-wiper arms only.
- **Zero Unloading Servos:** Use a deep top lift-out basket that pours directly into a regular tennis ball cart.
- **IP / Patent Hygiene:** Reactive vision + manual lift-out basket deliberately avoids Tennibot's patent claims around court-line digital mapping + net-mounted base station (`US20240218863A1`, pending). Note (fact-check 2026-12-09): `US11033780B2` (automated ball-transfer into a launcher) is owned by an individual, not Tennibot, and is **expired (fee-related)**, so it is not an active constraint. This is not a freedom-to-operate opinion.

## Engineering Conventions
- **Hardware-First Prototyping Gate:** Prove mechanical ball pickup on a real court (bench rig → 10/10 balls open-floor + wall) *before* debugging vision/AI software.
- Keep detection, tracking, control FSM (`BallChaseFsm`), and BLE transport modular so logic can be unit-tested offline on Linux CI/remote VMs without physical hardware or macOS/Xcode.
- Document every BLE protocol message or state-machine change in [`memory/long-term/architecture.md`](./architecture.md) alongside firmware & app updates.
- Verify all CAD geometry and ball-intake mechanics with exact mm-grade vector/force math (Python scripts) before finalizing STLs.
- **Always Render Preview + Print Breakdown After Every Structural Change (User Preference):** Whenever structural CAD geometry changes, ALWAYS render an updated interactive 3D preview (`<agent-embed>`) showing the exact new structure AND include a concise high-level breakdown of printed plates, parts, mass, and Bambu Lab X1C print time.

## Safety, Court & Hardware Constraints
- **Dead-Man Watchdog:** ESP32 MUST cut all motors if BLE commands stop for `> 350 ms` or on disconnect.
- **Person Hard-Stop:** Pause immediately whenever `person` enters the close frame region (`bottom > 0.48`).
- **Net Entanglement Prevention:** Never run intake rollers in reverse-pull against a net; immediately stop rollers (`roller_pct = 0`) and reverse drive when `tennis_net` is close or bumped.
- **3S LiPo Safety:** Mandatory `10A` inline blade fuse, main rocker switch, common ground across all modules, multimeter-verified `5.00V` on `MP1584` before powering ESP32, and firmware low-voltage cutoff at `9.9 V` (`3.3 V/cell`).
- **Non-Marking Court Contact:** Only use non-marking light-gray/blue rubber/silicone drive tires and soft PU swivel casters (`30–35 mm`) or PTFE skids — never black rubber or tiny metal ball casters that scratch painted acrylic courts or snag on sand/cracks.
- **Outdoor Smartphone Thermal Management:** Cap inference to `15 FPS`, render pure-black OLED HUD, include a white PETG clip-on sun-shade visor over the phone back, and avoid aggressive fast-charging (`5V/1–2A` max) under direct summer sun.
- **Acoustic Etiquette:** Use `20 kHz` PWM (zero audible motor whine) and spin intake rollers down to `0 RPM` during `SCAN`, ramping up only during `CHASE`.

## Tooling & Build Notes
- Remote Antigravity cloud VMs run Linux (Ubuntu 24.04): ESP32 PlatformIO firmware, Python ML/physics scripts, OpenSCAD CAD, Web Bluetooth controller, and Dart/Flutter logic unit tests run directly here; iOS `.ipa` builds, Xcode code signing, and physical iPhone deployment require macOS.
- Keep `AGENTS.md` under 8 KB and follow the 5-minute git sync rule (`git pull --rebase origin main` before edits, commit & push memory updates promptly).
- **Subagent Model & Quota Tiering (User Preference):** Match subagent models to task complexity to stretch quota cleanly — use `flash` / `flash_lite` for scaffolding, unit tests, fixture/trace generation, UI wiring, and quick lookups; reserve `pro` / `inherit` for deep architecture, native Swift/Kotlin CoreML/LiteRT glue, safety-critical FSM invariants, and complex debugging. Reuse idle subagents via `send_message` when continuing their track.

## Learned Lessons
1. **ITF Tennis Ball Real Physics (`Ø 67.0 mm`, `65.4–68.6 mm` tol, `58 g`, `~80 N` @ 6–7 mm compression):**
   - Rigid pinch gaps stall small gearmotors — compliant deformation (spoked TPU 95A wheels, soft EVA foam, or spring-damped rollers) is mandatory to absorb worn `65 mm` through fresh `69.5 mm` balls.
   - Loose-packed balls occupy **`~265 cm³` each**: a low `30 mm` single-layer bin only holds ~8–10 balls! Realistic **32-ball capacity requires `8.5–9.0 L`** (`208 × 282 × 144 mm` deep basket) and therefore a **`~150 mm` vertical lift** into the top of the basket (50 balls = `13.5 L`, `380 mm` long).
2. **Why Slow Single Overhead Rollers Fail (V5 Lesson):** Exact vector geometry showed a slow (`200 RPM`) single `Ø 72 mm` roller either clips the chute, lets stationary balls bounce off the chute lip, or loses contact `27.5 mm` below the `150 mm` crest; a single CCW roller rejects stationary balls at floor level. Lifting `150 mm` requires either continuous contact (belt elevator), ballistic high-RPM fling/launch (`800–1000 RPM` twin side rollers), or a large paddle scoop.
3. **Wet-Ball Friction Margin:** Morning-dew tennis balls drop felt-rubber friction from `μ ≈ 0.90` down toward `μ ≈ 0.35`. Keep side-roller bite angle `α ≤ 18–20°` (`μ_min ≤ 0.32–0.36`, e.g., `Ø 76–80 mm` ribbed TPU/EVA wheels) rather than relying on dry-court `μ` alone.
4. **3D Preview Projection Gotcha:** In custom canvas 3D viewers, verify Z-depth sign (`depth = -ry * cp + rz * sp`, positive = closer to camera) so Top vs. Bottom views don't invert, and verify phone tilt sign (`20–22°` downward from vertical, not `70°`).
5. **Competitor Fact-Check:** SeekerBot 2.0 (\$999–\$1,499) uses onboard cameras/compute (phone is companion app only, NOT mounted on robot) and weighs `6.5–8 kg`. Tennibot Rover (\$2,275–\$3,500) holds 90 balls with a front roller intake + removable tray. Neither offers a sub-\$200 phone-brain DIY architecture.

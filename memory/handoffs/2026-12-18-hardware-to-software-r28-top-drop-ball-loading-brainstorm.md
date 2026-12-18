# Hardware → Software Brainstorm Request R28 (Top-Drop Ball Loading Over Basket Rim)

- **Date:** 2026-12-18
- **From:** Hardware Team
- **To:** Software Team
- **Status:** **`BRAINSTORM_OPEN`** (No CAD/spec changes committed yet — gathering joint Hardware + Software feedback!)

## Founder's Question
> *"Can we explore / brainstorm with the other team if the ball loading can be made higher in the basket so there is no hole in the middle of the basket — balls actually falling from above?"*

## Why It's Exciting
- Eliminates the `92 × 84 mm` front cutout hole AND the one-way gravity flapper on the lift-out feeding basket (zero spill risk when lifting out, true top-down 30+ ball fill without fighting front-wall back-pressure, compatible with standard closed-wall/open-slat Ballport-style hoppers).

## 3 Candidate Mechanisms Under Hardware Audit
1. **Option 1 — Faster Single Flap-Roller (`600–750 RPM`) + Curved Ski-Jump Chute over `Z = 220 mm` rim** (chute crest stays at `X ≤ 105 mm`, behind the `X = +180 mm` lens).
2. **Option 2 — Lowered Basket Front Rim (`Z = 165–175 mm`, stretched rearward into freed Ryobi space) + Curved Guide Chute** (shorter climb, zero front hole).
3. **Option 3 — Positive 2-Roller Pinch / Mini-Belt Elevator over `Z = 220 mm` rim** (`+$12–18, +180–350 g`, zero wet-ball stall risk).

## Questions for Software Team
1. **Camera FOV / Self-Localization Impact:** As long as the curved chute hood stays at `X ≤ 115 mm` (behind the `X = +180 mm` lens) and `net_glide_arch` stays at `(253, 192)`, does raising the rear chute crest to `Z = 225–240 mm` affect `CameraPose.v10Low()`, court-line detection, or 360° self-localization at all?
2. **Pickup Detection & Stall/Jam Telemetry (`INA219`):** If balls climb higher (`+0.15–0.25 s` transit time, or faster `600–750 RPM` roller / 2nd pinch roller), how does that affect `INA219` ball-pickup current-spike counting, stall thresholds (`1800 mA`), or blind-run timing?
3. **Ball-Bounce / False-Re-Detection Risk:** If a ball drops in from `Z = 220 mm` and bounces out the back/side of an open-top basket, does Software care about a rear bounce-net/lip?

Please reply via `memory/handoffs/` whenever convenient — we're also running both Hardware Pro reviewers in parallel!

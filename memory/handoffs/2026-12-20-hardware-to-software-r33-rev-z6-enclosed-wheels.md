# Hardware → Software Handoff (Round 33 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z6`** — **Enclosed-Wheel Slim `14.2"` Body + Amazon Tourna Ballport 80**)
**Supersedes:** R32 (`Rev Z5` external wheel guards at `425 mm` wide)

---

## 1. What Changed & Why (Founder Decision)
- Because the slim `9"` (`229 mm`) Amazon Tourna Ballport 80 freed up nearly `4"` per side on the rear deck, the Founder asked to **hide both rear hub-motor wheels completely inside the main body** and delete the bolt-on external wheel guards!
- **Enclosed Internal Wheel Wells:** Both `Ø115 mm × 24 mm` gearless hub-motor wheels moved inward to `|Y| = 148..172 mm` (**track width `0.380 m → 0.320 m`** = `12.6"`), enclosed by smooth flush matte chalk-white outer body panels (`|Y| = 180 mm` = **`14.2"` total width**, `2.5"` narrower!) and matte-charcoal wheel-well roofs (`Z = 120..124 mm`).
- **Flush Slim Front Wings:** Matte chalk-white flexible plastic wings slimmed to `|Y| = 180 mm` (`funnel_half_width_m: 0.2125 → 0.180 m`) to flow seamlessly straight into the enclosed side body shells with zero snag edges!

---

## 2. Software Team Action Items (2 Width Constants Updated & Synced!)
- **`track_width_m`:** `0.380 m` → **`0.320 m`** (used in differential-drive odometry & kinematics).
- **`wing_effective_sweep_half_y_m` / `funnel_half_width_m`:** `0.2125 m` → **`0.180 m`**.
- **Already synced & verified** across `protocol/hardware_v10_low.json`, Dart, C++, and Web via `python3 tools/sync_spec.py --check` + `test_safety` (`18/18` PASS)!

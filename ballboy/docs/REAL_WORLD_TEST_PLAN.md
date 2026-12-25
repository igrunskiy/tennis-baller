# OP-COURT POCKET — Real-World Test Plan (Step 1B + Step 3)

Simulations only catch logic and math bugs. **Do NOT print all 23 STLs until these two real-world gates pass.**

---

## Gate 1 — 2-Minute Real iPhone Court Video Test (Zero Hardware Needed)

### What to Film (Next Time You're at a Court)
Hold your iPhone **horizontally (landscape, 1x wide lens, 1080p 30 fps)** about **30 cm (1 foot) off the ground** right beside the net post, tilted slightly down along the net. Record one continuous 2-minute clip (or 5 short clips) covering:

1. **Net shadow ball (20 s):** Place 1–2 balls right against the bottom of the black net in harsh sun/shadow.
2. **Rolling & net-rebound ball (25 s):** Roll a ball gently toward the phone (`1–2 m/s`), and bounce a ball off the net so it rolls back onto the court.
3. **Distractor trap (25 s):** Stand 3–4 m away wearing bright/yellow shoes or place a yellow-accented tennis bag / ball hopper on the sideline bench.
4. **Close bystander safety walk-by (20 s):** Have someone walk directly past the net post `1.0–1.5 m` in front of the phone while a ball sits by the net behind them.
5. **Motion blur pan (20 s):** Walk/pan smoothly 4 m along the net at brisk walking speed (`~1.5 m/s`) toward a ball on the ground.

### How to Run the Real-Video Audit
Drop your `.mov` or `.mp4` into the repo and run our exact iPhone detector + compiled C++ brain harness:

```bash
python3 ballboy/tools/eval_vision_replay.py \
  --tilt-deg 16.0 \
  --fps 5 \
  --out-dir /tmp/real_court_eval \
  path/to/your_court_clip.mov
```

### Pass / Fail Scorecard
| Metric | Pass Target |
|---|---|
| Real net-ball detection (sun & shadow) | **>= 95%** of frames |
| False darts on shoes, bags, hopper, or next-court balls | **0** |
| Close bystander (`< 2.0 m`) safety stop | **100%** (zero darts/tosses while close) |

---

## Gate 2 — 3-Hour Physical Bench & Outdoor Radio Gate (Before Full Print)

Print **only these 4 core launcher parts (~3 hours, ~20% of total filament)** first:
- `spoked_wheel_tpu` (×2, potted with `18× M8` hex nuts + static balanced)
- `barrel_front`
- `pusher_sled` (with `GT2` belt + `JGA25-370 300 RPM` + `KW11` home switch)
- `intake_cowl`

Wire them on the bench to your `ESP32` + `XY-160D` + `DRV8871` + spot-welded `3S 18650` pack + docked iPhone.

### 5 Pass / Fail Bench Checks
| # | Test | How to Measure | Pass Criteria |
|---|---|---|---|
| **1** | **Flywheel balance & camera jello** | Record 10 s of iPhone video from the cradle while flywheels spin at `6,500 RPM` | Crisp image — **zero** wavy rolling-shutter jello |
| **2** | **Court noise etiquette** | Measure sound with a phone dB meter `10 m` away at `6,500 RPM` | **<= 65 dBA** (quiet enough for public courts) |
| **3** | **Wet & worn 3-ball feed** | Load 3 wet balls (dipped in water), then 3 worn balls; fire all 3 at `+26°` tilt | **3/3** single launches each, **0** jams, **0** double-feeds |
| **4** | **3S 18650 voltage sag** | Log pack voltage during `6,500 RPM` launch spin-up (`~12 A` burst) | Stays **>= 10.5 V** (never trips `10.2 V` limp-home early) |
| **5** | **12 m outdoor Watch + BLE link** | Put phone + ESP32 by net post (Cool Dimmed mode in direct sun); walk to baseline (`12–15 m`) with Apple Watch; tap `BALL` ×20, `CLEAR` ×20, hold `FREEZE` ×10 | **< 300 ms** response, **100%** `FREEZE` stops, **0** unexpected watchdog disconnects |

**Only print the remaining 19 chassis/mast STLs after all 5 bench checks pass.**

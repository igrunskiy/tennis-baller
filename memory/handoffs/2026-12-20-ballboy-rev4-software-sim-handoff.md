# Hardware → Software Handoff: OP-COURT POCKET Rev 4 Simulation & Control

**Date:** 2026-12-20  
**Scope:** `ballboy/` subfolder (3-ball autonomous net ball boy — shares `core/` EKF, `firmware/` `SafetyController`, and `packages/tennisbot_core/` BLE with main TennisBot).

## 1. Locked Rev 4 Physical & Kinematic Parameters (Verified by 11 CAD Invariants)
Source of truth: [`ballboy/protocol/ballboy_spec.json`](../../ballboy/protocol/ballboy_spec.json) and [`ballboy/cad/ballboy_pocket_3ball.scad`](../../ballboy/cad/ballboy_pocket_3ball.scad).

| Parameter | Value | Notes for Simulation |
|---|---|---|
| **Folded Capsule** | `315 × 198 × 128 mm` | Built-in 4-leg truss carry handle, `1.72 kg` dry / `2.08 kg` loaded |
| **Drive Stance** | `180 mm` track (`X = +70 mm`), `Ø 65 mm` wheels | Forward drive axle + `Ø 16 mm` rear steel ball-caster (`X = -84 mm`) |
| **Longitudinal CG** | `X = 60.8..61.9 mm` (`< 70 mm` axle) | Statically pitch-stable in all 4 states (loaded/empty, with/without phone) |
| **Camera Pose** | `X = +68 mm`, `Y = 0`, `Z = 260 mm` | Mounted directly over front drive wheels on 4-leg carbon A-frame (`< 15 cm` blind spot, zero wobble) |
| **Barrel Tilt States** | `-8.0°` pickup / `0.0°` park & close-roll / `+26.0°` launch | Pivot at `(X = -16 mm, Z = 74 mm)`; `44 mm` vertical & `50 mm` motor-pod clearance to phone |
| **Intake Geometry** | `220 mm` closed ski-tip TPU wings + `40 mm` open-bottom U-slot | Closed return rail to wheel cheek (zero net hook on parallel sweep); `±70 mm` capture; `BallBoyBrain` stages at `x = 0.65 m` & backs straight out (`x < 0.55 m`) |
| **Pinch Rollers** | Twin `60 mm` honeycomb airless TPU (`60→64 mm` wet flex) | `1,150 RPM` pickup, `1,800 RPM` flat close-roll (`< 5 m`), `3,150 RPM` service toss, `6,500 RPM` baseline 1-bounce toss |
| **Battery** | `4S 12.8V 3Ah LiFePO4` (`2S+2S` saddle cheeks) | `11.1 V` toss limp-home, `10.8 V` drive cutoff (`~5+ hr` robot-only / `~3.5 hr` w/ USB phone top-up) |

## 2. Existing Simulation Baseline Already on `main`
- [`ballboy/sim/sim_ballboy_match.py`](../../ballboy/sim/sim_ballboy_match.py) — closed-loop `ctypes` (`libballboy.so`) match/rally, 1-bounce aerodynamic toss, and 2-hour battery sim.
- [`ballboy/sim/sim_pickup_physics.py`](../../ballboy/sim/sim_pickup_physics.py) — `0.5 ms` Newtonian contact-physics pickup sim (`11/11` cases passing: open court, wet dew, `+65 mm` flex-wing miss, and sagging net).

## 3. Recommended Next Software Simulation Milestones
1. **End-to-End Court Visual-Servoing Sim (Rev 4 Camera at `X = +68 mm, Z = 260 mm`):**
   - Model the exact `X = +68 mm, Z = 260 mm` camera homography & `< 15 cm` near-field blind spot during net-dart approach and final `220 mm` wing alignment.
   - Stress-test `3 Hz` parked watch → `15 Hz` active dart switching, Practice-mode `>= 4.5 s` silence gating, and Match-mode clicker double-tap / abort-on-player (`< 2.0 m`).
2. **Multi-Ball Net-Cluster & Return-Toss Accuracy Sweep:**
   - Simulate 3 consecutive net-ball pickups (including balls resting directly against the sagging net tape & doubles sideline) followed by 3 single-ball 1-bounce returns (`5 m`–`12 m`) and `< 5 m` flat rolls under ±5 mph wind & battery sag (`12.8 V → 11.1 V`).
3. **Interactive HTML Court Replay (`tennisbot-replay-rendering` compliant):**
   - Top-down court + side-profile ballistics replay showing parked sideline watch → dart → scoop → park → player call-back → 1-bounce toss.

---

## 4. New Feature & Stress-Test Request (2026-12-21): Catching Rolling Balls
**Founder Request:** Implement and rigorously stress-test catching rolling balls in `ballboy/core/` (`NetBallTracker` + `BallBoyBrain`) and `ballboy/sim/` without ever chasing live rally shots.

### A. Required Behaviors
1. **Parked "Feed Me" Catch (`kBbParkedWatch`):**
   - When `ball_count < 3`, `limp_11v1 == 0`, and a tracked ball within `2.5 m` is rolling toward the parked robot's intake (`0.3–2.5 m/s`, projected lateral miss at mouth `<= 0.10 m` inside the `220 mm` closed ski-tip wings), automatically hold park (`v = 0, w = 0`), tilt to `-8°` pickup, and spin intake rollers inward (`1,150 RPM`, `3.6 m/s` rim speed) until captured or ball passes (`timeout 2.0 s`).
   - **Hard Safety Lock:** NEVER spin up or move for balls `> 2.5 m/s` (live rally) or when a player is `< 2.0 m` away.
2. **Slow-Roll Lead Intercept (`kBbDartOut` / `kBbScoopNet`):**
   - Instead of freezing `(target_wx, target_wy)` at dart start, continuously refresh the tracked ball's position and lead slow creeping motion (`0.10–0.65 m/s`) by `0.35 s`: `(wx + vx * 0.35, wy + vy * 0.35)`.
   - Must preserve the anti-net-snag `x = 0.65 m` parallel staging lane and straight reverse pull-out (`x < 0.55 m`).

### B. Required Stress-Test Matrix (Must Pass in C++ + Newtonian Physics Sim)
- **Head-on rolled feed:** `0.5 m/s`, `1.5 m/s`, and `2.5 m/s` rolled straight into parked robot → `100%` capture; `4.0 m/s` live shot → ignored (`0 RPM`).
- **Off-center rolled feed:** `±55 mm` lateral miss at `1.2 m/s` into `220 mm` closed ski-tip TPU wings → funneled and captured.
- **Creeping net-parallel ball:** Ball rolling at `0.40 m/s` along `x = 0.12 m` net tape → robot stages at `x = 0.65 m`, leads intercept cleanly, scoops without chasing behind it or snagging the net.
- **Wet dew + 3rd-ball stack:** `69.5 mm` wet ball (`mu = 0.35`) rolling at `1.5 m/s` with 2 balls already in tube → captured without bounce-out.
- **Live rally false-trigger rejection:** `12 m/s` rally ball passing `0.4 m` beside parked robot → stays parked, `0 RPM`, zero false darts.


# ADR-0003: Vision-Only Navigation + Passive TPU Wall Arms & IR Counter (No Ultrasonic, No Active Brushes)

- **Date:** 2026-12-08
- **Status:** Accepted

## Context
Autonomous court robots must handle balls resting flush against fences/walls, avoid colliding with players or tangling in the tennis net, and know when the basket is full. Early concepts considered ultrasonic rangefinders and motorized rotating side-sweeper brushes (similar to robot vacuums / SeekerBot).

## Decision
1. **No ultrasonic sensors:** Rely on smartphone vision (`YOLOv11` detecting `tennis_ball`, `person`, `tennis_net`, `tennis_cart`, plus optional Mode 2.0 `Depth-Anything-V2-Small` monocular depth on NPU) for obstacle/net/person detection.
2. **No active rotating side brushes:** Replace motorized side sweepers with **2× passive flexible 3D-printed TPU 95A front wall-wiper arms** that sweep fence/wall balls inward toward the narrow intake mouth.
3. **Add ultra-cheap, high-reliability binary sensors (\$4 total):**
   - `2× KW11-3Z` long-lever micro-switches behind the TPU arms to detect physical wall/fence/net touch instantly (enabling `WALL_GLIDE` fence sweeps vs. `AVOID_BACKOFF` net keep-out).
   - `1×` 5V IR break-beam pair across the top chute exit to count collected balls accurately and detect chute jams (`> 2.0 s` blocked → automatic `550 ms` reverse-unjam).

## Consequences
- Saves 2 motors, 1 motor driver channel, wiring complexity, battery draw, and ultrasonic false-triggers on chain-link fences and nets (ultrasonics perform poorly against open mesh fences and thin tennis nets anyway).
- Passive TPU arms cannot actively pull balls out of tight 90° fence corners without a slight angled wall-glide maneuver, which `BallChaseFsm` handles via its `1.2 s` `WALL_GLIDE` state.
- IR break-beam gives deterministic basket-full triggers for `RETURN_TO_CART` without fragile vision-based hopper counting.

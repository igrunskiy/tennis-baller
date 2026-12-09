# Gate 0a — iPhone Perception & Thermal Checks (E1, E3, E5)

- **Target baseline:** iPhone 13 (A15, iOS 16+) — conservative floor; newer iPhones will beat these numbers.
- **Goal:** Lock mount height/tilt, confirm near/far strip range, verify 100% ANE placement for our permissive CNN candidate, and check sun thermals — all in **< 1 day** with a tripod and a tennis court, before writing any iOS camera code.

## E1 — Tripod Pixel Budget & Mount Height (~30 min on court)
1. Place iPhone on a tripod in **landscape (`0.5x` ultra-wide)** at:
   - **Config A:** height `0.30 m`, tilt `21°` down (matches current flighted-belt arch `Z=300`).
   - **Config B:** height `0.42 m`, tilt `15°` down (higher mast option).
2. Place tennis balls on the court at **1 m, 2 m, 4 m, 6 m, 8 m, 12 m**, plus a person standing at **0.8 m** and **1.5 m** (checking whether knees/torso are visible, not just shoes).
3. Record 5 s of `1920×1440` (or 4K 4:3) video per config and also 1 clip on the `1x` lens for comparison.
4. **Pass criteria:**
   - On the `1920×1440` horizon strip (`3× 640×192` tiles), balls at **5–8 m** measure **≥ 6 px** and are detected by stock COCO `sports ball` (YOLOX-Tiny).
   - Pick Config A vs B based on person visibility at 0.8–1.5 m and ball recall at 6–8 m, then lock `mount_height_m` and `pitch_down_deg` in [`protocol/tennisbot_spec.json`](../protocol/tennisbot_spec.json).

## E3 — Xcode Core ML Performance Report (~45 min on Mac + iPhone)
Export FP16 `mlpackage` (`compute_units=ALL`, `iOS16`) for our permissive candidates at both `640×480` (near) and `640×192` (far tile):
1. **YOLOX-Tiny** (Apache-2.0, default)
2. **YOLOv9-t with P2 stride-4 head** (MIT, `MultimediaTechLab/YOLO` / `LibreYOLO9P2`)
3. **RTMDet-tiny** (Apache-2.0, MMDetection)

Open each `.mlpackage` in Xcode → **Performance** tab → run on connected iPhone.
- **Pass criteria:** `>= 95%` ops on Neural Engine (zero CPU/GPU fallback spikes), `640×480` median latency **`<= 12 ms`**, `640×192` tile **`<= 6 ms`**. Lock winner in ADR-0006.

## E5 — 45-Minute Outdoor Sun Soak (~45 min on court)
1. Place iPhone in the white PETG/reflective screen hood at `~21°` tilt in direct sun (`>= 25–30°C` ambient if available), **not charging** (charging off by default per handoff).
2. Run continuous `0.5x` `1920×1440` capture + winning Core ML model at 15 FPS near / 3 Hz far tile with pure-black OLED screen.
3. Log `ProcessInfo.thermalState` and battery % every minute.
- **Pass criteria:** Runs **≥ 45 min** without hitting `.critical` thermal state and uses `< 35%` phone battery.

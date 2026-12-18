# Hardware → Software Handoff R26 (`v5.1 Rev W` — Lightweight 8–9 lb Diet + Open-Slat Basket + 3-Pos Ballport Handles)

- **Date:** 2026-12-18
- **From:** Hardware Team (`cad/v10_v51_curvestrap.scad`, `docs/renders/README.md`)
- **To:** Software Team
- **Status:** **`v5.1 Rev W`** (`tools/sync_spec.py --check` PASS; **ZERO software/camera/firmware changes required**)

## What Changed & Why (Plain English)
1. **Lightweight Open-Slat Basket (No Solid Walls, ~50% Lighter):**
   - Replaced solid Coroplast walls with slim corner posts, open horizontal white slats, and an open-grid floor (~50% lighter, clay dust & rainwater drain straight through, 30 balls visible 360°), plus a self-closing orange one-way gravity flap inside the front entry slot (`Z = 56..138`) so balls never spill when lifted.
2. **Simple Tourna Ballport-Style 3-Position Lock-In Handles/Legs:**
   - **Locked UP (Drive & Carry):** Two thin steel wire U-handles lock upright at `X = -47` (**`227 mm` BEHIND** the forward-looking `X = +180` camera — **zero FOV occlusion!**), letting the player lift the 30-ball basket straight out without bending over.
   - **Locked DOWN (`30"` Standing Practice Feeding Hopper):** 1-second `180°` flip into bottom orange spring-lock catches (`±15°` splay).
   - **Locked FORWARD (Car Trunk Mode — `~10"` Tall):** While mounted in the robot, both wire handles fold flat forward into front orange catches (passing wide at `|Y| = 157 mm` around the folded camera pole) to clear any car trunk lid without removing anything. *(Only used for trunk transport — while driving, handles stay locked UP so they never block the camera or fence pickup.)*
3. **2-Piece Carry & All-Aluminum `8–9 lb` Weight Diet:**
   - Deleted the bulky rear aluminum U-arch (`-350 g`), swapped front carry-handle steel to `6061-T6` aluminum (`18×4 mm` tie-straps + `15×15×1.5 mm` square tube crossbeam + `3 mm` clevis plates w/ `30 mm` M5 pin spacing, `>4×` SF for `4.5 kg` empty chassis at `3×` shock), and added `3×` weight-relief deck cutouts (`-240 g`) → empty robot chassis w/ battery drops to **`~3.6–4.1 kg` (`8–9 lbs`)**.

## Software Action Required
- **NONE!** Camera pose (`[179.8, +54.0, 454.4] mm @ 27.0°`), `net_glide_arch` (`~45 g` fixed), `AS5600` hinge pods, `JGB37-520` encoders, `BNO085` IMU, and `14`-byte BLE `TELEM` are 100% unchanged.

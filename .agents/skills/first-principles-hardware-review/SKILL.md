---
name: first-principles-hardware-review
description: >-
  Autonomous First-Principles Product Owner & tiered multi-expert red-team review
  workflow with authorized model tiering and git checkpoints. Use when designing,
  stress-testing, simplifying, cost-cutting, or auditing physical hardware, CAD,
  physics simulations, or hardware-software systems before printing or presenting
  to the Founder.
---

# First-Principles Hardware & Product Review

Use this workflow to take a hardware or product design from rough idea to bulletproof,
build-ready specs without forcing the Founder to hand-hold or catch obvious flaws.

## 1. Define Problem, Metric & Evidence First
Before editing CAD, firmware, or code, state explicitly:
1. **Exact real-world problem** being solved (in plain everyday terms).
2. **Measurable pass/fail metrics** (weight, folded size, cycle time, all-in cost, runtime, reliability).
3. **Objective evidence** (exact verifier script, simulation, or bench test that proves each metric).

## 2. True SI Physics & Real Packaging (Zero Fakes)
- Use real SI units (`kg`, `m`, `s`, `N`, `N·m`, `J`, `V`, `A`) and real component datasheets.
- Ban fake damping multipliers, velocity clamps hiding instability, unmodeled motors/wires, or guessed fits.
- Verify every moving/folding joint across its full travel (`0–100%`) with constant link lengths and zero collisions.
- Stress-test worst-case real-world conditions: wet/damp balls, court sand/grit, 95°F sunlight, battery voltage sag under stall/surge, and flywheel vibration on camera video.
- Generate photorealistic renders **ONLY after** CAD + physics pass, faithful 1-to-1 to CAD (never AI-hallucinate mechanisms).

## 3. Radical Simplification, Cost-Cut & Reuse Pass
Challenge every subsystem before locking CAD:
- Can we delete gears, bearings, servos, or custom rods via direct-drive or hardware-store parts?
- Can we reuse an already-proven module from a sibling robot (e.g., phone holder, safety controller, BLE protocol)?
- Always quote the **honest all-in DIY cost** (including battery charger, filament, fasteners, and switches).

## 4. Tiered Review Gate & Authorized Model Tiering (Quota Protection)
Match review intensity and model cost to the size of the change:
- **Small / routine edits:** Automated verifiers (`verify_ballboy_cad.py`, `sync_spec.py`, `sync_ballboy_spec.py`, unit tests) + single-agent self-check. Do NOT spawn subagent teams for minor tweaks.
- **Major architecture changes, new mechanisms, or pre-print sign-off:** Run independent read-only red-team reviewers across 4 lenses:
  1. **Physics & Power** *(main model: `inherit` / `pro`)* — stall currents, battery resistance/fire safety, worst-case friction, thermal.
  2. **Packaging & DFM** *(main model: `inherit` / `pro`)* — real part envelopes, support-free printability (`Z_min = 0`, 1-shell watertight STLs), tolerances.
  3. **Real-World Court Usability** *(lighter model: `flash`)* — setup friction, sun/glare, ball impacts, jam recovery, wrist/remote ergonomics.
  4. **3D Viewer, Docs & Cross-Team Parity** *(lighter model: `flash`)* — zero-WebGL viewer fidelity, Chrome DevTools check, pinout uniqueness, firmware/Dart/Swift parity.
- **Hard loop cap & checkpoints:** Cap multi-expert review at **max 2 rounds**, and create a **clean git checkpoint commit after each round** so quota limits never lose verified progress.
- **Routine delegation:** Founder has explicitly authorized using `flash` for read-only lookups, doc edits, test runs, and 3D viewer usability checks, reserving the main model (`inherit`/`pro`) for deep physics, packaging/DFM, and architecture sign-off.

## 5. Visual Proof & Plain-English Delivery
- Every interactive 3D viewer, cutaway, or simulation embed MUST follow `tennisbot-replay-rendering` (**ZERO WebGL**, pure 2D Canvas, Chrome DevTools verified with `0` console errors and visually inspected screenshot).
- Run all verification suites fresh after the final edit before claiming success.
- Deliver the summary in **plain everyday English** with short scannable bullets, honest numbers, and clickable `file://` links.

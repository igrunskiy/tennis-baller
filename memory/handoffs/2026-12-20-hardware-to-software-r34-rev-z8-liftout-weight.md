# Hardware → Software Handoff (Round 34 — `2026-12-20`)

**Locked Hardware Profile:** `TennisBot V10-Low-Fixed v5.1` (**`Rev Z8`** — lighter open flat deck + straight-up Ballport 80 lift-out)
**Supersedes:** R33 (`Rev Z6`). `Rev Z7` (side walls removed) had no software impact.

## 1. What Changed (Founder request: "more weight saving; basket handles; place/remove without obstruction")
- Ballport 80 modelled with its real stock handles locked UP; basket lifts straight up with zero obstruction (`docs/renders/images/rev_z8_liftout.gif`).
- Rigid hood exit lip → flexible 3 mm TPU flap (bends out of the way, springs back). Hood side walls deleted (elevator plates are the walls).
- Deck: one big rounded window under the basket + 2 ribs; rounded wheel wells. Rear power strip now crosswise (battery X=-331..-266). Deck tail -0.320 → **-0.335 m**.
- Mass estimate: dry 6.3 → **6.1 kg**, empty carry 5.2 → **5.0 kg**.
- Reviews: adversarial PASS, product conditional PASS (fix applied).

## 2. Software Impact
- **No firmware / Dart / Swift / Web constants changed.** `track_width_m 0.320`, `mount_height_m 0.476`, camera pose, wing widths all unchanged. `sync_spec.py --check` PASS, `test_safety` 18/18 PASS.
- **Sim-only JSON fields changed** (`sim_hardware_variant`): `pod_rear_x_m -0.335`, `rear_bulkhead_x_m -0.334`, `deck_taper_pts_cad_m` refreshed to the real deck polygon (was stale since Z6). `mass_and_inertia` masses updated. Re-run sim edge/rear-swing checks if you rely on rear overhang (+15 mm).
- **Heads-up (not done yet, needs Founder OK):** possible battery swap LiFePO4 → 4S Li-ion (~-0.4 kg) would change `lvc_cutoff_mv` / `lvc_recover_mv` / voltage range. Will hand off separately if approved.

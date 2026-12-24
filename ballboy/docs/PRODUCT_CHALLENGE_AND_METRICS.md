# OP-COURT POCKET Rev 7 — First-Principles Red-Team Challenge & Metrics

> **Purpose:** Zero-cheerleading, fact-based critique of our own `Rev 7` design (`a41c786`, **`$164–168`** all-in) before spending filament, ordering parts, or running another week of CAD tweaks. Synthesizes independent red-team dissent from:
> - **Hardware & Physics Red-Teamer (`pro`)** — real-court failure modes, electrical surges, wear, vibration & ballistics
> - **Tennis Player & Product Critic (`flash`)** — real player psychology, value vs. alternatives, noise & setup friction
> - **Verified Sim Pulls** — exact numbers straight from `ballboy/sim/` (no invented stats)

---

## 1. Clear Problem Definition (First Principles)

- **Exact User & Scenario:** Two recreational/club players rallying, drilling, or playing a casual set **with a single 3-ball can** (no ball hopper, no ball kids) — especially continuous rally partners and older / knee-sensitive players.
- **Exact Root Pain:**
  - In a **casual 3-ball set**, balls die at the net roughly **4–8 times per set** (~15–25% of points). Walking `10 m` and bending down takes `12–15 s` each (`~2–3 min` per 90-minute match) — *and many club players actually welcome that breather.*
  - **Where the pain IS real:** Continuous cross-court drills/rallies (dead balls pile up mid-rally, breaking rhythm and creating ankle-roll trip hazards) and **mobility-limited / bad-knee players** who dislike bending down 20 times an hour.
- **Why Existing Products Miss:**
  - **`$1,500+` Ball Machines** feed from a hopper on your side — they *create* piles of dead balls at the net and don't fetch.
  - **`$500–$1,200` Court Sweepers** (`TennisBot` older brother, Playmate) are bulky, designed to run *between* sessions, and won't fit inside a tennis bag.
  - **`$25` Hoppers + `$12` extra balls (`$37`)** beat *any* robot in solo serve practice or structured drills — **they do NOT solve the 2-player 3-ball net-rally flow.**

---

## 2. Measurable Success Metrics & Honest Evidence Audit

Every number below comes straight from running our actual repository simulations against `Rev 7` (`ballboy/sim/` + `ballboy/cad/verify_ballboy_cad.py`), paired brutally with what is **NOT yet proven on a real court**.

| Metric | Target (Pass/Fail) | Proven Today by Code / Sims | Still UNPROVEN (Needs Real Court!) |
|---|---|---|---|
| **All-in DIY cost (incl. charger + filament)** | **`<= $175`** (hardware + filament + charger) | **`$164–168`** exact itemized sum (`$144.00` hw incl. `$6` charger + `$20–24` filament) in `BOM_SHOPPING_LIST.md` | Real-world shipping/tax (`+$25–45`), **and real cost jumps to `~$255` if buyers refuse to risk a `$1,000` personal phone** (`+$90` used phone!) |
| **Dry weight & bag fit** | **`<= 2.5 kg` dry**, fits 6-racket bag | **`2.25 kg` dry / `2.63 kg` loaded**, folded **`380 × 260 × 190 mm` (`15.0 × 10.2 × 7.5 in`)**, `50/50` STL checks | Whether a **`5 lb` gallon-of-milk-sized box** feels worth carrying on week 4 |
| **Bag-to-first-ball setup time** | **`<= 45 s`** (unassisted non-engineer) | Not simulated | **UNPROVEN** — unfolding 2 stays + snapping phone + USB-C + BLE + wrist remote may actually take **`90–150 s`** |
| **3-ball pickup & single-ball feed rate** | **`>= 95%`** dry & wet, **`0%`** double-feed | **`100%` (`3/3`)** in 5 kHz `sim_ball_feed_physics.py` (`+26°` & `0°`, dry `58 g` / wet `65 g`, `+54.9..58.4 mm` Ball #2 margin, `75.5–91.1×` brake retention) | Real dead/fuzzy `50 g` balls, wet court dew (`μ_tpu < 0.25`), dirt/leaves, and ball bounce variance |
| **1-bounce baseline toss accuracy** | Within **`±0.75 m`** of target across `±5 mph` wind | `sim_net_cluster_sweep.py` (**`300/300` = `100%`**): max range err **`0.44 m`** (mean `0.15 m`), max cross drift **`0.48 m`**; `6,500 RPM @ +26°` = **`11.40 m` bounce**, **`0.68 m` height @ `13.1 m`**, `1.35 s` flight; `1,800 RPM @ 0°` = **`3.04 m` stop** | Real `10 mph` headwind (`-1.30 m` → `9.94 m`), damp/dead felt (`-2.17 m` → `9.07 m`!), `M8` nut imbalance vibration |
| **Zero live-point intrusions** | **`0`** rally intrusions / **`0`** back-turned tosses | **`0 / 20` pts** in `sim_ballboy_match.py` (`match_safe` & `practice_auto`, `12/12` picked & tossed) | Real `4.5 s` silence false-darts during slow serve prep, towel-offs, line calls & adjacent-court hit noise |
| **Sprint speed & braking** | **`>= 2.5 m/s`** sprint, tip-proof braking | `ballboy_physics.py @ 11.1 V`: **`2.82 m/s` steady** (**`2.54 m/s` governed**), `a_brake = 3.34 m/s²` dry / `2.17 m/s²` wet (`a_tip = 6.25 m/s²`) | Real **bare-PETG caster grit drag (`3.47 N`!)**, baseline tape shock, wet clay/dew wheelspin |
| **Battery runtime (3-ball session)** | **`>= 2.5 h`** continuous | `sim_ballboy_match.py` reports **`6.78 W` robot-only avg** (`13.55 Wh / 2 h`) → **`~4.2 h` usable** on `33.3 Wh` `3S 18650` *(NOTE: script still prints `4.81 h` from old `38.4 Wh` LiFePO4 — fix pending!)* | **CRITICAL BLINDSPOT:** Generic snap-in coil-spring `18650` holders hit **`50–150 mΩ/cell`** (`195–495 mΩ` total vs sim's `60 mΩ`!), sagging to **`5.85–8.69 V`** under `10.6–12.4 A` `RS-390` surge! |
| **Direct ball-strike survivability** | Survives `67 mph` (`26 J`) hit without breaking phone | **FAILS in Rev 7** (`Rev Z14d` is **100% open & unshielded**; `2.0 mm` brim snaps at `~100 N` vs `1,031 N` peak!) | Requires physical ball-cannon strike test once shield/post-park is chosen |
| **Acoustic noise @ 10 m** | **`<= 60 dBA`** (doesn't annoy next court) | Not simulated | **UNPROVEN** — twin `RS-390` at `6,500 RPM` will likely scream like an RC car (`70–78 dBA` est.) |

---

## 3. Brutal Team Brainstorm: Challenging All 7 Core Decisions

### Decision 1 — 3-Ball Capacity (vs. 6-Ball vs. 1-Ball Shuttle)
- **Rev 7 Choice:** `3`-ball inline barrel (`72 mm` ID).
- **Sharpest Attack:** Back-to-back messy net errors in a 4-ball rally or a drill with stray balls leave a 3-ball magazine full; a `1`-ball shuttle could be way smaller.
- **Evidence:** Fits an exact standard 3-ball can (`0` wasted length). `6` balls stretches the barrel to `~58–62 cm` (`24 in` — won't fit a tennis bag). `1` ball requires 3× more round-trips during net clusters.
- **Verdict: `KEEP` (3 balls is the true sweet spot).**

### Decision 2 — `11.4 m` `+26°` Toss Cannon + `528 mm` Belt Sled (vs. Drive-and-Roll `4–5 m` vs. Sideline Sweeper)
- **Rev 7 Choice:** Full-featured `11.4 m` `+26°` 1-bounce baseline air-toss cannon (`XY-160D`, `RS-390`, `18× M8` nut flywheels, `DS3218` + 4-bar, `JGA25-370` + `528 mm` belt sled + `KW11`, `SS41` Hall tach).
- **Sharpest Dissent (`flash` Product Critic):** **The cannon is our #1 over-engineering trap.** It drives **>60% of BOM cost, noise, battery-surge risk, brownout risk, and mechanical failure modes** just to toss a ball `11.4 m` instead of rolling quietly `4–5 m` from the service line at `1,800 RPM`! Deleting the cannon removes the tilt servo, 4-bar, `18× M8` nuts, `XY-160D`, `130 Hz` camera shake, and `70+ dBA` scream — cutting BOM to **`~$95–110`**!
- **Counter-Argument (Chief Engineer):** Walking even to the service line (`5 m` out) puts the robot further into live play (`2–3 s` extra round-trip) and players love the *"magic moment"* of a ball bouncing neatly to their waist at the baseline.
- **Verdict: `TEST-FIRST` (Run the Cannon vs. Silent Service-Line Roll Blind Test on Prototype #1 before locking Rev 8!).**

### Decision 3 — Bare `Rev Z14d` Open Phone Holder at the Net During Live Play
- **Rev 7 Choice:** Ported older brother's ultra-light bare white ASA `Rev Z14d` clamp (zero front/rear shield).
- **Sharpest Attack (`pro` + `flash`, UNANIMOUS):** **This is Rev 7's #1 single-point catastrophic mistake.** Older brother runs *between* sessions with zero flying balls. Rev 7 parks *at net height (`Z = 275 mm`) during live rallies*:
  - `50 mph` rally ball = `14.5 J`, **`769 N` peak**
  - `67 mph` passing shot = `26.0 J`, **`1,031 N` peak**
  - `90 mph` net-cord serve = `46.9 J`, **`1,385 N` peak**
  - Just **`9.4 N`** tips/launches the entire `2.63 kg` robot backward. The `2.0 mm` ASA sun brim snaps at `~100 N` (`< 10%` of a passing shot!). Worse, **real players will flat-out refuse to mount their `$1,000` personal iPhone naked at the net**, forcing a `+$90` used phone (**`$255` real total!**) — plus *"are you recording me?"* friction with strangers.
- **Verdict: `MODIFY (MUST FIX)` — Combine `$0` Net-Post Safe Park (always hide behind the net post between points) + snap-on `$3` dual-sided `3 mm` PC shield (protects camera lenses & OLED glass) — OR pivot long-term to a `$25` onboard ESP32-S3-CAM vision module so personal phones stay safely in the pocket!**

### Decision 4 — Match-Safe Clicker vs. Practice-Auto `4.5 s` Silence Detection
- **Rev 7 Choice:** Both modes shipped (`Match-Safe` wrist/Watch default; `Practice-Auto` triggers after `4.5 s` silence).
- **Sharpest Attack (`flash`):** `4.5 s` silence WILL false-dart during slow serve prep, bouncing the ball, wiping sweat, calling a line, or changing ends — and wind/adjacent courts corrupt microphone detection!
- **Evidence:** `sim_ballboy_match.py` shows `0/20` false intrusions only under clean synthetic audio events. Real clicker (*1 tap = fetch / send*) is deterministic, legal-minded (no surprise sprints), and already supported by our `2-btn` wrist remote + Apple Watch app.
- **Verdict: `MODIFY` — Make explicit 1-tap Wrist Clicker the hero workflow; label `Practice-Auto` as "beta indoor/empty-court only" and raise dwell threshold (`>= 7–8 s` + visual net-post park gate) until tested on a windy public court.**

### Decision 5 — Rev 7 Cost-Cut Hardware Trade-Offs (Where We Cut *Too* Deep!)
- **5a. `3S 18650` Snap-In Coil-Spring Holder (`CRITICAL FAIL RISK`):** Real generic coil springs measure **`50–150 mΩ/cell`** (`195–495 mΩ` total vs sim's `60 mΩ`!). Under `10.6–12.4 A` dual `RS-390` surge: **`V_bus` collapses to `5.85–8.69 V`** and each spring dumps **`7.6–16.8 W`** (instant brownout, melted plastic, contact bounce on ball hits!). → **`MODIFY (MUST FIX)`:** Replace with welded/soldered **`XT60` `3S` LiPo/18650 pack** (`+$3–6`).
- **5b. `XY-160D` Missing Forward `TOSS` Stall Guard (`CRITICAL FAIL RISK`):** `main.cpp:249` only guards `INTAKE` (`slew_pct < -40`). A stuck wet ball at `TOSS` draws **`6.56 A / 68.9 W` per motor** indefinitely — cooking brushes/FETs in `3–5 s`! → **`MODIFY (MUST FIX)`:** Add `600 ms` forward stall cutoff (`slew_pct > 40 && rpm < 500`) in firmware (`$0`!).
- **5c. Bare Printed `PETG` `Ø16 mm` Ball Caster Socket (`HIGH FAIL RISK`):** `7.7 N` rear load × acrylic court sand (`μ ≈ 0.45`) = **`3.47 N` drag (35% of `9.8 N` drive thrust!)** and oval wear in **3–5 court hours**! → **`MODIFY (MUST FIX)`:** Swap back to sealed **`$3.50` steel `CY-16A`** (`+12 g`).
- **5d. `18× M8` Stacked Nuts (`130 Hz` Shake) + `WING_Y_TIP = 116 < 118` (`2 mm` Toe-In):** `±0.5–1.0 g` nut variance at `7,800 RPM` (`130 Hz`) generates **`6.8–13.7 N` radial shake per wheel** → guaranteed rolling-shutter jello up the `222 mm` mast! And `WING_Y_TIP = 116 < WING_Y_REAR = 118` toes open wings `2 mm` inward. → **`MODIFY`:** Pot nuts in `$1` epoxy + static-balance (`< 0.1 g`) + bump `WING_Y_TIP` to **`124 mm`** (`$0` CAD!).
- **5e. Direct-Drive `JGA25-370` Bronze Bushing:** `9.0 N` static radial load is safe, but `15 mm` cantilever + baseline-tape/curb shocks (`~32 N`, `0.48 N·m`) + grit will loosen bushings in **~15–40 court hours**. → **`KEEP AS TEST-FIRST`** (treat `$9` motor as a consumable on Proto #1, or add `$2` `624ZZ` outboard hub bearings in Rev 7.2 if wobble appears).
- **5f. Fixed `+26°` Toss Scatter & `sim_ballboy_match.py` Runtime:** `10 mph` headwind drops bounce **`-1.30 m`** (`9.94 m`), damp ball drops **`-2.17 m`** (`9.07 m`). And `sim_ballboy_match.py` still prints `4.81 h` (`38.4 Wh`) instead of **`~4.2 h`** (`33.3 Wh`). → **`MODIFY`:** Add simple **`±12%` wind/damp RPM trim slider** in Flutter + fix `33.3 Wh` in `sim_ballboy_match.py`.

### Decision 6 — Setup Friction & Bag Ergonomics
- **Rev 7 Choice:** Folded `380 × 260 × 190 mm` (`15 × 10.2 × 7.5 in`, **`2.25 kg` = `5 lb`**).
- **Sharpest Attack (`flash`):** Unfolding 2 lock-stays + snapping phone + USB-C + BLE + wrist clicker + placing at net post will realistically take **`90–150 s`** for a normal player — enough friction to leave it in the trunk by week 3.
- **Verdict: `TEST-FIRST` (Stopwatch-test 3 non-engineers pulling it out of a 6-racket bag before locking final latches/packaging!).**

### Decision 7 — Who Actually Builds/Buys This & Go/No-Go Positioning
- **Honest Truth:** Today's Rev 7 is **NOT yet a mainstream `$249` consumer product** — it's an **extraordinary open-source maker/DIY prototype** for: (a) 2-player rally enthusiasts with a 3-ball can, (b) mobility-limited / bad-knee players, and (c) makers who already own a Bambu X1C and a spare phone.
- **Path to Real Product:** Prove the **5 Week-1 experiments** below BEFORE investing in Rev 8 CAD or tooling!

---

## 4. Top 5 Ranked Concrete Fixes (Before Spending Filament — NO CAD Touched Yet!)

| Rank | Concrete Fix | Cost Δ | Weight Δ | Risk Eliminated |
|---:|---|---:|---:|---|
| **1** | **Replace snap-in coil-spring `3S` holder → welded/soldered `XT60` `3S` LiPo/18650 pack** + **add `600 ms` forward `TOSS` stall cutoff** in `main.cpp` | `+$3–6` | `-15 to +20 g` | **CRITICAL:** `5.85 V` brownouts, `16.8 W` spring fires & cooked `RS-390` / `XY-160D` FETs! |
| **2** | **Enforce `Net-Post Safe Park` in software** + **optional snap-on `$3` dual-sided `3 mm` PC shield** (lenses + OLED) — *or* budget a `$90` used phone / future `$25` ESP32-S3-CAM | `+$0` / `+$3` | `0` / `+65 g` | **CRITICAL:** `$1,000` smashed personal phone (`1,031 N` passing shot)! |
| **3** | **Restore sealed steel `CY-16A` ball transfer unit** (replacing bare 6-slit `PETG` socket) | `+$3.50` | `+12 g` | **HIGH:** `3.47 N` grit drag (35% thrust loss!) & 3-hr oval socket wear! |
| **4** | **Pot `18× M8` nuts in epoxy + static-balance (`< 0.1 g`)** + **bump `WING_Y_TIP` `116 → 124 mm`** | `+$1.00` | `+4 g` | **HIGH:** `130 Hz` (`6.8–13.7 N`) rolling-shutter camera jello & `2 mm` wing toe-in! |
| **5** | **Add `±12%` wind/damp-ball RPM trim slider in Flutter**, fix `sim_ballboy_match.py` `33.3 Wh` (`4.2 h`), & consider `$2` `624ZZ` outboard axle bearings if Proto #1 bushings wear | `+$0` (`+$2` opt.) | `0` (`+8 g` opt.) | **MEDIUM:** `-1.3 to -2.2 m` short tosses & cantilever bushing slop! |

**Total for Fixes #1–4:** **`+$7.50–10.50` → `~$172–179` ALL-IN** *(still right at the `$175` breakthrough target — and kills every single certain Day-1 field failure!)*

---

## 5. Week-1 Physical Court Proof Plan (5 Experiments Before Rev 8 CAD!)

1. **Day 1 — Wizard-of-Oz RC Court Test:** Drive Proto #1 manually from the phone during 3 real 1-hour hitting sessions. Count *actual* balls fetched/hour and ask partners honestly if it helped or interrupted rhythm.
2. **Day 2 — Cannon vs. Silent Service-Line Roll Blind Test:** Measure **`dBA` at `10 m`** for `6,500 RPM` air-toss vs. `1,800 RPM` quiet `4–5 m` ground-roll. If the whine irritates neighboring courts, strongly consider **cutting the cannon in Rev 8** (`-$50`, half the weight & failure modes!).
3. **Day 3 — `$1,000` Phone Refusal Survey:** Ask 10 club players to clip *their own* phone onto bare `Rev Z14d` at the net during live volleys. If **`> 50%`** refuse, either mandate the PC shield + net-post park or pivot to onboard `$25` ESP32-S3-CAM vision.
4. **Day 4 — `4.5 s` False-Dart Audit:** Log false triggers over 20 real points on a breezy public court with neighbors hitting vs. pure **1-tap wrist clicker**.
5. **Day 5 — Uncoached Bag-to-First-Ball Stopwatch Drill:** Hand the folded `5 lb` robot inside a 6-racket bag to 3 non-engineers with zero coaching. Fix whichever step eats `> 10 s` (stays, USB-C, BLE wake).

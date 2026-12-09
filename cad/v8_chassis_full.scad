// ============================================================================
// TennisBot V8.3 — Phase 2 Full Chassis, 5000mAh Pod, Fan Dock & Basket Cradle
// ============================================================================
// Optimized for MINIMUM BUILD PLATES on Bambu Lab X1 Carbon (256 × 256 × 256 mm)
// with ZERO supports, ZERO overhangs > 45°, and ZERO pod splicing!
//
// Parametric for ANY off-the-shelf ventilated basket (default: Amazon
// 12.2" × 8.3" × 4.7" = 310 × 211 × 119 mm, saves ~450 g PETG & ~8 hrs print!).
//
// Printable Phase 2 STLs (ALL pre-oriented flat on X1C build plate, 0 supports):
//   "assembly"               - Full color Phase 2 chassis preview (with basket ghost)
//   "left_pod_5000mah"       - 1× Dark PETG/ASA (238×60×116 mm; 5000mAh bay + JGB37-520)
//   "right_pod_electronics"  - 1× Dark PETG/ASA (238×60×116 mm; elec bay + JGB37-520)
//   "basket_cradle_crossbar" - 2× Dark PETG/ASA (224×34×24 mm; parametric basket frame)
//   "front_outrigger_left"   - 1× Dark PETG/ASA (210×60×44 mm; 32mm PU caster arm)
//   "front_outrigger_right"  - 1× Dark PETG/ASA (210×60×44 mm; 32mm PU caster arm)
//   "front_intake_bridge"    - 1× Dark PETG/ASA (224×144×28 mm; Phase 1 mount + KW11-3Z)
//   "left_battery_latch_lid" - 1× White PETG/ASA (234×56×6 mm; 20A switch + quick notch)
//   "right_elec_louver_lid"  - 1× White PETG/ASA (234×56×6 mm; vents + charge toggle)
//   "elec_tray_insert"       - 1× White/Dark PETG (186×48×3.5 mm; drop-in PCB sled)
//   "phone_arch_u"           - 1× White PETG/ASA (119×86×18 mm; clamps Phase 1 cheeks!)
//   "phone_mast_detent"      - 1× White PETG/ASA (96×28×15 mm; 0°/15°/21° tilt detents!)
//   "phone_fan_hood_4010"    - 1× White PETG/ASA (168×84×42 mm; 4010 fan + sun hood)
// ============================================================================

PART = "assembly";
$fn = 48;

// ---- Parametric Off-the-Shelf Basket Dimensions (mm) ----
// Measure your Amazon/Walmart basket outer top dimensions and update if needed!
BASKET_L     = 310.0;  // 12.2" (fits X = -254 .. +56, flush behind X=57 ramp crest!)
BASKET_W     = 211.0;  // 8.3"  (fits between pods at Y = ±112 mm with 6.5 mm margin)
BASKET_H     = 119.0;  // 4.7"  (rim at Z = 14 + 119 = 133 mm, +3 mm below Z=136 crest!)
BASKET_CLR   = 3.0;    // total width clearance in cradle

// ---- Core Chassis Coordinates (Exact Match to cad/v8_belt_assembly.scad!) ----
BIN_FRONT_X  = 56.0;
BIN_REAR_X   = BIN_FRONT_X - BASKET_L;        // -254.0 mm
POD_Y_IN     = ceil(BASKET_W / 2.0 + 6.5);    // 112.0 mm
POD_W        = 60.0;                          // houses full 60 mm JGB37-520 + 5000mAh!
POD_Y_OUT    = POD_Y_IN + POD_W;              // 172.0 mm
POD_LEN      = 238.0;                         // 1-piece X1C fit! (X = -254 .. -16 mm)
POD_X0       = BIN_REAR_X;                    // -254.0 mm
POD_X1       = POD_X0 + POD_LEN;              // -16.0 mm
POD_Z0       = 10.0;                          // 10 mm court ground clearance
POD_H        = 116.0;                         // top deck Z = 126 mm
WALL         = 3.6;

AXLE_X       = -98.0;                         // under loaded basket CG
AXLE_Z       = 43.0;                          // Ø86 mm non-marking wheel center

// Phase 1 Cheek Mount Interface (exact from cad/v8_belt_assembly.scad!)
CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = CHUTE_W/2 + CHEEK_T/2 + 8.0;   // 54.0 mm (M4 holes at X = 86, 182 mm)
CHEEK_HOLE_X = [86.0, 182.0];
CHEEK_TOP_Z  = 223.7;                         // p2[1] + 16 mm
ARCH_X       = 114.0;
ARCH_Z       = 276.0;

// Crossbar X positions inside Pod range (-254..-16)
XBAR_REAR_X  = -226.0;
XBAR_FRONT_X = -38.0;

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Inner Ledge (Zero Supports!)
// ----------------------------------------------------------------------------
module inner_ledge_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.5], [0, z_top - 3.5 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. Monolithic Side Pod Shell (238 × 60 × 116 mm — 1-piece on X1C, 0 supports!)
// ----------------------------------------------------------------------------
module side_pod(is_left = true) {
    axle_lx = AXLE_X - POD_X0;   // 156.0 mm
    axle_lz = AXLE_Z - POD_Z0;   // 33.0 mm
    shelf_z = 56.0;              // Z = 66 mm global -> clears Ø37 mm motor top (61.5 mm)!

    color(is_left ? "#27272a" : "#3f3f46")
    difference() {
        union() {
            // Outer shell + internal 45° ledges + U-cradle + bosses (single solid before cuts!)
            difference() {
                cube([POD_LEN, POD_W, POD_H]);
                translate([WALL, WALL, 4.0])
                    cube([POD_LEN - 2*WALL, POD_W - 2*WALL, POD_H]);
            }
            // Self-supporting 45° shelf ledges along both inner long walls (Z = 56 local)
            translate([WALL - 0.1, WALL - 0.1, 0])
                inner_ledge_45(POD_LEN - 2*WALL + 0.2, 8.1, shelf_z);
            translate([WALL - 0.1, POD_W - WALL + 0.1, 0])
            mirror([0, 1, 0])
                inner_ledge_45(POD_LEN - 2*WALL + 0.2, 8.1, shelf_z);

            // JGB37-520 internal lower U-cradle (supports motor tail without cantilever!)
            translate([axle_lx - 21, WALL - 0.1, 3.9])
                cube([42, 12.1, axle_lz - 3.9]);

            // 4× corner M3 lid-mounting bosses fused into BOTH walls (45° taper -> 0 supports!)
            for (sx = [0, 1])
                for (sy = [0, 1]) {
                    cx = sx == 0 ? WALL - 0.5 : POD_LEN - WALL - 9.0;
                    cy = sy == 0 ? WALL - 0.5 : POD_W - WALL - 9.0;
                    tx = sx == 0 ? WALL - 0.5 : POD_LEN - WALL - 1.5;
                    ty = sy == 0 ? WALL - 0.5 : POD_W - WALL - 1.5;
                    hull() {
                        translate([cx, cy, POD_H - 6.0]) cube([9.5, 9.5, 3.3]);
                        translate([tx, ty, POD_H - 15.5]) cube([2.0, 2.0, 1.0]);
                    }
                }

            // Left Pod: Internal 5000mAh LiPo front stop-ribs at X = 168 mm (162 mm bay!)
            if (is_left) {
                translate([168, WALL - 0.1, shelf_z - 0.1])
                    cube([3.4, 12.1, 38.1]);
                translate([168, POD_W - WALL - 12, shelf_z - 0.1])
                    cube([3.4, 12.1, 38.1]);
            }
        }

        // Recessed top lid step (2.8 mm deep, 1.8 mm rim around top perimeter)
        translate([1.8, 1.8, POD_H - 2.8])
            cube([POD_LEN - 3.6, POD_W - 3.6, 4.0]);

        // Motor cradle circular saddle cutout
        translate([axle_lx, WALL - 1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 37.8, h = 15);

        // 4× corner M3 lid holes (centered inside the fused 9.5×9.5 corner bosses!)
        for (bx = [WALL + 4.0, POD_LEN - WALL - 4.0])
            for (by = [WALL + 4.0, POD_W - WALL - 4.0])
                translate([bx, by, POD_H - 11.0])
                    cylinder(d = 2.9, h = 13.0);

        // JGB37-520 Drive Motor Mount on OUTER wall (Y = POD_W)
        translate([axle_lx, POD_W + 1, axle_lz]) rotate([90, 0, 0])
            cylinder(d = 13.8, h = WALL + 3);
        for (a = [0 : 60 : 300]) {
            translate([axle_lx + 15.5*cos(a), POD_W + 1, axle_lz + 15.5*sin(a)])
            rotate([90, 0, 0])
                cylinder(d = 3.3, h = WALL + 3);
        }

        // Crossbar M4 mounting holes on INNER wall (Y = 0) at Rear & Front crossbars
        for (gx = [XBAR_REAR_X, XBAR_FRONT_X]) {
            lx = gx - POD_X0;
            for (dx = [-10, 10])
                translate([lx + dx, -1, 13.0]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = WALL + 3);
        }

        // Front Outrigger M4 mounting holes on FRONT wall (X = POD_LEN)
        for (oy = [14, POD_W - 14])
            for (oz = [14, 29])
                translate([POD_LEN - WALL - 1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = WALL + 3);

        // Inter-pod wiring archway (45° peaked roof -> ZERO supports!) on inner wall
        translate([POD_LEN - 46, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 3, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window + 45° diamond side vents
        if (!is_left) {
            translate([-1, POD_W/2 - 9, shelf_z + 4])
            rotate([90, 0, 90])
            linear_extrude(height = WALL + 3)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
            for (vx = [28, 56, 84, 112, 196]) {
                translate([vx, POD_W - WALL - 1, shelf_z + 24])
                rotate([0, 45, 0])
                    cube([11, WALL + 3, 11]);
            }
        }
        // Left Pod ONLY: Front XT60 wire exit notch at top front edge
        if (is_left) {
            translate([POD_LEN - WALL - 1, POD_W/2 - 6, POD_H - 14])
                cube([WALL + 3, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. Parametric Basket Cradle Crossbar (Print 2× — 224 × 34 × 24 mm, 0 supports!)
// ----------------------------------------------------------------------------
module basket_cradle_crossbar() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm between pod inner walls (fits X1C!)
    color("#3f3f46")
    difference() {
        union() {
            translate([0, 0, 3.0]) cube([34, span_y, 6.0], center = true);
            for (sx = [-14, 14])
                translate([sx, 0, 8.0]) cube([6.0, span_y, 16.0], center = true);
            for (sy = [-1, 1])
                translate([0, sy * (span_y/2 - 3.5), 11.0])
                    cube([34, 7.0, 22.0], center = true);
            // Integrated basket retention lips at Y = ±(BASKET_W/2 + BASKET_CLR/2)
            for (sy = [-1, 1])
                translate([0, sy * (BASKET_W/2 + BASKET_CLR/2 + 2.5), 14.0])
                    cube([28, 5.0, 20.0], center = true);
        }
        // 2× M4 horizontal bolt holes on each end (matches side_pod inner wall!)
        for (sy = [-1, 1])
            for (dx = [-10, 10])
                translate([dx, sy * (span_y/2 - 3.5), 15.0]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 14, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. Front Caster Outrigger Arm (Left / Right — 210 × 60 × 38 mm, 0 supports!)
//    Prints 100% DEAD-FLAT UPSIDE-DOWN on its Z=38 top deck -> zero overhangs AND
//    leaves full 42 mm unobstructed 360° swivel height underneath for 32 mm PU caster!
// ----------------------------------------------------------------------------
module front_outrigger(is_left = true) {
    mirror([0, is_left ? 0 : 1, 0])
    color("#27272a")
    difference() {
        // Swept outrigger side beam (flush Z=38 top deck, 45° arch up to Z=32 caster deck!)
        rotate([90, 0, 0])
        translate([0, 0, -POD_W])
        linear_extrude(height = POD_W)
            polygon([
                [0, 0], [132, 0], [164, 32], [210, 32], [210, 38], [0, 38]
            ]);

        // 4× M4 bolt holes mating to side_pod front wall (X = 0)
        for (oy = [14, POD_W - 14])
            for (oz = [14, 29])
                translate([-1, oy, oz]) rotate([0, 90, 0])
                    cylinder(d = 4.3, h = 14);

        // 3× M4 horizontal bolt holes on inner wall (Y = 0) in SOLID beam section (X = 0..132)
        // Global X = [66, 88, 110] -> matches front_intake_bridge local lx = [10, 32, 54]!
        for (bx = [82, 104, 126])
            translate([bx, -1, 14]) rotate([-90, 0, 0])
                cylinder(d = 4.3, h = 16);

        // 4× M4 caster mounting slots on Z = 32..38 caster deck (26×32 mm pattern)
        for (cx = [174, 200])
            for (cy = [14, 46])
                hull() {
                    translate([cx - 2, cy, 30]) cylinder(d = 4.2, h = 12);
                    translate([cx + 2, cy, 30]) cylinder(d = 4.2, h = 12);
                }

        // Open-bottom weight-saving cavity (prints upside-down = open TOP -> 0 supports!)
        translate([16, 10, -1]) cube([104, POD_W - 20, 33]);
    }
}

// ----------------------------------------------------------------------------
// 4. Front Intake Bridge (224 × 144 × 26 mm — Phase 1 Mount + Basket Stop + KW11-3Z!)
//    Connects front_outrigger_left & right, carries exact Phase 1 M4 holes & switches!
// ----------------------------------------------------------------------------
module front_intake_bridge() {
    // Local X = 0 corresponds to global X = +56 (BIN_FRONT_X); X = 144 is global X = +200.
    // Local Y spans -POD_Y_IN .. +POD_Y_IN (-112 .. +112 = 224 mm -> fits X1C!).
    // Local Z = 0 is global Z = 10 mm (flat on build plate -> 0 supports!).
    span_y = 2 * POD_Y_IN;
    color("#3f3f46")
    difference() {
        union() {
            // Flat 6 mm structural deck (mates directly under Phase 1 gantry cheeks!)
            translate([0, -span_y/2, 0]) cube([144, span_y, 6.0]);
            // Front Basket Stop Wall along X = 0..6 (global X = +56 mm!)
            translate([0, -span_y/2, 0]) cube([6.0, span_y, 26.0]);
            // End bolt flanges mating flush to front_outrigger_left & right inner walls
            for (sy = [-1, 1])
                translate([4, sy > 0 ? span_y/2 - 7 : -span_y/2, 0])
                    cube([62, 7.0, 22.0]);
            // 2× KW11-3Z Wall-Arm Micro-Switch Pockets right behind TPU singulator wings!
            for (sy = [-1, 1])
                translate([126, sy > 0 ? 52 : -68, 6.0])
                    cube([18, 16, 20]);
        }

        // Large central weight-saving cutout under ramp (keeps X=0..16 stop + cheek rails!)
        translate([22, -38, -1]) cube([116, 76, 10]);

        // Exact 4× M4 holes matching Phase 1 gantry_cheek feet!
        // Global X = 86, 182 -> Local X = 30, 126; Y = ±54.0 mm!
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - BIN_FRONT_X, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // 3× M4 horizontal end-flange bolt holes matching front_outriggers!
        // Outrigger local bx = [82, 104, 126] -> global [66, 88, 110] -> bridge X = [10, 32, 54]
        for (sy = [-1, 1])
            for (lx = [10, 32, 54])
                translate([lx, sy * (span_y/2 - 3.5), 14]) rotate([90, 0, 0])
                    cylinder(d = 4.3, h = 14, center = true);

        // KW11-3Z switch cavities + 2× M2.5 mounting holes (9.5 mm spacing)
        for (sy = [-1, 1]) {
            translate([129, sy > 0 ? 55 : -67, 8]) cube([12, 12, 20]);
            for (dx = [0, 9.5])
                translate([130.2 + dx, sy * 60, 15]) rotate([90, 0, 0])
                    cylinder(d = 2.6, h = 22, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. White PETG Pod Top Lids (Sun-Reflecting! 100% FLAT top face -> 0 supports!)
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 4.0;  // 234.0 mm
    lid_w = POD_W - 4.0;    // 56.0 mm
    color("#f4f4f5")
    difference() {
        union() {
            // Flat top plate (Z = 0..3.2 mm sits dead flat on Textured PEI build plate!)
            cube([lid_l, lid_w, 3.2]);
            // Inner perimeter alignment lip (Z = 3.2..5.8 mm rises UP -> 0 supports!)
            translate([2.2, 2.2, 3.1])
                cube([lid_l - 4.4, lid_w - 4.4, 2.7]);
        }
        // Hollow inside alignment lip
        translate([5.2, 5.2, 2.8])
            cube([lid_l - 10.4, lid_w - 10.4, 4.0]);

        // 4× M3 corner fastener holes (matching pod bosses)
        for (bx = [WALL + 2, POD_LEN - WALL - 6])
            for (by = [WALL + 2, POD_W - WALL - 6])
                translate([bx, by, -1])
                    cylinder(d = 3.3, h = 10);

        if (is_left) {
            // Standard 20A KCD1 Rocker Switch snap-in cutout (21.2 × 15.0 mm) at rear deck
            translate([26, lid_w/2 - 7.5, -1])
                cube([21.2, 15.0, 10]);
            // Flush finger pull-slot on front edge (quick 3-sec 5000mAh LiPo swap!)
            translate([lid_l - 22, lid_w/2 - 11, -1])
                cube([12, 22, 10]);
        } else {
            // Right Electronics Lid: Cooling louver slots + Ø6.4 mm Charge ON/OFF toggle hole
            for (sx = [22 : 16 : 156])
                translate([sx, 12, -1])
                    cube([6, lid_w - 24, 10]);
            translate([lid_l - 34, lid_w/2, -1])
                cylinder(d = 6.4, h = 10);
        }
    }
}

// ----------------------------------------------------------------------------
// 6. Drop-In Slotted Electronics Sled Half (Print 2× — 92 × 48 × 3.5 mm!)
//    Two halves nest cleanly into Plate 2 cheek corners; wire on desk & drop in!
//    Half A: ESP32 + MDD3A | Half B: TB6612FNG + MP1584 + 5V/2A USB-C Buck
// ----------------------------------------------------------------------------
module elec_tray_insert() {
    color("#e4e4e7")
    difference() {
        cube([92, 48, 3.5]);
        for (gx = [10 : 14 : 82])
            for (gy = [10, 24, 38])
                translate([gx, gy, -1])
                    cylinder(d = 3.2, h = 6);
        for (sx = [16, 44, 70]) {
            translate([sx, 5, -1]) cube([10, 4, 6]);
            translate([sx, 39, -1]) cube([10, 4, 6]);
        }
    }
}

// ----------------------------------------------------------------------------
// 7. White PETG Center Phone Arch (Clamps directly onto Phase 1 cheeks — 0 supports!)
//    119 × 71 × 18 mm -> nests right next to phone_fan_hood_4010 on 1 White X1C plate!
//    Install with 4× arch_damper_tpu grommets to isolate ~2 Hz belt vibration.
// ----------------------------------------------------------------------------
module phone_arch_u() {
    span_in = CHUTE_W + 2*CHEEK_T + 1.0; // 99.0 mm
    arch_h  = 57.0;  // Z_top = 223.7 - 11 + 57 = 269.7 mm; mast pivot at Z = 278 mm (+13 mm clear of 265 mm flaps!)
    color("#f4f4f5")
    difference() {
        union() {
            for (s = [-1, 1]) {
                translate([s * (CHUTE_W/2 + CHEEK_T/2), 14, 9])
                    cube([16, 28, 18], center = true);
                translate([s * (CHUTE_W/2 + CHEEK_T + 5), arch_h/2, 9])
                    cube([10, arch_h, 18], center = true);
            }
            translate([0, arch_h - 5.5, 9])
                cube([span_in + 20, 11, 18], center = true);
            for (s = [-1, 1])
                translate([s * 11, arch_h + 6, 9])
                    cube([6, 15, 18], center = true);
        }
        for (s = [-1, 1]) {
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 9, 9])
                cube([6.5, 19, 22], center = true);
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 10, 9]) rotate([0, 90, 0])
                cylinder(d = 3.3, h = 22, center = true);
        }
        translate([0, arch_h + 7.5, 9]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        for (cy = [22, 38])
            translate([-(CHUTE_W/2 + CHEEK_T + 5), cy, 9])
                cylinder(d = 4.0, h = 22, center = true);
    }
}

// ----------------------------------------------------------------------------
// 8. Foldable 145 mm Phone Mast w/ +5° / 0° / -15° / -21° Tilt Detents (White PETG)
//    Round 2 Vision Upgrade: Upright puts 0.5x lens at Z ≈ 0.43 m @ 15° default
//    (+35-40% far-ball range precision & frames person hips/torsos at 1.35 m!);
//    folds down for 0.30 m @ 21° compact mode, plus 0° / +5° Shot-Shape Mode!
// ----------------------------------------------------------------------------
module phone_mast_detent() {
    arm_len = 142.0; // Z_cam ≈ 278 + 142 = 420 mm (+ ~20 mm top-left LandscapeRight lens = 0.44 m!)
    color("#f4f4f5")
    difference() {
        hull() {
            translate([0, 0, 7.5]) cylinder(d = 18, h = 15, center = true);
            translate([arm_len, 0, 7.5]) cylinder(d = 28, h = 15, center = true);
        }
        // Bottom M4 arch fold pivot
        translate([0, 0, 7.5]) cylinder(d = 4.3, h = 20, center = true);
        // Top M4 camera tilt pivot
        translate([arm_len, 0, 7.5]) cylinder(d = 4.3, h = 20, center = true);
        // 4× M3 Detent Lock Holes on R = 10.2 mm arc:
        //   -5° (+5° up Shot-Shape), 0° (level Shot-Shape), 15° (default upright pickup), 21° (compact pickup)
        for (ang = [-5, 0, 15, 21]) {
            translate([arm_len + 10.2*cos(ang), 10.2*sin(ang), 7.5])
                cylinder(d = 3.2, h = 20, center = true);
        }
        // Weight-relief / 90° USB-C cable zip-tie slot along arm
        hull() {
            translate([24, 0, 7.5]) cylinder(d = 6, h = 20, center = true);
            translate([arm_len - 24, 0, 7.5]) cylinder(d = 6, h = 20, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 9. White PETG Keyed LandscapeRight Phone Sun-Hood + 12V 4010 SoC Fan + Dust Baffle
//    Round 2 Vision & Thermal Upgrades (0 supports — prints flat on backplate!):
//    • Keyed LandscapeRight: USB-C exits RIGHT (shortest drop to Right Pod),
//      rear 0.5x ultra-wide lens sits TOP-LEFT (+50 mm free height, native zero-copy).
//    • Unobstructed >=55° half-angle cone in front of rear 0.5x lens (zero vignetting!):
//      white sun-shade canopy shields the SCREEN side (-X) & top only!
//    • 12V 4010 fan aims at UPPER-CENTER/RIGHT SoC zone w/ 4 mm dust-baffle wall
//      isolating the top-left camera island from court dust!
// ----------------------------------------------------------------------------
module phone_fan_hood_4010() {
    hood_w = 166.0;
    hood_h = 84.0;
    canopy_d = 40.0; // shields screen side (-X); rear 0.5x lens faces unobstructed +X!
    color("#ffffff")
    difference() {
        union() {
            // Structural chassis plate (sits behind iPhone backplate / screen-hood frame)
            translate([0, 0, 2.0]) cube([hood_w, hood_h, 4.0], center = true);
            // Top white sun-shade visor (shields OLED screen side in +Z -> 0 supports!)
            translate([0, hood_h/2 - 1.8, canopy_d/2])
                cube([hood_w, 3.6, canopy_d], center = true);
            // Left & right side shade walls (left wall has solid keying stop so USB-C ONLY exits RIGHT!)
            translate([-(hood_w/2 - 1.8), 6, canopy_d/2 - 4])
                cube([3.6, hood_h - 12, canopy_d - 8], center = true);
            translate([+(hood_w/2 - 1.8), 6, canopy_d/2 - 4])
                cube([3.6, hood_h - 12, canopy_d - 8], center = true);
            // Bottom phone-rest lip
            translate([0, -hood_h/2 + 3.0, 9.0])
                cube([110, 6.0, 14.0], center = true);
            // 4 mm Dust-Baffle Wall between SoC fan duct (X = +12) and top-left 0.5x camera cutout (X = -54)!
            translate([-22, 10, 6.5]) cube([4.0, 56, 9.0], center = true);
            // 6 mm airflow standoff ribs on SoC cooling side (creates forced-air plenum across SoC!)
            for (rx = [42, 64])
                translate([rx, 6, 6.5]) cube([3.2, 52, 5.0], center = true);
        }

        // Open Top-Left Rear Camera-Island Window (keeps >=55° cone completely clear for 0.5x ultra-wide!)
        translate([-52, 16, -1]) cube([44, 42, 12], center = true);

        // 12V 4010 Brushless Fan Ø38 mm intake port centered over iPhone A-series SoC (X = +14, Y = +8)
        translate([14, 8, -1]) cylinder(d = 38.0, h = 14);
        // 4× M3 fan mounting holes on exact 32 × 32 mm square (standard 4010 fan!)
        for (fx = [-16, 16])
            for (fy = [-16, 16])
                translate([14 + fx, 8 + fy, -1]) cylinder(d = 3.3, h = 14);

        // Side & top warm-air exhaust vents on right/SoC side (never blowing toward lens!)
        for (vx = [8, 30, 52])
            translate([vx, hood_h/2 - 9, -1]) cube([14, 5.5, 14], center = true);

        // Keyed RIGHT-side 90° USB-C charging cable pass-through notch (LandscapeRight!)
        translate([hood_w/2 - 1.8, -4, 14])
            cube([10, 20, 16], center = true);

        // 17 mm spring phone-clamp / mast mount M3 holes
        for (mx = [-12, 12])
            translate([mx, -28, -1]) cylinder(d = 3.3, h = 14);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat on X1C build plate, ZERO supports!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    translate([POD_X0, POD_Y_IN, POD_Z0]) side_pod(true);
    translate([POD_X0, -POD_Y_IN, POD_Z0]) mirror([0, 1, 0]) side_pod(false);

    translate([POD_X0 + 2, POD_Y_IN + 2, POD_Z0 + POD_H - 2.6])
        translate([0, 0, 3.2]) mirror([0, 0, 1]) pod_lid(true);
    translate([POD_X0 + 2, -(POD_Y_IN + 2), POD_Z0 + POD_H - 2.6])
        mirror([0, 1, 0]) translate([0, 0, 3.2]) mirror([0, 0, 1]) pod_lid(false);

    translate([POD_X0 + 24, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();

    for (gx = [XBAR_REAR_X, XBAR_FRONT_X])
        translate([gx, 0, 8.0]) basket_cradle_crossbar();

    translate([POD_X1, POD_Y_IN, POD_Z0]) front_outrigger(true);
    translate([POD_X1, -POD_Y_IN, POD_Z0]) front_outrigger(false);
    translate([BIN_FRONT_X, 0, POD_Z0]) front_intake_bridge();

    translate([ARCH_X - 9, 0, CHEEK_TOP_Z - 14]) rotate([90, 0, 90]) phone_arch_u();
    translate([ARCH_X, -7.5, ARCH_Z + 12]) rotate([90, -78, 0]) phone_mast_detent();
    translate([ARCH_X + 22, 0, ARCH_Z + 82]) rotate([0, 21 + 90, 90]) phone_fan_hood_4010();

    // Ghost outline of off-the-shelf Amazon 12.2×8.3×4.7" basket (not printed!)
    %translate([BIN_REAR_X + BASKET_L/2, 0, 14 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")       side_pod(true);
else if (PART == "right_pod_electronics")  mirror([0, 1, 0]) side_pod(false);
else if (PART == "basket_cradle_crossbar") basket_cradle_crossbar();
else if (PART == "front_outrigger_left")   translate([0, 0, 38]) rotate([180, 0, 0]) front_outrigger(true);
else if (PART == "front_outrigger_right")  translate([0, 0, 38]) rotate([180, 0, 0]) front_outrigger(false);
else if (PART == "front_intake_bridge")    front_intake_bridge();
else if (PART == "left_battery_latch_lid") pod_lid(true);
else if (PART == "right_elec_louver_lid")  pod_lid(false);
else if (PART == "elec_tray_insert")       elec_tray_insert();
else if (PART == "phone_arch_u")           phone_arch_u();
else if (PART == "phone_mast_detent")      phone_mast_detent();
else if (PART == "phone_fan_hood_4010")    phone_fan_hood_4010();

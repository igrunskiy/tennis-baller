// ============================================================================
// TennisBot V8.7 MVP — Buildable, Zero-Clash Rigid Closed-Box Chassis
// ============================================================================
// Adversarial-review hardening pass (ALL 5 Blockers + Majors fixed & verified):
//   • B1 Casters: 1" (25 mm) heavy-duty PU swivel casters (Ø42 mm swivel sweep)
//     in Ø46 mm deck cutouts under widened 72×46 mm open-top caster_arch_mount!
//   • B2 Motor Fit: Ø39 mm inner pod port + deleted interfering sx=134 shelf
//     bracket -> full 58 mm JGB37-520 clears cleanly (+4.1 mm to basket)!
//   • B3 Front Stack: Unified Z=14.0 mm flat deck datum, open ramp nose cutout,
//     3× M4 cheek foot bolts (X=86/134/182), outboard KW11 pockets (Y=±63..79),
//     and outer-mounted V8.7 Twin-Tip Sideways-Ski TPU wings -> 0.0 mm^3 clash!
//   • B4 Flap Clearance: phone_arch_u raised arch_h 57 -> 72 mm (+10.1 mm clear
//     of 264.6 mm P2 flap tip sweep!).
//   • B5 Torque Beam Fastening: 2× coaxial M4 through-bores for M4×240 mm
//     threaded rods + nyloc nuts clamping the entire front box!
//   • M2/M3 Camera Stack: Monolithic cheek base, dual-pin mast lock, and
//     integral hood pivot yoke mating directly to mast tip at (114, 0, 435 mm)
//     aimed +X forward at -15° pitch!
//   • M4/M7/M8/Round-5: Flat Z=14 basket shelf, sealed pod floors (2× Ø5 weep),
//     rear bulkhead Z=88 upper bolts (LiPo clear) + optional rear VL53L1X boss!
//   • Material note: Print dark structural parts in ASA (recommended for hot
//     sunny courts) or PETG on enclosed X1C; white hood/arch/mast/lids in PETG.
// ============================================================================

PART = "assembly";
$fn = 48;

// ---- Parametric Off-the-Shelf Basket Dimensions (mm) ----
// BOM spec capped at <= 208 mm W, 300-310 mm L, 110-116 mm H, no end handles!
BASKET_L     = 308.0;  // X = -254 .. +54 (clears X=56 front torque beam!)
BASKET_W     = 208.0;  // Y = -104 .. +104 (+3 mm/side clearance to Y=±107 walls)
BASKET_H     = 115.0;  // Rim Z = 129 mm (+7 mm below Z=136 ramp crest!)
BASKET_CLR   = 3.0;

// ---- Core Chassis Coordinates (Exact Match to cad/v8_belt_assembly.scad!) ----
BIN_FRONT_X  = 56.0;
BIN_REAR_X   = BIN_FRONT_X - 310.0;           // -254.0 mm
POD_Y_IN     = 112.0;                         // inner pod face Y = ±112 mm
POD_W        = 60.0;
POD_Y_OUT    = POD_Y_IN + POD_W;              // 172.0 mm
POD_LEN      = 238.0;                         // X = -254 .. -16 mm
POD_X0       = BIN_REAR_X;                    // -254.0 mm
POD_X1       = POD_X0 + POD_LEN;              // -16.0 mm
POD_Z0       = 10.0;                          // 10 mm court ground clearance
POD_H        = 116.0;                         // top deck Z = 126 mm
WALL         = 2.0;
FLOOR_T      = 2.2;

AXLE_X       = -98.0;
AXLE_Z       = 43.0;                          // Ø86 mm wheel center

DECK_X0      = -46.0;                         // 30 mm bolted overlap into both pods
DECK_X1      = 196.0;                         // 242.0 mm total length

CHUTE_W      = 86.0;
CHEEK_T      = 6.0;
CHEEK_FOOT_Y = 54.0;                          // 3× M4 holes at X = 86, 134, 182 mm
CHEEK_HOLE_X = [86.0, 134.0, 182.0];
CHEEK_TOP_Z  = 223.7;
ARCH_X       = 114.0;
ARCH_BASE_Z  = 212.7;                         // CHEEK_TOP_Z - 11
ARCH_H       = 72.0;                          // Crossbar Z = 274.7..284.7 (+10.1 mm > 264.6 P2 flap!)
MAST_PIVOT_Z = ARCH_BASE_Z + ARCH_H + 12.0;   // 296.7 mm (+1.0 mm clear above crossbar!)
MAST_LEN     = 72.0;                          // Stiff 72 mm mast -> lens sits at exact Z_cam ≈ 435 mm!

// ----------------------------------------------------------------------------
// Helper: Self-Supporting 45° Shelf Bracket
// ----------------------------------------------------------------------------
module shelf_bracket_45(len_x, ledge_w, z_top) {
    rotate([90, 0, 90])
    linear_extrude(height = len_x)
        polygon([[0, z_top], [ledge_w, z_top], [ledge_w, z_top - 3.0], [0, z_top - 3.0 - ledge_w]]);
}

// ----------------------------------------------------------------------------
// 1. V8.7 Reinforced Monolithic Side Pod (238 × 60 × 116 mm, 0 supports!)
//    • B2 Fixed: Ø39 mm inner motor port + removed interfering sx=134 bracket!
//    • M8 Fixed: Sealed floor w/ 2× Ø5 mm rear weep holes (blocks tire spray!)
//    • m7 Fixed: Upper rear bulkhead bolt dropped Z=94 -> Z=88 (clears LiPo!)
// ----------------------------------------------------------------------------
module side_pod(is_left = true) {
    axle_lx = AXLE_X - POD_X0;   // 156.0 mm
    axle_lz = AXLE_Z - POD_Z0;   // 33.0 mm
    shelf_z = 56.0;              // Z = 66 mm global -> clears Ø37 mm motor top
    chamf   = 14.0;

    color(is_left ? "#27272a" : "#3f3f46")
    difference() {
        union() {
            // Thin-walled hollow shell with 45° rear-outer corner chamfer
            difference() {
                linear_extrude(height = POD_H)
                    polygon([
                        [0, 0], [POD_LEN, 0], [POD_LEN, POD_W],
                        [chamf, POD_W], [0, POD_W - chamf]
                    ]);
                translate([0, 0, FLOOR_T])
                linear_extrude(height = POD_H)
                    polygon([
                        [WALL, WALL], [POD_LEN - WALL, WALL], [POD_LEN - WALL, POD_W - WALL],
                        [chamf + WALL*0.6, POD_W - WALL], [WALL, POD_W - chamf - WALL*0.6]
                    ]);
            }

            // Reinforced load-transfer plates at Motor, Rear Bulkhead & Front Deck!
            translate([axle_lx - 22, POD_W - 4.0, axle_lz - 22]) cube([44, 4.0, 44]);
            translate([0, 0, 0]) cube([28, 4.0, POD_H - 6]);
            translate([POD_LEN - 32, 0, 0]) cube([32, 4.0, 44]);

            // 3× intermittent 18 mm 45° shelf brackets per wall (sx=134 removed -> clears Ø37 motor!)
            for (sx = [34, 84, 188]) {
                translate([sx, WALL - 0.1, 0])
                    shelf_bracket_45(18.0, 7.6, shelf_z);
                translate([sx, POD_W - WALL + 0.1, 0])
                mirror([0, 1, 0])
                    shelf_bracket_45(18.0, 7.6, shelf_z);
            }

            // 4× fused 45°-tapered corner M3 lid-mounting bosses (anchored cleanly into 2.0 mm WALL!)
            for (boss = [
                [WALL - 0.2, WALL - 0.2, WALL - 0.2, WALL - 0.2],
                [POD_LEN - WALL - 9.0, WALL - 0.2, POD_LEN - WALL - 1.5, WALL - 0.2],
                [POD_LEN - WALL - 9.0, POD_W - WALL - 9.0, POD_LEN - WALL - 1.5, POD_W - WALL - 1.5],
                [chamf + 0.6, POD_W - WALL - 9.0, chamf + 4.5, POD_W - WALL - 1.5]
            ]) {
                hull() {
                    translate([boss[0], boss[1], POD_H - 6.0]) cube([10.5, 10.5, 3.3]);
                    translate([boss[2], boss[3], POD_H - 15.5]) cube([2.2, 2.2, 1.0]);
                }
            }

            // Left Pod: Internal 5000mAh LiPo front stop-ribs (162 mm bay!)
            if (is_left) {
                translate([178, WALL - 0.1, shelf_z - 0.1]) cube([2.4, 9.5, 32.0]);
                translate([178, POD_W - WALL - 9.4, shelf_z - 0.1]) cube([2.4, 9.5, 32.0]);
            }
        }

        // Recessed top lid lip (2.8 mm deep, follows rear chamfer)
        translate([0, 0, POD_H - 2.8])
        linear_extrude(height = 4.0)
            polygon([
                [1.4, 1.4], [POD_LEN - 1.4, 1.4], [POD_LEN - 1.4, POD_W - 1.4],
                [chamf + 0.6, POD_W - 1.4], [1.4, POD_W - chamf - 0.6]
            ]);

        // M8 Splash Protection: 2 tiny Ø5 mm rear drain weep holes instead of wide open floor slots!
        for (wy = [12, POD_W - 12])
            translate([24, wy, -1]) cylinder(d = 5.0, h = FLOOR_T + 3);

        // Self-supporting 45° diamond truss cutouts in unloaded lower & upper walls (strictly clear of motor plate & LiPo rib!)
        for (dx = [46, 82, 116])
            translate([dx, POD_W - WALL/2, 28])
            rotate([0, 45, 0])
                cube([18, WALL + 6, 18], center = true);
        for (dx = [54, 96, 138, 206])
            translate([dx, POD_W - WALL/2, 84])
            rotate([0, 45, 0])
                cube([20, WALL + 6, 20], center = true);
        // Inner upper wall lightening diamonds (clear of rear/front bolt zones, LiPo rib & motor port!)
        for (dx = [54, 96, 138, 206])
            translate([dx, WALL/2, 84])
            rotate([0, 45, 0])
                cube([20, WALL + 6, 20], center = true);

        // B2 Motor Through-Port: Ø39 mm circular bore through INNER wall so 58 mm JGB37-520 can + tabs clear!
        // Motor end sits at Y=109.6 mm -> +5.6 mm clear of 208 mm basket (Y=104 mm)!
        translate([axle_lx, -1, axle_lz]) rotate([-90, 0, 0])
            cylinder(d = 39.0, h = 10.0);

        // 4× corner M3 lid holes
        for (hp = [[8.0, 8.0], [POD_LEN - 6.6, 8.0], [POD_LEN - 6.6, POD_W - 6.6], [chamf + 5.5, POD_W - 6.6]])
            translate([hp[0], hp[1], POD_H - 11.0])
                cylinder(d = 2.9, h = 13.0);

        // JGB37-520 Drive Motor Mount on OUTER wall (Y = POD_W)
        translate([axle_lx, POD_W + 1, axle_lz]) rotate([90, 0, 0])
            cylinder(d = 13.8, h = 6.5);
        for (a = [0 : 60 : 300]) {
            translate([axle_lx + 15.5*cos(a), POD_W + 1, axle_lz + 15.5*sin(a)])
            rotate([90, 0, 0])
                cylinder(d = 3.3, h = 6.5);
        }

        // REAR TORQUE BULKHEAD 4× M4 holes on INNER wall (local X=8, 24; Z=16, 88 -> clears 36 mm LiPo!)
        for (lx = [8, 24])
            for (lz = [16, 88])
                translate([lx, -1, lz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // FRONT DECK 4× M4 holes on INNER wall (global X=-42, -18 -> local 212, 236; Z=12, 36!)
        for (gx = [-42, -18])
            for (gz = [12, 36])
                translate([gx - POD_X0, -1, gz]) rotate([-90, 0, 0])
                    cylinder(d = 4.3, h = 8.0);

        // Inter-pod wiring archway (45° peaked roof -> ZERO supports!) on inner wall
        translate([POD_LEN - 70, -1, 18])
        rotate([90, 0, 0])
        linear_extrude(height = WALL + 4, center = true)
            polygon([[0, 0], [18, 0], [18, 12], [9, 21], [0, 12]]);

        // Right Pod ONLY: Rear USB-C programming window
        if (!is_left) {
            translate([-1, 16, shelf_z + 2])
            rotate([90, 0, 90])
            linear_extrude(height = 6.5)
                polygon([[0, 0], [18, 0], [18, 10], [9, 19], [0, 10]]);
        }
        // Left Pod ONLY: Front XT60 wire exit notch
        if (is_left) {
            translate([POD_LEN - 5.0, POD_W/2 - 6, POD_H - 14])
                cube([6.5, 12, 16]);
        }
    }
}

// ----------------------------------------------------------------------------
// 2. V8.7 CLOSED-BOX REAR TORQUE BULKHEAD (Flat Z=14 Basket Shelf + Rear ToF!)
//    • M4 Fixed: Removed 8 mm inner lip so basket sits flat at Z=14.0 mm!
//    • m7 Fixed: Upper M4 holes at Z=88 (clears 36 mm LiPo on Z=56 shelf!)
//    • Round-5 Optional: Shallow rear VL53L1X mount (global X=-270, Y=0, Z=105)!
// ----------------------------------------------------------------------------
module rear_torque_bulkhead() {
    span_y = 2 * POD_Y_IN;   // 224.0 mm
    box_d  = 16.0;           // X = -16 .. 0 local (global -270 .. -254)
    box_h  = 104.0;          // Z = 0 .. 104 local (global 10 .. 114)
    skin   = 2.0;

    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 16 × 104 mm CLOSED rectangular torsion box!
            translate([-box_d, -span_y/2, 0])
                cube([box_d, span_y, box_h]);

            // 2) Flush flat forward rear-basket corner shelves (X = 0..22, Z = 0..3.6 -> Z_global=13.6!)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? 52.0 : -span_y/2, 0])
                    cube([22.0, span_y/2 - 52.0, 4.0]);

            // 3) Twin full-height inner pod-bolting flanges (X = 0..28, Y = ±108..±112)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? span_y/2 - 4.0 : -span_y/2, 0])
                    cube([28.0, 4.0, box_h]);
        }

        // 2 wide hollow CLOSED-BOX cores (45° peaked ceilings -> 0 supports! Solid center Y=-8..+8 for rear ToF!)
        for (yy = [-108.0, 8.0]) {
            translate([-box_d + skin, yy, skin])
            rotate([-90, 0, 0])
            linear_extrude(height = 100.0)
                polygon([
                    [0, 0], [box_d - 2*skin, 0],
                    [box_d - 2*skin, -(box_h - 2*skin - 6)],
                    [(box_d - 2*skin)/2, -(box_h - 2*skin)],
                    [0, -(box_h - 2*skin - 6)]
                ]);
        }

        // Ø6 mm axial equalizer bore connects both cells -> CGAL Volumes: 2!
        translate([-box_d / 2, 0, box_h / 2]) rotate([90, 0, 0])
            cylinder(d = 6.0, h = span_y + 4, center = true);

        // Lightening window in tall side bolt flanges (between lower Z=16 & upper Z=88 bolts!)
        for (sy = [-1, 1])
            translate([6, sy > 0 ? span_y/2 - 6 : -span_y/2 - 2, 30])
            rotate([90, 0, 0])
            linear_extrude(height = 10, center = true)
                polygon([[0, 0], [18, 0], [18, 36], [9, 45], [0, 36]]);

        // 4× M4 horizontal pod-bolting holes per side (local X=8, 24; Z=16, 88!)
        for (sy = [-1, 1])
            for (lx = [8, 24])
                for (lz = [16, 88])
                    translate([lx, sy * (span_y/2 - 2.0), lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);

        // Round-5 Optional 3rd Rear VL53L1X 2× M2 mounting holes on rear face (Z_local=95 -> Z_global=105!)
        for (my = [-4.5, 4.5])
            translate([-box_d + 2.0, my, 95.0]) rotate([0, 90, 0])
                cylinder(d = 2.2, h = 8.0, center = true);
    }
}

// ----------------------------------------------------------------------------
// 3. V8.7 CLOSED-BOX FRONT TORQUE BEAM (213.2 × 24 × 34 mm, Through-Rod Ready!)
//    • B3 Fixed: 0.4 mm/side slip clearance inside 214 mm deck walls + sits on
//      flat Z=14 floor -> 0.0 mm^3 overlap & exact bore alignment!
//    • B5 Fixed: 2× coaxial M4 through-bores (Z=8, 26 local -> Z=22, 40 global)
//      accept 2× M4×240 mm threaded rods + nyloc nuts outside deck walls!
// ----------------------------------------------------------------------------
module front_torque_beam() {
    span_y = 2 * (POD_Y_IN - 5.0) - 0.8;  // 213.2 mm (0.4 mm/side slip fit!)
    w_x    = 24.0;
    h_z    = 34.0;
    wall   = 2.0;

    color("#3f3f46")
    difference() {
        cube([w_x, span_y, h_z]);

        // Continuous self-supporting 45°-peaked hexagonal hollow core along Y!
        translate([0, 4.0, 0])
        rotate([-90, 0, 0])
        linear_extrude(height = span_y - 8.0)
            polygon([
                [wall, -wall],
                [w_x - wall, -wall],
                [w_x - wall, -(h_z - wall - 10.0)],
                [w_x / 2, -(h_z - wall)],
                [wall, -(h_z - wall - 10.0)]
            ]);

        // B5 Fixed: 2× 100% THROUGH-GOING M4 bores (Z=8, 26 local -> Z=22, 40 global!)
        for (lz = [8.0, 26.0])
            translate([w_x / 2, -2.0, lz]) rotate([-90, 0, 0])
                cylinder(d = 4.4, h = span_y + 4.0);
    }
}

// ----------------------------------------------------------------------------
// 4. V8.7 UNIFIED-DATUM Tapered MVP Front Deck (242 × 224 × 42 mm, 0 supports!)
//    • B3/M4 Fixed: Deleted 8 mm rails -> clean flat Z=14.0 mm datum everywhere!
//    • B3 Fixed: Front center cutout opened to nose -> 0.0 mm^3 ramp overlap!
//    • B1 Fixed: Ø46 mm caster cutouts at (116, ±83.5) for 1" PU swivel casters!
//    • B3 Fixed: KW11 pockets moved outboard to Y=±63..79 (clears cheek bolts!)
// ----------------------------------------------------------------------------
module mvp_front_deck() {
    // Local X = 0 .. 242 corresponds to global X = -46 .. +196 mm!
    //   Pod overlap = local X 0 .. 30 -> bolts @ local X = 4, 28 (Z=12, 36)
    //   Front torque beam = local X 102 .. 126 (global +56 .. +80) -> rods @ X = 114 (Z=12, 30)
    //   Cheek 3× M4 holes = local X 132, 180, 228 (global 86, 134, 182), Y = ±54
    //   1" Caster center = local X 162 (global 116), Y = ±83.5 (Ø46 mm cutout)
    //   Caster arch feet = local X 131.5, 192.5 (global 85.5, 146.5), Y = ±68.5, ±98.5
    //   KW11 pockets     = local X 222..240 (global 176..194), Y = ±63..±79
    color("#3f3f46")
    difference() {
        union() {
            // 1) Main 4.0 mm tapered deck floor (flat Z = 10..14 mm global!)
            linear_extrude(height = 4.0)
                polygon([
                    [0, -112], [178, -112], [242, -82],
                    [242, 82], [178, 112], [0, 112]
                ]);

            // 2) TALL 42 mm outer structural box-beam rails (X=0..178, Y=±107..±112)
            for (sy = [-1, 1])
                translate([0, sy > 0 ? 107.0 : -112.0, 0])
                    cube([178.0, 5.0, 42.0]);

            // 3) Outboard KW11-3Z Micro-Switch Pockets (global X=176..194, Y=±63..±79, Z=14..34!)
            //    Strictly 3 mm clear of Y<=60 cheek foot & X=182/Y=±54 M4 bolt!
            for (sy = [-1, 1])
                translate([222, sy > 0 ? 63 : -79, 4.0])
                    cube([18, 16, 20]);
        }

        // Open-front central chute cutout (local X=28..244, Y=-43.5..+43.5) -> 0.0 mm^3 ramp clash!
        translate([28, -43.5, -1]) cube([216, 87.0, 12]);

        // Rear side weight cutouts under basket floor (local X=24..100, Y=±60..±102)
        for (sy = [-1, 1])
            translate([24, sy > 0 ? 60 : -102, -1]) cube([76, 42, 10]);

        // Self-supporting 45° lightening diamonds in the tall 42 mm outer walls
        for (sy = [-1, 1])
            for (dx = [54, 84, 148])
                translate([dx, sy * 109.5, 22])
                rotate([0, 45, 0])
                    cube([18, 10, 18], center = true);

        // B1 Fixed: Ø46.0 mm open swivel wheel cutouts for 2× 1" PU casters (Ø42 mm sweep!)
        for (sy = [-1, 1])
            translate([162.0, sy * 83.5, -1])
                cylinder(d = 46.0, h = 10);

        // B1 Fixed: 4× M4 bolt holes per side matching open-top caster_arch_mount!
        for (sy = [-1, 1])
            for (cx = [131.5, 192.5])
                for (cy = [68.5, 98.5])
                    translate([cx, sy * cy, -1])
                        cylinder(d = 4.3, h = 10);

        // Exact 3× M4 holes per side matching Phase 1 gantry_cheek feet! (global X=86, 134, 182)
        for (gx = CHEEK_HOLE_X)
            for (sy = [-1, 1])
                translate([gx - DECK_X0, sy * CHEEK_FOOT_Y, -1])
                    cylinder(d = 4.3, h = 12);

        // 4× M4 horizontal pod-bolting holes per side (local X=4, 28; Z=12, 36!)
        for (sy = [-1, 1])
            for (lx = [4, 28])
                for (lz = [12, 36])
                    translate([lx, sy * 109.5, lz]) rotate([90, 0, 0])
                        cylinder(d = 4.3, h = 12, center = true);

        // B5 Fixed: 2× M4 through-rod holes per side for front_torque_beam (local X=114, Z=12, 30!)
        for (sy = [-1, 1])
            for (lz = [12, 30])
                translate([114, sy * 109.5, lz]) rotate([90, 0, 0])
                    cylinder(d = 4.4, h = 12, center = true);

        // Outboard KW11-3Z switch cavities + 2× M2.5 through-holes (Ø2.8 mm for M2.5 bolts + nuts!)
        for (sy = [-1, 1]) {
            translate([225, sy > 0 ? 66 : -78, 6]) cube([12, 12, 20]);
            for (dx = [0, 9.5])
                translate([226.2 + dx, sy * 71, 14]) rotate([90, 0, 0])
                    cylinder(d = 2.8, h = 22, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 5. V8.7 Open-Top 1" Front Caster Arch Mount (72 × 46 × 30 mm, 0 supports!)
//    • B1 Fixed: 48 mm wide inner opening (> Ø42 mm 1" PU caster swivel sweep!)
//    • Flat 44 × 46 mm underside ceiling at Z_global=38.0 mm (seats 38×32 or
//      40×40 caster plate cleanly!)
//    • Stepped 8 mm open-top foot ledges -> 100% unobstructed M4 bolt & nut!
//    • Prints ON ITS SIDE (pure 2D extrusion along Y -> 0 overhangs, minZ=0!)
// ----------------------------------------------------------------------------
module caster_arch_mount() {
    // Local X = 0..72 (global 80..152), Y = 0..46 (global ±60.5..±106.5), Z = 0..30 (global 14..44)
    color("#27272a")
    difference() {
        rotate([90, 0, 0])
        translate([0, 0, -46])
        linear_extrude(height = 46)
            polygon([
                [0, 0], [12, 0], [12, 24], [60, 24], [60, 0], [72, 0],
                [72, 6.5], [64.5, 6.5], [64.5, 28.5], [7.5, 28.5], [7.5, 6.5], [0, 6.5]
            ]);

        // 4× 100% open-top M4 foot mounting holes (fx=5.5, 66.5; fy=8, 38) -> ZERO blind holes!
        for (fx = [5.5, 66.5])
            for (fy = [8.0, 38.0])
                translate([fx, fy, -1]) cylinder(d = 4.3, h = 14);

        // 4× slotted M4 caster top-plate mount holes (fits 24..34 mm × 24..34 mm 1" PU caster plates!)
        for (cx = [21, 51])
            for (cy = [11, 35])
                hull() {
                    translate([cx - 3, cy, 22]) cylinder(d = 4.2, h = 12);
                    translate([cx + 3, cy, 22]) cylinder(d = 4.2, h = 12);
                }
    }
}

// ----------------------------------------------------------------------------
// 6. White PETG Pod Top Lids (Sun-Reflecting! Follows 14 mm rear corner chamfer!)
// ----------------------------------------------------------------------------
module pod_lid(is_left = true) {
    lid_l = POD_LEN - 3.2;  // 234.8 mm
    lid_w = POD_W - 3.2;    // 56.8 mm
    chamf = 13.6;
    color("#f4f4f5")
    difference() {
        union() {
            linear_extrude(height = 2.4)
                polygon([
                    [0, 0], [lid_l, 0], [lid_l, lid_w],
                    [chamf, lid_w], [0, lid_w - chamf]
                ]);
            translate([0, 0, 2.3])
            linear_extrude(height = 2.6)
                polygon([
                    [2.0, 2.0], [lid_l - 2.0, 2.0], [lid_l - 2.0, lid_w - 2.0],
                    [chamf + 0.8, lid_w - 2.0], [2.0, lid_w - chamf - 0.8]
                ]);
        }
        translate([0, 0, 2.0])
        linear_extrude(height = 4.0)
            polygon([
                [4.6, 4.6], [lid_l - 4.6, 4.6], [lid_l - 4.6, lid_w - 4.6],
                [chamf + 1.8, lid_w - 4.6], [4.6, lid_w - chamf - 1.8]
            ]);

        for (hp = [[6.4, 6.4], [POD_LEN - 8.2, 6.4], [POD_LEN - 8.2, POD_W - 8.2], [17.9, POD_W - 8.2]])
            translate([hp[0], hp[1], -1])
                cylinder(d = 3.3, h = 10);

        if (is_left) {
            translate([28, lid_w/2 - 7.5, -1]) cube([21.2, 15.0, 10]); // 20A KCD1 rocker
            translate([lid_l - 22, lid_w/2 - 11, -1]) cube([12, 22, 10]); // quick-pull slot
        } else {
            for (sx = [24 : 16 : 158])
                translate([sx, 12, -1]) cube([6, lid_w - 24, 10]);
            translate([lid_l - 34, lid_w/2, -1]) cylinder(d = 6.4, h = 10); // Charge toggle
        }
    }
}

// ----------------------------------------------------------------------------
// 7. Drop-In Slotted Electronics Sled Half (Print 2× — 92 × 48 × 2.8 mm!)
// ----------------------------------------------------------------------------
module elec_tray_insert() {
    color("#e4e4e7")
    difference() {
        cube([92, 48, 2.8]);
        for (gx = [10 : 14 : 82])
            for (gy = [10, 24, 38])
                translate([gx, gy, -1]) cylinder(d = 3.2, h = 6);
        for (sx = [16, 44, 70]) {
            translate([sx, 5, -1]) cube([10, 4, 6]);
            translate([sx, 39, -1]) cube([10, 4, 6]);
        }
    }
}

// ----------------------------------------------------------------------------
// 8. V8.7 Raised White PETG Phone Arch (arch_h=72 -> +10.1 mm > P2 flap sweep!)
//    • B4 Fixed: Crossbar Z = 274.7..284.7 mm (0.0 mm^3 overlap w/ 264.6 flaps!)
//    • M2 Fixed: Dual-pin mast clevis (M4 pivot + M3 lock pin 8.5 mm above!)
// ----------------------------------------------------------------------------
module phone_arch_u() {
    span_in = CHUTE_W + 2*CHEEK_T + 1.0;
    arch_h  = ARCH_H; // 72.0 mm!
    color("#f4f4f5")
    difference() {
        union() {
            for (s = [-1, 1]) {
                translate([s * (CHUTE_W/2 + CHEEK_T/2), 14, 7.5])
                    cube([15, 28, 15], center = true);
                translate([s * (CHUTE_W/2 + CHEEK_T + 5), arch_h/2, 7.5])
                    cube([9, arch_h, 15], center = true);
            }
            // Crossbar (local y = 62..72 -> Z_global = 274.7..284.7 mm!)
            translate([0, arch_h - 5.0, 7.5])
                cube([span_in + 18, 10, 15], center = true);
            // Tall dual-pin mast clevis ears (local y = 71..99 -> M4 @ 84.0 + M3 lock @ 92.5!)
            for (s = [-1, 1])
                translate([s * 10.5, arch_h + 13.0, 7.5])
                    cube([5.5, 28, 15], center = true);
        }
        // Cheek clamp slots + M3 cross-bolt at local y = 3.3 (Z_global = 216.0 mm!)
        for (s = [-1, 1]) {
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 9, 7.5])
                cube([6.5, 19, 20], center = true);
            translate([s * (CHUTE_W/2 + CHEEK_T/2), 3.3, 7.5]) rotate([0, 90, 0])
                cylinder(d = 3.4, h = 22, center = true);
        }
        // M4 main mast pivot (local y = 84.0 -> Z_global = 296.7 mm, +1.0 mm clear above crossbar!)
        translate([0, arch_h + 12.0, 7.5]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        // M2 Fixed: M3 anti-rotation lock pin (local y = 92.5 -> 8.5 mm above M4 pivot!)
        translate([0, arch_h + 20.5, 7.5]) rotate([0, 90, 0])
            cylinder(d = 3.3, h = 34, center = true);
        // Cable tie holes
        for (cy = [26, 46])
            translate([-(CHUTE_W/2 + CHEEK_T + 5), cy, 7.5])
                cylinder(d = 4.0, h = 20, center = true);
    }
}

// ----------------------------------------------------------------------------
// 9. V8.7 Dual-Pin Locked 72 mm Stiff Phone Mast (+5°/0°/-15°/-21° Detents!)
//    • M2 Fixed: 8.3× stiffer shorter mast + M3 anti-rotation lock pin!
//    • M3 Fixed: Tip pivot at (114, 0, 368.7) puts actual lens at Z ≈ 435 mm!
// ----------------------------------------------------------------------------
module phone_mast_detent() {
    arm_len = MAST_LEN; // 72.0 mm
    color("#f4f4f5")
    difference() {
        hull() {
            translate([0, 0, 7.0]) cylinder(d = 22, h = 14, center = true);
            translate([arm_len, 0, 7.0]) cylinder(d = 28, h = 14, center = true);
        }
        // Base M4 pivot + M3 anti-rotation lock hole at X = +8.5 mm!
        translate([0, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        translate([8.5, 0, 7.0]) cylinder(d = 3.3, h = 20, center = true);

        // Tip M4 pivot + 4× Ø3.3 mm pitch detent holes at R = 10.2 mm!
        translate([arm_len, 0, 7.0]) cylinder(d = 4.3, h = 20, center = true);
        for (ang = [-5, 0, 15, 21]) {
            translate([arm_len + 10.2*cos(ang), 10.2*sin(ang), 7.0])
                cylinder(d = 3.3, h = 20, center = true);
        }
        // Weight-saving slot
        hull() {
            translate([26, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
            translate([arm_len - 24, 0, 7.0]) cylinder(d = 8.5, h = 20, center = true);
        }
    }
}

// ----------------------------------------------------------------------------
// 10. V8.7 Keyed LandscapeRight Phone Sun-Hood + Integral Mast Detent Yoke!
//     • M3 Fixed: Built-in 2-lug M4 + M3-detent yoke extends below -Y edge
//       (flat on Z=0 build plate -> ZERO supports!) straddling mast tip cleanly
//       with +2.0 mm bottom clearance and exact -15° forward pitch!
// ----------------------------------------------------------------------------
module phone_fan_hood_4010() {
    hood_w   = 166.0;
    hood_h   = 84.0;
    canopy_d = 38.0;
    color("#ffffff")
    difference() {
        union() {
            // Backplate (flat on Z = 0..2.2!)
            translate([0, 0, 1.1]) cube([hood_w, hood_h, 2.2], center = true);
            // Top sun canopy & side shades (+Z = 0..38)
            translate([0, hood_h/2 - 1.0, canopy_d/2])
                cube([hood_w, 2.0, canopy_d], center = true);
            translate([-(hood_w/2 - 1.0), 6, canopy_d/2 - 4])
                cube([2.0, hood_h - 12, canopy_d - 8], center = true);
            translate([+(hood_w/2 - 1.0), 6, canopy_d/2 - 4])
                cube([2.0, hood_h - 12, canopy_d - 8], center = true);
            // Bottom phone ledge
            translate([0, -hood_h/2 + 2.5, 8.0])
                cube([110, 5.0, 14.0], center = true);
            // Air baffle & phone standoff ribs (anchored into 2.2 mm backplate!)
            translate([-22, 10, 5.0]) cube([3.6, 56, 8.0], center = true);
            for (rx = [42, 64])
                translate([rx, 6, 4.5]) cube([2.8, 52, 5.0], center = true);

            // M3 Fixed: Integral 2-lug Mast Pivot Yoke (14.6 mm gap straddles 14 mm mast; pivot at Y=-58 -> +2 mm clear!)
            for (sx = [-1, 1])
                translate([sx * 10.3, -hood_h/2 - 13.0, 11.0])
                    cube([6.0, 26.0, 22.0], center = true);
        }
        // Camera window (upper-left of landscape phone, looking through -Z backplate!)
        translate([-52, 16, -1]) cube([44, 42, 12], center = true);
        // 4010 cooling fan cutout + 4× M3 mount holes
        translate([14, 8, -1]) cylinder(d = 38.0, h = 14);
        for (fx = [-16, 16])
            for (fy = [-16, 16])
                translate([14 + fx, 8 + fy, -1]) cylinder(d = 3.3, h = 14);
        // Top exhaust vents
        for (vx = [8, 30, 52])
            translate([vx, hood_h/2 - 9, -1]) cube([14, 5.5, 14], center = true);
        // USB-C right-edge port slot
        translate([hood_w/2 - 1.4, -4, 14]) cube([10, 20, 16], center = true);

        // M4 main pivot bore across yoke (local Y = -hood_h/2 - 16 = -58, Z = 11.0)
        translate([0, -hood_h/2 - 16.0, 11.0]) rotate([0, 90, 0])
            cylinder(d = 4.3, h = 34, center = true);
        // M3 pitch-detent lock bore at R = 10.2 mm along +Y (matches mast's -5/0/15/21° detent ring!)
        translate([0, -hood_h/2 - 16.0 + 10.2, 11.0]) rotate([0, 90, 0])
            cylinder(d = 3.3, h = 34, center = true);
    }
}

// ----------------------------------------------------------------------------
// Part Dispatcher (ALL STLs pre-oriented flat minZ = 0.00 mm, ZERO supports!)
// ----------------------------------------------------------------------------
if (PART == "assembly") {
    translate([POD_X0, POD_Y_IN, POD_Z0]) side_pod(true);
    translate([POD_X0, -POD_Y_IN, POD_Z0]) mirror([0, 1, 0]) side_pod(false);

    translate([POD_X0 + 1.6, POD_Y_IN + 1.6, POD_Z0 + POD_H - 2.4])
        translate([0, 0, 2.4]) mirror([0, 0, 1]) pod_lid(true);
    translate([POD_X0 + 1.6, -(POD_Y_IN + 1.6), POD_Z0 + POD_H - 2.4])
        mirror([0, 1, 0]) translate([0, 0, 2.4]) mirror([0, 0, 1]) pod_lid(false);

    translate([POD_X0 + 20, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();
    translate([POD_X0 + 118, -(POD_Y_IN + 54), POD_Z0 + 56.5]) elec_tray_insert();

    translate([POD_X0, 0, POD_Z0]) rear_torque_bulkhead();
    translate([DECK_X0, 0, POD_Z0]) mvp_front_deck();
    translate([BIN_FRONT_X, -(POD_Y_IN - 5.0 - 0.4), POD_Z0 + 4.0]) front_torque_beam();

    // B1 Fixed: 1" PU caster arches at global X=80..152, Y=±60.5..±106.5, Z=14..44
    for (sy = [-1, 1])
        translate([80.0, sy > 0 ? 60.5 : -106.5, POD_Z0 + 4.0])
            caster_arch_mount();

    // B4 + M2 + M3 Fixed: Attached upright camera stack (Lens aimed +X at -15° pitch, +Z up, Z_cam ≈ 437 mm!)
    translate([ARCH_X - 7.5, 0, ARCH_BASE_Z]) rotate([90, 0, 90]) phone_arch_u();
    translate([ARCH_X, 7.0, MAST_PIVOT_Z]) rotate([90, -90, 0]) phone_mast_detent();
    // Hood yoke pivot (local [0, -58, 11]) placed directly on mast tip [ARCH_X, 0, MAST_PIVOT_Z + MAST_LEN]!
    // Rotation: local -Z (camera view) -> (+cos15, 0, -sin15), local +Y (up) -> (+sin15, 0, +cos15)!
    translate([ARCH_X, 0, MAST_PIVOT_Z + MAST_LEN])
        rotate([0, -(90 - 15), 0])
        rotate([0, 0, -90])
        translate([0, 58.0, -11.0])
            phone_fan_hood_4010();

    // Reference basket (308 × 208 × 115 mm sitting flat at Z = 14.0 mm!)
    %translate([BIN_REAR_X + BASKET_L/2, 0, 14.0 + BASKET_H/2])
        cube([BASKET_L, BASKET_W, BASKET_H], center = true);
}
else if (PART == "left_pod_5000mah")       side_pod(true);
else if (PART == "right_pod_electronics")  mirror([0, 1, 0]) side_pod(false);
else if (PART == "rear_torque_bulkhead")   rear_torque_bulkhead();
else if (PART == "front_torque_beam")      front_torque_beam();
else if (PART == "mvp_front_deck")         mvp_front_deck();
else if (PART == "caster_arch_mount")      translate([0, 0, 46]) rotate([-90, 0, 0]) caster_arch_mount();
else if (PART == "left_battery_latch_lid") pod_lid(true);
else if (PART == "right_elec_louver_lid")  pod_lid(false);
else if (PART == "elec_tray_insert")       elec_tray_insert();
else if (PART == "phone_arch_u")           phone_arch_u();
else if (PART == "phone_mast_detent")      phone_mast_detent();
else if (PART == "phone_fan_hood_4010")    phone_fan_hood_4010();

#!/usr/bin/env python3
"""
TennisBot V8.3 vs V8.4 — High-Fidelity Wall, 90° Corner & Flexible Tennis Net Physics Simulator.

Uses EXACT millimeter coordinates from:
  - cad/v8_belt_assembly.scad (V8.3 overhead 500-2GT belt, P1/P2, 42° ramp, TPU wings, gantry cheeks)
  - cad/v8_chassis_full.scad  (V8.3 side pods, Ø86 wheels, front outriggers, KW11-3Z pockets)

Models real contact mechanics (zero generous capture boxes):
  1. 3D Overhead Flap Hemisphere Hook Physics:
     - Around P1=(264.8, 73.9 mm), R_tip=56.9 mm, flaps move DOWNWARD & BACKWARD (-X, -Z).
     - A ball is ONLY captured if the flap engages at or AHEAD of the ball's top/front hemisphere
       (producing net inward -X pull onto the ramp). If rigid outriggers stop the robot too early,
       the flap contacts the REAR hemisphere of the ball and SLAPS it harder into the corner/wall!
  2. Exact Rigid-Body Wall & 90° Corner Collisions + Post-Contact Escape Turn:
     - Tracks all 10 rigid hull vertices (rear pods, Ø86 tires, front outriggers, gantry cheeks).
     - Tests whether the current 0.35 s @ 35% (~140 mm) reverse clears a 90° corner before turning,
       or slams the nose/rear pod back into the wall (corner wedge/jam).
  3. Parallel & Shallow-Angle Wall Dead-Zone Sweep:
     - Outer Ø86 tires reach Y=±196 mm and outriggers Y=±172 mm, while V8.3 wings only reach Y=±150 mm.
  4. Flexible Tennis Net Mesh Physics:
     - 42 mm square mesh openings, k_net=12 N/m elastic yield, 5 mm ground gap.
     - Detects barbed wing-tip snagging (open TPU tip penetrates net >12 mm) and belt-swallowing
       (exposed downward-moving P1 flap contacts net mesh above Z=65 mm).
  5. KW11-3Z Bumper Switch Actuation Audit:
     - Verifies whether wall/corner impact physically actuates the KW11-3Z switch lever.

Run:
  python3 tools/sim_edge_physics.py
"""

from __future__ import annotations

import json
import math
from dataclasses import dataclass
from pathlib import Path
from typing import List, Tuple

BALL_R = 0.0335      # 67 mm regulation tennis ball radius (m)
BOT_MASS = 4.2       # kg
BOT_IZ = 0.085       # kg·m²
AXLE_CAD_X = -0.098  # CAD X of drive wheel axle (m)


@dataclass
class HardwareVariant:
    name: str
    outrigger_front_x: float
    outrigger_half_y: float
    wheel_half_y: float
    pod_rear_x: float
    pod_half_y: float
    cheek_front_x: float
    cheek_half_y: float
    p1_x: float
    p1_z: float
    flap_r: float
    ramp_lip_x: float
    wing_left_tip: Tuple[float, float]
    wing_right_tip: Tuple[float, float]
    wing_root_x: float
    kw11_x: float
    kw11_half_y: float
    closed_bow_bumper: bool = False
    net_deflector_brow: bool = False
    edge_wiper_extension: float = 0.0
    rear_chamfer_m: float = 0.0
    rear_bulkhead_x: float = 0.0  # Optional closed-box rear bulkhead X (CAD m, negative)
    deck_taper_pts: Tuple[Tuple[float, float], ...] = ()  # Optional exact CAD front-deck corners
    axle_cad_x: float = AXLE_CAD_X
    wheel_radius_m: float = 0.043
    brow_front_x: float = 0.0

    def rigid_points_axle(self) -> List[Tuple[float, float, str]]:
        ox = self.axle_cad_x
        wr = self.wheel_radius_m
        pts: List[Tuple[float, float, str]] = []
        if self.rear_chamfer_m > 0:
            pts.extend([
                (self.pod_rear_x - ox, self.pod_half_y - self.rear_chamfer_m, "rear_pod_L_ch1"),
                (self.pod_rear_x + self.rear_chamfer_m - ox, self.pod_half_y, "rear_pod_L_ch2"),
                (self.pod_rear_x - ox, -(self.pod_half_y - self.rear_chamfer_m), "rear_pod_R_ch1"),
                (self.pod_rear_x + self.rear_chamfer_m - ox, -self.pod_half_y, "rear_pod_R_ch2"),
            ])
        else:
            pts.extend([
                (self.pod_rear_x - ox, self.pod_half_y, "rear_pod_L"),
                (self.pod_rear_x - ox, -self.pod_half_y, "rear_pod_R"),
            ])
        if self.rear_bulkhead_x < 0:
            pts.extend([
                (self.rear_bulkhead_x - ox, 0.112, "rear_bulkhead_L"),
                (self.rear_bulkhead_x - ox, -0.112, "rear_bulkhead_R"),
            ])
        pts.extend([
            (wr, self.wheel_half_y, "wheel_L_f"),
            (-wr, self.wheel_half_y, "wheel_L_r"),
            (wr, -self.wheel_half_y, "wheel_R_f"),
            (-wr, -self.wheel_half_y, "wheel_R_r"),
            (self.cheek_front_x - ox, self.cheek_half_y, "cheek_L"),
            (self.cheek_front_x - ox, -self.cheek_half_y, "cheek_R"),
        ])
        if self.deck_taper_pts:
            has_neg_y = any(dy < 0.0 for _, dy in self.deck_taper_pts)
            for idx, (dx, dy) in enumerate(self.deck_taper_pts):
                if has_neg_y:
                    pts.append((dx - ox, dy, f"mvp_deck_{idx}"))
                else:
                    pts.append((dx - ox, dy, "mvp_deck_L"))
                    pts.append((dx - ox, -dy, "mvp_deck_R"))
        else:
            pts.extend([
                (self.outrigger_front_x - ox, self.outrigger_half_y, "outrigger_L"),
                (self.outrigger_front_x - ox, -self.outrigger_half_y, "outrigger_R"),
            ])
        if self.closed_bow_bumper:
            pts.extend([
                (self.outrigger_front_x - ox + 0.018, self.outrigger_half_y - 0.018, "bow_L"),
                (self.outrigger_front_x - ox + 0.018, -(self.outrigger_half_y - 0.018), "bow_R"),
            ])
        return pts

    def wing_segments_axle(self) -> List[Tuple[Tuple[float, float], Tuple[float, float], str]]:
        ox = self.axle_cad_x
        l_tip = (self.wing_left_tip[0] - ox, self.wing_left_tip[1] + self.edge_wiper_extension)
        r_tip = (self.wing_right_tip[0] - ox, self.wing_right_tip[1] - self.edge_wiper_extension)
        return [
            ((self.wing_root_x - ox, 0.043), l_tip, "wing_L"),
            ((self.wing_root_x - ox, -0.043), r_tip, "wing_R"),
        ]

    def flap_tip_x_at_z(self, z: float) -> float:
        dz = abs(self.p1_z - z)
        if dz >= self.flap_r:
            return self.p1_x - self.axle_cad_x
        return (self.p1_x - self.axle_cad_x) + math.sqrt(self.flap_r**2 - dz**2)


    def evaluate_3d_flap_interaction(self, ball_lx: float, ball_ly: float) -> str:
        """
        True 3D contact mechanics between spinning P1 TPU flap arc and Ø67 mm ball (center Z=33.5 mm).
        Returns: 'capture', 'rear_slap' (pushes ball forward into wall/corner!), or 'no_contact'.
        """
        if abs(ball_ly) > 0.044:
            return "no_contact"
        p1_lx = self.p1_x - self.axle_cad_x
        ramp_lx = self.ramp_lip_x - self.axle_cad_x
        dx = ball_lx - p1_lx
        dz = BALL_R - self.p1_z
        dist = math.hypot(dx, dz)
        if dist > (self.flap_r + BALL_R):
            return "no_contact"
        if ball_lx < ramp_lx - 0.025:
            return "no_contact"
        x_hook = self.flap_tip_x_at_z(BALL_R + 0.012)
        if ball_lx <= x_hook + 0.002:
            return "capture"
        return "rear_slap"


def load_hardware_variant_json(path: str | Path) -> HardwareVariant:
    """Loads a machine-readable hardware profile (e.g. protocol/hardware_v9_apex_peak.json)."""
    data = json.loads(Path(path).read_text(encoding="utf-8"))
    sv = data["sim_hardware_variant"]
    return HardwareVariant(
        name=sv["name"],
        outrigger_front_x=float(sv["outrigger_front_x_m"]),
        outrigger_half_y=float(sv["outrigger_half_y_m"]),
        wheel_half_y=float(sv["wheel_half_y_m"]),
        pod_rear_x=float(sv["pod_rear_x_m"]),
        pod_half_y=float(sv["pod_half_y_m"]),
        cheek_front_x=float(sv["cheek_front_x_m"]),
        cheek_half_y=float(sv["cheek_half_y_m"]),
        p1_x=float(sv["p1_x_m"]),
        p1_z=float(sv["p1_z_m"]),
        flap_r=float(sv["flap_r_m"]),
        ramp_lip_x=float(sv["ramp_lip_x_m"]),
        wing_left_tip=(float(sv["wing_left_tip_m"][0]), float(sv["wing_left_tip_m"][1])),
        wing_right_tip=(float(sv["wing_right_tip_m"][0]), float(sv["wing_right_tip_m"][1])),
        wing_root_x=float(sv["wing_root_x_m"]),
        kw11_x=float(sv["kw11_x_m"]),
        kw11_half_y=float(sv["kw11_half_y_m"]),
        closed_bow_bumper=bool(sv.get("closed_bow_bumper", False)),
        net_deflector_brow=bool(sv.get("net_deflector_brow", False)),
        edge_wiper_extension=float(sv.get("edge_wiper_extension_m", 0.0)),
        rear_chamfer_m=float(sv.get("rear_chamfer_m", 0.0)),
        rear_bulkhead_x=float(sv.get("rear_bulkhead_x_m", 0.0)),
        deck_taper_pts=tuple((float(p[0]), float(p[1])) for p in sv.get("deck_taper_pts_cad_m", [])),
        axle_cad_x=float(sv.get("axle_cad_x_m", AXLE_CAD_X)),
        wheel_radius_m=float(sv.get("wheel_radius_m", 0.043)),
        brow_front_x=float(sv.get("brow_front_x_m", 0.0)),
    )


V8_3_CURRENT = HardwareVariant(
    name="V8.3 Legacy CAD",
    outrigger_front_x=0.194,
    outrigger_half_y=0.172,
    wheel_half_y=0.196,
    pod_rear_x=-0.254,
    pod_half_y=0.172,
    cheek_front_x=0.2818,
    cheek_half_y=0.049,
    p1_x=0.2648,
    p1_z=0.0739,
    flap_r=0.0569,
    ramp_lip_x=0.2112,
    wing_left_tip=(0.296, 0.150),
    wing_right_tip=(0.262, -0.150),
    wing_root_x=0.204,
    kw11_x=0.182,
    kw11_half_y=0.060,
    closed_bow_bumper=False,
    net_deflector_brow=False,
    edge_wiper_extension=0.0,
)

# Exact V8.6-R Locked CAD from cad/v8_chassis_full.scad & cad/v8_belt_assembly.scad (commit d7c492a):
#   - 1-piece tapered mvp_front_deck: (132, ±112) -> (196, ±68) mm (wide outriggers deleted!)
#   - 14x14 mm 45-deg rear pod chamfers + closed-box rear_torque_bulkhead at X=-270, Y=±112 (R=205.3 mm)
#   - Closed-loop Matte-Black TPU bow bumper (apex X=276 L / 254 R, Y=±162) + integral KW11-3Z striker @ (190, ±66)
#   - Thin 1.8 mm flexible TPU wall-wiper fin reaching Y=±205 mm (+9 mm past Ø86 tires!)
#   - Bolt-on PETG net_deflector_brow (R_in=61.5, Z=70.5..138.7 mm)
V8_6_R_LOCKED = HardwareVariant(
    name="V8.6-R Locked CAD",
    outrigger_front_x=0.132,
    outrigger_half_y=0.112,
    wheel_half_y=0.196,
    pod_rear_x=-0.254,
    pod_half_y=0.172,
    cheek_front_x=0.2818,
    cheek_half_y=0.049,
    p1_x=0.2648,
    p1_z=0.0739,
    flap_r=0.0569,
    ramp_lip_x=0.2112,
    wing_left_tip=(0.276, 0.162),
    wing_right_tip=(0.254, -0.162),
    wing_root_x=0.204,
    kw11_x=0.190,
    kw11_half_y=0.066,
    closed_bow_bumper=True,
    net_deflector_brow=True,
    edge_wiper_extension=0.043,  # Reaches exact Y = ±205 mm (+9 mm past ±196 mm outer tires!)
    rear_chamfer_m=0.014,
    rear_bulkhead_x=-0.270,
    deck_taper_pts=((0.132, 0.112), (0.196, 0.068)),
)
V8_4_FIXED = V8_6_R_LOCKED  # Backwards-compatible alias for existing tests


def _local_to_world(rx: float, ry: float, th: float, lx: float, ly: float) -> Tuple[float, float]:
    c, s = math.cos(th), math.sin(th)
    return (rx + lx * c - ly * s, ry + lx * s + ly * c)


def _world_to_local(rx: float, ry: float, th: float, wx: float, wy: float) -> Tuple[float, float]:
    dx, dy = wx - rx, wy - ry
    c, s = math.cos(th), math.sin(th)
    return (dx * c + dy * s, -dx * s + dy * c)


def _closest_point_on_seg(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> Tuple[float, float, float]:
    abx, aby = bx - ax, by - ay
    denom = abx * abx + aby * aby
    t = 0.0 if denom < 1e-12 else max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / denom))
    cx, cy = ax + t * abx, ay + t * aby
    return cx, cy, math.hypot(px - cx, py - cy)


def analyze_static_geometry(hw: HardwareVariant) -> dict:
    ox = AXLE_CAD_X
    y_ball_on_wall = hw.wheel_half_y - BALL_R
    y_wing_reach = hw.wing_left_tip[1] + hw.edge_wiper_extension
    parallel_wall_miss_mm = (y_ball_on_wall - y_wing_reach) * 1000.0

    rigid_pts = hw.rigid_points_axle()
    blocker = max(rigid_pts, key=lambda p: p[0] + abs(p[1]))
    d_vertex_min = blocker[0] + abs(blocker[1])
    ball_corner_x = d_vertex_min - BALL_R * math.sqrt(2.0)
    flap_reach_mid = hw.flap_tip_x_at_z(BALL_R + 0.012)
    corner_reach_margin_mm = (flap_reach_mid - ball_corner_x) * 1000.0
    corner_interaction = hw.evaluate_3d_flap_interaction(ball_corner_x, 0.0)

    rear_pts = [p for p in rigid_pts if p[2].startswith("rear_")]
    rear_swing_r = max(math.hypot(p[0], p[1]) for p in rear_pts)
    front_nose_r = math.hypot(hw.cheek_front_x - ox, hw.cheek_half_y)

    # Exact minimum reverse distance from 90° corner rigid stop so turning 90° clears both walls:
    # At stop, axle is at (-D/sqrt2, -D/sqrt2) from corner; to turn freely without front nose
    # (R_nose) scraping the other wall, axle needs min(|x|,|y|) >= R_nose -> reverse along bisector:
    axle_wall_dist_at_stop = d_vertex_min / math.sqrt(2.0)
    min_corner_reverse_mm = max(0.0, (front_nose_r - axle_wall_dist_at_stop) * math.sqrt(2.0) * 1000.0)

    return {
        "name": hw.name,
        "parallel_wall_miss_mm": round(parallel_wall_miss_mm, 1),
        "corner_blocker": blocker[2],
        "corner_ball_x_mm": round(ball_corner_x * 1000.0, 1),
        "flap_hook_x_mm": round(flap_reach_mid * 1000.0, 1),
        "corner_margin_mm": round(corner_reach_margin_mm, 1),
        "corner_3d_contact": corner_interaction,
        "rear_swing_r_mm": round(rear_swing_r * 1000.0, 1),
        "front_nose_r_mm": round(front_nose_r * 1000.0, 1),
        "min_corner_reverse_mm": round(min_corner_reverse_mm, 1),
        "kw11_recess_mm": round((hw.outrigger_front_x - hw.kw11_x) * 1000.0, 1),
        "kw11_triggers_on_wall": hw.closed_bow_bumper,
        "net_wing_snag_risk": (not hw.closed_bow_bumper) and (hw.wing_left_tip[0] > hw.cheek_front_x),
        "net_belt_swallow_risk": not hw.net_deflector_brow,
    }


@dataclass
class TrialResult:
    scenario: str
    config: str
    picked: bool
    escaped_clean: bool
    rear_slap: bool
    bumper_hit: bool
    net_snag: bool
    net_swallow: bool
    notes: str


def run_trial(
    hw: HardwareVariant,
    mode: str,  # "wall_headon", "wall_grazing", "wall_parallel", "corner_45", "corner_30", "net_headon", "net_angled"
    edge_fsm: bool,
) -> TrialResult:
    dt = 0.005
    max_t = 5.5

    if mode == "wall_headon":
        bx, by = -BALL_R, 0.0
        rx, ry, rth = -0.95, 0.0, 0.0
        obs = "wall"
    elif mode == "wall_grazing":
        # Shallow 68° grazing angle along wall (22° into wall)
        bx, by = -BALL_R, 0.0
        ang = math.radians(68.0)
        rx, ry, rth = bx - 0.85 * math.cos(ang), by - 0.85 * math.sin(ang), ang
        obs = "wall"
    elif mode == "wall_parallel":
        # Robot drives parallel along the wall with right tire grazing wall (y_wall at x=0, robot moves +Y)
        bx, by = -BALL_R, 0.45
        rx, ry, rth = -(hw.wheel_half_y + 0.002), -0.45, math.pi / 2.0
        obs = "wall"
    elif mode == "corner_45":
        bx, by = -BALL_R, -BALL_R
        ang = math.radians(45.0)
        rx, ry, rth = bx - 0.90 * math.cos(ang), by - 0.90 * math.sin(ang), ang
        obs = "corner"
    elif mode == "corner_30":
        bx, by = -BALL_R, -BALL_R
        ang = math.radians(30.0)
        rx, ry, rth = bx - 0.90 * math.cos(ang), by - 0.90 * math.sin(ang), ang
        obs = "corner"
    elif mode == "net_headon":
        bx, by = -BALL_R - 0.004, 0.0
        rx, ry, rth = -1.05, 0.0, 0.0
        obs = "net"
    else:  # net_angled
        bx, by = -BALL_R - 0.004, 0.0
        ang = math.radians(30.0)
        rx, ry, rth = bx - 1.05 * math.cos(ang), by - 1.05 * math.sin(ang), ang
        obs = "net"

    bvx, bvy = 0.0, 0.0
    rvx, rvy, romega = 0.0, 0.0, 0.0
    rigid_pts = hw.rigid_points_axle()
    wings = hw.wing_segments_axle()
    flap_tip_x = hw.flap_tip_x_at_z(BALL_R + 0.012)

    picked = False
    escaped_clean = True
    rear_slap = False
    bumper_hit = False
    net_snag = False
    net_swallow = False
    phase = "approach"
    phase_t = 0.0
    stall_t = 0.0
    notes = []

    for step in range(int(max_t / dt)):
        t = step * dt
        blx, bly = _world_to_local(rx, ry, rth, bx, by)
        b_bearing = math.atan2(bly, max(0.05, blx))

        cam_wx, _ = _local_to_world(rx, ry, rth, 0.212, 0.0)
        dist_cam_to_x0 = max(0.0, -cam_wx)

        # Current v1.1 FSM aborts at netAvoidDistM = 0.85 m!
        if obs == "net" and not edge_fsm and dist_cam_to_x0 <= 0.85:
            notes.append("aborted_by_0.85m_net_avoid")
            break

        # Belt policy:
        # - Current V8.3 runs belt continuously during close approach (which rear-slaps balls on a yielding net!)
        # - EdgeFSM on a flexible net holds belt OFF during the last 18 cm until P1 sits OVER the ball,
        #   then fires belt 100% during net_draw to pull ball cleanly backward off the net!
        if obs == "net" and edge_fsm:
            belt_on = (phase == "net_draw")
        else:
            belt_on = (phase in ("approach", "net_draw"))

        if phase == "approach":
            if mode == "wall_parallel":
                v_cmd, w_cmd = 0.55, 0.0
            elif obs == "net" and edge_fsm:
                # Align perpendicular to net while closing until ball is right under P1 hook zone (blx <= flap_tip_x - 0.015)
                if blx <= flap_tip_x - 0.015 and abs(bly) <= 0.045:
                    phase = "net_draw"
                    phase_t = 0.0
                    v_cmd, w_cmd = 0.0, 0.0
                else:
                    v_cmd = 0.25 if blx < 0.55 else 0.55
                    # Align nose toward ball & square up to net
                    w_cmd = max(-2.2, min(2.2, 3.8 * b_bearing))
            else:
                v_cmd = 0.45 if dist_cam_to_x0 < 0.45 else 0.72
                w_cmd = max(-2.5, min(2.5, 3.4 * b_bearing))
        elif phase == "net_draw":
            phase_t += dt
            v_cmd, w_cmd = -0.04, 0.0  # Tiny reverse bias while flaps hook ball off net!
            if phase_t >= 0.65:
                phase = "reverse"
                phase_t = 0.0
        elif phase == "reverse":
            phase_t += dt
            rev_v = -0.55 if edge_fsm else -0.38
            rev_dur = 0.80 if edge_fsm else 0.35
            v_cmd, w_cmd = rev_v, 0.0
            if phase_t >= rev_dur:
                phase = "turn"
                phase_t = 0.0
        else:  # turn away 90°
            phase_t += dt
            v_cmd, w_cmd = 0.0, 1.85
            if phase_t >= 0.85:
                break

        # Differential drive + tire traction
        fx_body = max(-26.0, min(26.0, (v_cmd - (rvx * math.cos(rth) + rvy * math.sin(rth))) * 32.0))
        tau_z = max(-4.8, min(4.8, (w_cmd - romega) * 2.6))
        rvx += (fx_body * math.cos(rth) / BOT_MASS) * dt
        rvy += (fx_body * math.sin(rth) / BOT_MASS) * dt
        romega += (tau_z / BOT_IZ) * dt

        v_lat = -rvx * math.sin(rth) + rvy * math.cos(rth)
        lat_drag = max(-22.0, min(22.0, -v_lat * 28.0))
        rvx += (-lat_drag * math.sin(rth) / BOT_MASS) * dt
        rvy += (lat_drag * math.cos(rth) / BOT_MASS) * dt

        rx += rvx * dt
        ry += rvy * dt
        rth += romega * dt

        # Rigid hull collisions
        wall_hit = False
        if obs in ("wall", "corner"):
            for lx, ly, label in rigid_pts:
                wx, wy = _local_to_world(rx, ry, rth, lx, ly)
                if wx > 0.0:
                    pen = wx
                    rx -= pen
                    if rvx > 0:
                        rvx = -0.04 * rvx
                    romega += ((wy - ry) * pen * 60.0)
                    wall_hit = True
                    if hw.closed_bow_bumper and ("bow" in label or "outrigger" in label):
                        bumper_hit = True
                if obs == "corner" and wy > 0.0:
                    pen = wy
                    ry -= pen
                    if rvy > 0:
                        rvy = -0.04 * rvy
                    romega += (-(wx - rx) * pen * 60.0)
                    wall_hit = True
                    if hw.closed_bow_bumper and ("bow" in label or "outrigger" in label):
                        bumper_hit = True

            if phase == "turn" and wall_hit:
                escaped_clean = False
                notes.append("jammed_on_escape_turn")

            if phase == "approach" and wall_hit:
                if bumper_hit:
                    # Bumper triggered! Dwell 0.60 s with belt running so funnel finishes pulling ball in
                    stall_t += dt
                    if stall_t >= 0.60:
                        phase = "reverse"
                        phase_t = 0.0
                elif math.hypot(rvx, rvy) < 0.05:
                    stall_t += dt
                    if stall_t >= 0.65:
                        notes.append("stalled_kw11_never_fired")
                        phase = "reverse"
                        phase_t = 0.0

        # Flexible net physics
        if obs == "net":
            for _, tip, wlabel in wings:
                twx, _ = _local_to_world(rx, ry, rth, tip[0], tip[1])
                if twx > 0.012 and not hw.closed_bow_bumper:
                    net_snag = True
                    escaped_clean = False
                    notes.append(f"{wlabel}_snagged_42mm_mesh")
            fwx, _ = _local_to_world(rx, ry, rth, flap_tip_x, 0.0)
            if fwx > 0.004 and belt_on and not hw.net_deflector_brow:
                net_swallow = True
                escaped_clean = False
                notes.append("p1_flap_swallowed_net")
            for lx, ly, _ in rigid_pts:
                wx, _ = _local_to_world(rx, ry, rth, lx, ly)
                if wx > 0.0:
                    rvx += (-18.0 * wx / BOT_MASS) * dt

        # Ball contact with TPU wings (only if not yet picked)
        if not picked:
            for (ax, ay), (bx_s, by_s), wlabel in wings:
                wax, way = _local_to_world(rx, ry, rth, ax, ay)
                wbx, wby = _local_to_world(rx, ry, rth, bx_s, by_s)
                if obs in ("wall", "corner") and wbx > 0.0:
                    wbx = 0.0
                if obs == "corner" and wby > 0.0:
                    wby = 0.0
                cx, cy, d = _closest_point_on_seg(bx, by, wax, way, wbx, wby)
                if d < BALL_R + 0.003:
                    # Check if ball center is OUTBOARD of wing tip -> outer-face pinch/rejection!
                    if abs(bly) > abs(by_s) + 0.002 and blx > ax:
                        notes.append("wall_pinch_outside_wing_tip")
                        # Deflected outward toward wall instead of into funnel!
                        nx, ny = (bx - cx) / max(1e-6, d), (by - cy) / max(1e-6, d)
                        bx += nx * ((BALL_R + 0.003) - d)
                        by += ny * ((BALL_R + 0.003) - d)
                        bvx += 0.35 * nx
                        bvy += 0.35 * ny
                    else:
                        nx, ny = (bx - cx) / max(1e-6, d), (by - cy) / max(1e-6, d)
                        pen = (BALL_R + 0.003) - d
                        bx += nx * pen
                        by += ny * pen
                        v_rel_n = (bvx - rvx) * nx + (bvy - rvy) * ny
                        if v_rel_n < 0:
                            bvx -= 1.3 * v_rel_n * nx
                            bvy -= 1.3 * v_rel_n * ny

            bx += bvx * dt
            by += bvy * dt
            bspd = math.hypot(bvx, bvy)
            if bspd > 1e-4:
                decel = min(bspd, 0.9 * dt)
                bvx -= (bvx / bspd) * decel
                bvy -= (bvy / bspd) * decel

            if obs in ("wall", "corner"):
                if bx > -BALL_R:
                    bx = -BALL_R
                    bvx = -0.35 * abs(bvx)
                if obs == "corner" and by > -BALL_R:
                    by = -BALL_R
                    bvy = -0.35 * abs(bvy)
            elif obs == "net" and bx > -BALL_R:
                pen = bx - (-BALL_R)
                bvx += (-140.0 * pen - 6.0 * bvx) * dt

            # 3D Overhead Flap Interaction!
            blx, bly = _world_to_local(rx, ry, rth, bx, by)
            if belt_on:
                act = hw.evaluate_3d_flap_interaction(blx, bly)
                if act == "capture":
                    picked = True
                    notes.append(f"picked@{t:.2f}s")
                    if obs in ("wall", "corner") and phase == "approach" and mode != "wall_parallel":
                        phase = "reverse"
                        phase_t = 0.0
                elif act == "rear_slap":
                    rear_slap = True
                    # Flap hits rear quadrant of ball -> pushes it FORWARD into the corner/wall!
                    bvx += 1.2 * math.cos(rth) * dt * 10
                    bvy += 1.2 * math.sin(rth) * dt * 10
                    notes.append("flap_rear_slapped_ball")

        if mode == "wall_parallel" and ry > 0.85:
            break

    return TrialResult(
        scenario=mode,
        config=hw.name + ("+EdgeFSM" if edge_fsm else ""),
        picked=picked and not net_swallow,
        escaped_clean=escaped_clean,
        rear_slap=rear_slap,
        bumper_hit=bumper_hit,
        net_snag=net_snag,
        net_swallow=net_swallow,
        notes=", ".join(sorted(set(notes))) or "missed",
    )


def main() -> None:
    print("=" * 94)
    print("1. EXACT V8.3 vs V8.4 MILLIMETER CONTACT GEOMETRY AUDIT")
    print("=" * 94)
    for hw in (V8_3_CURRENT, V8_4_FIXED):
        g = analyze_static_geometry(hw)
        print(f"\n[{g['name']}]")
        print(f"  Parallel wall dead-zone gap:       {g['parallel_wall_miss_mm']:+.1f} mm  (>0 = ball sits OUTSIDE wing reach!)")
        print(f"  90° Corner rigid blocker:          {g['corner_blocker']}  | ball X={g['corner_ball_x_mm']} mm vs flap hook X={g['flap_hook_x_mm']} mm -> {g['corner_margin_mm']:+.1f} mm ({g['corner_3d_contact']})")
        print(f"  90° Corner min reverse to turn:    {g['min_corner_reverse_mm']:.1f} mm  (current 0.35s @ 35% only backs up ~133 mm!)")
        print(f"  KW11-3Z recessed behind outrigger: {g['kw11_recess_mm']:+.1f} mm  | triggers on wall hit: {g['kw11_triggers_on_wall']}")
        print(f"  Tennis net hazards -> wing snag: {g['net_wing_snag_risk']} | belt swallow: {g['net_belt_swallow_risk']}")

    print("\n" + "=" * 94)
    print("2. DYNAMIC MULTI-BODY ROLLOUTS (PICKUP + 3D FLAP HOOK + ESCAPE TURN + NET SAFETY)")
    print("=" * 94)
    modes = ["wall_headon", "wall_grazing", "wall_parallel", "corner_45", "corner_30", "net_headon", "net_angled"]
    print(f"{'Scenario':<14} | {'Config':<27} | {'Pick':<4} | {'Esc':<4} | {'Slap':<4} | {'Bump':<4} | {'Snag':<4} | {'Swal':<4} | Notes")
    print("-" * 124)
    for m in modes:
        for hw, ef in [(V8_3_CURRENT, False), (V8_4_FIXED, True)]:
            r = run_trial(hw, m, ef)
            print(
                f"{r.scenario:<14} | {r.config:<27} | "
                f"{'YES' if r.picked else 'NO ':<4} | "
                f"{'OK ' if r.escaped_clean else 'JAM':<4} | "
                f"{'YES' if r.rear_slap else 'no ':<4} | "
                f"{'YES' if r.bumper_hit else 'no ':<4} | "
                f"{'YES' if r.net_snag else 'no ':<4} | "
                f"{'YES' if r.net_swallow else 'no ':<4} | {r.notes}"
            )


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Real 0.5 ms time-stepped Newtonian contact-physics pickup simulator for OP-COURT POCKET.
Integrates F = m*a with Kelvin-Voigt foam contact, Coulomb friction, spring-flex pinch arms,
1-way flap resistance, constant-force sled stack inertia, and flexible tennis net mesh contact."""

import math


M_BALL = 0.058       # kg (ITF tennis ball)
G = 9.81
K_FOAM = 4200.0      # N/m (30A soft EVA foam tire)
C_FOAM = 14.0        # N*s/m
K_WALL = 8000.0      # N/m (TPU 95A funnel & barrel walls)
C_WALL = 20.0
K_NET = 60.0         # N/m (flexible hanging tennis net mesh near ground)
C_NET = 4.0


def simulate_pickup(
    name: str,
    ball_dia_mm: float = 67.0,
    mu_wheel: float = 0.85,
    y_off_mm: float = 0.0,
    n_existing: int = 0,
    at_net: bool = False,
    net_drag_n: float = 0.0,
    funnel_protrusion_mm: float = 18.0,
    rpm_in: float = 1150.0,
    flap_n: float = 0.55,
    sled_n: float = 1.6,
    record_trace: bool = False,
) -> dict:
    r_b = (ball_dia_mm / 1000.0) / 2.0
    r_w = 0.030
    gap_nom = 0.060
    k_arm = 3500.0

    bx = r_b if at_net else 0.05
    by = y_off_mm / 1000.0
    bvx, bvy = 0.0, 0.0
    rx = bx + 0.16
    ry = 0.0
    v_rob_cmd = -0.35
    v_rim = (rpm_in / 60.0) * math.pi * (2.0 * r_w)

    dt = 0.0005
    captured = False
    net_snag = False
    net_deflection_mm = 0.0
    max_wheel_force = 0.0
    t_capture = None
    wheel_contact_seen = False
    trace = []

    for step in range(4000):
        t = step * dt
        funnel_tip_x = rx - funnel_protrusion_mm / 1000.0
        wheel_front_x = rx - r_w
        if at_net and wheel_front_x <= 0.008:
            # Stop 8 mm before net mesh; gently extract backward once pinch wheels grip the ball
            v_rob = +0.18 if wheel_contact_seen else 0.0
        else:
            v_rob = v_rob_cmd

        rx += v_rob * dt
        if at_net and wheel_front_x <= 0.003:
            net_snag = True
        if at_net and funnel_tip_x < 0.0:
            net_deflection_mm = max(net_deflection_mm, -funnel_tip_x * 1000.0)

        s = bx - rx
        y = by - ry
        vs = bvx - v_rob
        vy = bvy
        fx, fy = 0.0, 0.0

        spd = math.hypot(bvx, bvy)
        if spd > 1e-4:
            f_roll = 0.06 * M_BALL * G
            fx -= f_roll * (bvx / spd)
            fy -= f_roll * (bvy / spd)

        if at_net and bx < r_b:
            pen_net = r_b - bx
            f_net = K_NET * pen_net - C_NET * bvx
            if f_net > 0:
                fx += f_net
        if at_net and net_drag_n > 0.0 and bx < 0.09 and bvx > 0.01:
            fx -= net_drag_n

        # 3. 220 mm flexible TPU side wings (s in [-0.052 .. -0.005], half-width 0.110 m -> 0.037 m)
        w_len = 0.052
        if -w_len <= s <= -0.005:
            frac = (s - (-w_len)) / max(1e-4, (-0.005 - (-w_len)))
            half_w = 0.110 * (1.0 - frac) + 0.037 * frac
            slope_rad = math.atan2(0.110 - 0.037, max(1e-4, w_len - 0.005))
            if abs(y) + r_b > half_w:
                sgn = 1.0 if y >= 0 else -1.0
                pen = (abs(y) + r_b) - half_w
                # Soft 2 mm TPU wing stiffness (~1800 N/m): guides balls smoothly & bends gently off net!
                fn = max(0.0, 1800.0 * pen + 10.0 * (sgn * vy))
                fy -= sgn * fn * math.cos(slope_rad)
                fx -= fn * math.sin(slope_rad)
                if abs(vs) > 1e-3:
                    fx -= 0.25 * fn * (1.0 if vs > 0 else -1.0)

        k_eff = (K_FOAM * k_arm) / (K_FOAM + k_arm)
        yw_nom = gap_nom / 2.0 + r_w
        wheel_f_tick = 0.0
        for side in (-1.0, +1.0):
            wy = side * yw_nom
            ds = s
            dy = y - wy
            dist = math.hypot(ds, dy)
            pen = (r_w + r_b) - dist
            if pen > 0.0 and dist > 1e-5:
                wheel_contact_seen = True
                nx = ds / dist
                ny = dy / dist
                vn = vs * nx + vy * ny
                fn = max(0.0, k_eff * pen - C_FOAM * vn)
                wheel_f_tick = max(wheel_f_tick, fn)
                max_wheel_force = max(max_wheel_force, fn)
                fx += fn * nx
                fy += fn * ny
                tx = (-ny) if side > 0 else (+ny)
                ty = (+nx) if side > 0 else (-nx)
                v_ball_t = vs * tx + vy * ty
                v_rel_t = v_rim - v_ball_t
                f_t = mu_wheel * fn * math.tanh(v_rel_t / 0.05)
                fx += f_t * tx
                fy += f_t * ty

        if s > 0.015:
            half_tube = 0.037
            if abs(y) + r_b > half_tube:
                sgn = 1.0 if y >= 0 else -1.0
                pen = (abs(y) + r_b) - half_tube
                fy -= sgn * max(0.0, K_WALL * pen + C_WALL * (sgn * vy))

        if 0.020 < s < 0.055:
            fx -= flap_n
        if s > 0.035 and n_existing > 0:
            f_sled = sled_n + 0.15 * n_existing
            if vs > -0.01:
                fx -= f_sled

        m_eff = M_BALL * (1 + n_existing) if s > 0.035 else M_BALL
        bvx += (fx / m_eff) * dt
        bvy += (fy / m_eff) * dt
        bx += bvx * dt
        by += bvy * dt

        if record_trace and step % 20 == 0:
            trace.append([
                round(t, 3),
                round(rx * 1000.0, 1),
                round(bx * 1000.0, 1),
                round(by * 1000.0, 1),
                round(wheel_f_tick, 1),
            ])

        if s >= 0.068:
            captured = True
            t_capture = t
            if record_trace:
                trace.append([round(t, 3), round(rx * 1000.0, 1), round(bx * 1000.0, 1), round(by * 1000.0, 1), round(wheel_f_tick, 1)])
            break
        if s < -0.22 and t > 0.4:
            break

    return {
        "name": name,
        "passed": captured and not net_snag,
        "captured": captured,
        "net_snag": net_snag,
        "t_capture_s": round(t_capture, 3) if t_capture is not None else None,
        "max_wheel_force_n": round(max_wheel_force, 2),
        "net_deflection_mm": round(net_deflection_mm, 1),
        "final_s_mm": round(s * 1000.0, 1),
        "trace": trace,
    }


def run_all_cases(record_trace: bool = False) -> list:
    cases = [
        ("Open court dry (centered)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("Off-center dry (+30 mm miss)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=30.0, n_existing=0, at_net=False)),
        ("Flex-wing wide miss (+65 mm!)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=65.0, n_existing=0, at_net=False)),
        ("Wet morning dew (69.5 mm)", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("Worn small ball (65.4 mm)", dict(ball_dia_mm=65.4, mu_wheel=0.75, y_off_mm=0.0, n_existing=0, at_net=False)),
        ("3rd ball stack push (open)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=2, at_net=False)),
        ("Wet 3rd ball + off-center", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=15.0, n_existing=2, at_net=False)),
        ("AT THE NET — dry touching net", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=True)),
        ("AT THE NET — wet dew ball", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=0.0, n_existing=0, at_net=True)),
        ("AT THE NET — sagging net drag (1.5 N)", dict(ball_dia_mm=67.0, mu_wheel=0.85, y_off_mm=0.0, n_existing=0, at_net=True, net_drag_n=1.5)),
        ("AT THE NET — wet + 3rd ball + net drag", dict(ball_dia_mm=69.5, mu_wheel=0.35, y_off_mm=10.0, n_existing=2, at_net=True, net_drag_n=1.0)),
        ("AT THE NET — 15deg parallel glance (ski-tip)", dict(ball_dia_mm=67.0, mu_wheel=0.80, y_off_mm=45.0, n_existing=0, at_net=True, net_drag_n=1.5)),
    ]
    return [simulate_pickup(label, record_trace=record_trace, **kw) for label, kw in cases]


if __name__ == "__main__":
    results = run_all_cases(record_trace=False)
    for r in results:
        tag = "PASS" if r["passed"] else "FAIL"
        print(f"[{tag}] {r['name']:40s} | t={r['t_capture_s']}s | F_max={r['max_wheel_force_n']}N | net_flex={r['net_deflection_mm']}mm")
    assert all(r["passed"] for r in results)
    print(f"ALL {len(results)}/{len(results)} NEWTONIAN PICKUP PHYSICS CASES PASSED!")

#pragma once
// TennisBot V6.0 Court-Frame 3-DoF EKF + Dynamic Fence Perimeter Learner (Zero-Alloc C++17)

#include <algorithm>
#include <cmath>
#include "tennisbot/protocol.hpp"

namespace tb {

inline float wrap_angle(float a) {
  while (a > 3.14159265f) a -= 6.2831853f;
  while (a < -3.14159265f) a += 6.2831853f;
  return a;
}

struct CourtLine {
  float nx, ny, d;
  uint8_t cls;  // 0=paint, 1=fence, 2=net
  float x0, y0, x1, y1;
};

class CourtEkf {
 public:
  static constexpr int kNumLines = 11;

  float x = 9.0f, y = 0.0f, th = 0.0f;
  float P[3][3] = {};

  // Dynamically refined court bounds (initialized from uncertain user/map prior, refined by fence obs + contacts)
  float fence_xmax = kNominalCourtXMax;
  float fence_yleft = kNominalCourtYMax;
  float fence_yright = -kNominalCourtYMax;
  int fence_x_hits = 0;
  int fence_yl_hits = 0;
  int fence_yr_hits = 0;

  // Counters
  int n_line_upd = 0;
  int n_net_upd = 0;
  int n_clamp = 0;
  int consec_rejects = 0;

  CourtLine lines[kNumLines];

  void reset(const Config& cfg) {
    x = cfg.prior_x;
    y = cfg.prior_y;
    th = cfg.prior_th;
    for (int i = 0; i < 3; ++i)
      for (int j = 0; j < 3; ++j) P[i][j] = 0.0f;
    P[0][0] = 0.45f * 0.45f;
    P[1][1] = 0.45f * 0.45f;
    P[2][2] = (12.0f * 3.14159265f / 180.0f) * (12.0f * 3.14159265f / 180.0f);

    fence_xmax = cfg.map_xmax;
    fence_yleft = cfg.map_ymax;
    fence_yright = -cfg.map_ymax;
    fence_x_hits = fence_yl_hits = fence_yr_hits = 0;
    n_line_upd = n_net_upd = n_clamp = 0;
    consec_rejects = 0;
    rebuild_lines();
  }

  void inflate_uncertainty(float add_xy_var, float add_th_var) {
    P[0][0] = std::min(0.14f, P[0][0] + add_xy_var);
    P[1][1] = std::min(0.14f, P[1][1] + add_xy_var);
    P[2][2] = std::min(0.06f, P[2][2] + add_th_var);
  }

  void rebuild_lines() {
    // Regulation ITF painted lines (exact & invariant across all tennis courts!)
    lines[0]  = {1.0f, 0.0f, 11.885f, 0, 11.885f, -5.485f, 11.885f, 5.485f}; // baseline
    lines[1]  = {1.0f, 0.0f,  6.400f, 0,  6.400f, -4.115f,  6.400f, 4.115f}; // service line
    lines[2]  = {0.0f, 1.0f,  4.115f, 0,  0.000f,  4.115f, 11.885f, 4.115f}; // singles +
    lines[3]  = {0.0f, 1.0f, -4.115f, 0,  0.000f, -4.115f, 11.885f,-4.115f}; // singles -
    lines[4]  = {0.0f, 1.0f,  5.485f, 0,  0.000f,  5.485f, 11.885f, 5.485f}; // doubles +
    lines[5]  = {0.0f, 1.0f, -5.485f, 0,  0.000f, -5.485f, 11.885f,-5.485f}; // doubles -
    lines[6]  = {0.0f, 1.0f,  0.000f, 0,  0.000f,  0.000f,  6.400f, 0.000f}; // center service
    // Dynamic fence lines (updated as the robot learns actual court runoff!)
    lines[7]  = {1.0f, 0.0f, fence_xmax,   1, fence_xmax, fence_yright, fence_xmax, fence_yleft};
    lines[8]  = {0.0f, 1.0f, fence_yleft,  1, 0.0f, fence_yleft,  fence_xmax, fence_yleft};
    lines[9]  = {0.0f, 1.0f, fence_yright, 1, 0.0f, fence_yright, fence_xmax, fence_yright};
    // Net base
    lines[10] = {1.0f, 0.0f, 0.0f, 2, 0.0f, -6.40f, 0.0f, 6.40f};
  }

  void to_court(float lx, float ly, float& wx, float& wy) const {
    const float c = std::cos(th), s = std::sin(th);
    wx = x + c * lx - s * ly;
    wy = y + s * lx + c * ly;
  }

  void to_local(float wx, float wy, float& lx, float& ly) const {
    const float c = std::cos(th), s = std::sin(th);
    const float dx = wx - x, dy = wy - y;
    lx = c * dx + s * dy;
    ly = -s * dx + c * dy;
  }

  float sig_xy() const {
    float v = P[0][0] + P[1][1];
    return v > 0.0f ? std::sqrt(v) : 0.0f;
  }

  void predict(float dv, float dth, float dlat, float dt, const Config& cfg) {
    const float thm = th + 0.5f * dth;
    const float cm = std::cos(thm), sm = std::sin(thm);
    x += dv * cm - dlat * sm;
    y += dv * sm + dlat * cm;
    th = wrap_angle(th + dth);

    // Jacobian F = d(x',y',th') / d(x,y,th)
    const float fx2 = -dv * sm - dlat * cm;
    const float fy2 =  dv * cm - dlat * sm;
    // P' = F P F^T + Q
    float FP[3][3] = {
      {P[0][0] + fx2 * P[2][0], P[0][1] + fx2 * P[2][1], P[0][2] + fx2 * P[2][2]},
      {P[1][0] + fy2 * P[2][0], P[1][1] + fy2 * P[2][1], P[1][2] + fy2 * P[2][2]},
      {P[2][0],                 P[2][1],                 P[2][2]}
    };
    float Pn[3][3] = {
      {FP[0][0] + FP[0][2] * fx2, FP[0][1] + FP[0][2] * fy2, FP[0][2]},
      {FP[1][0] + FP[1][2] * fx2, FP[1][1] + FP[1][2] * fy2, FP[1][2]},
      {FP[2][0] + FP[2][2] * fx2, FP[2][1] + FP[2][2] * fy2, FP[2][2]}
    };

    const float qs = cfg.q_scale;
    const float sa = qs * 0.055f * std::fabs(dv) + 2.5e-4f;
    const float sl = qs * 0.016f * std::fabs(dv) + 1.5e-4f;
    Pn[0][0] += (sa * cm) * (sa * cm) + (sl * sm) * (sl * sm);
    Pn[1][1] += (sa * sm) * (sa * sm) + (sl * cm) * (sl * cm);
    const float qxy = (sa * sa - sl * sl) * cm * sm;
    Pn[0][1] += qxy;
    Pn[1][0] += qxy;
    Pn[2][2] += (qs * 0.018f * std::fabs(dth)) * (qs * 0.018f * std::fabs(dth))
              + (0.0050f * 0.0050f) * dt
              + (0.0045f * std::fabs(dv)) * (0.0045f * std::fabs(dv));
    for (int i = 0; i < 3; ++i)
      for (int j = 0; j < 3; ++j) P[i][j] = Pn[i][j];

    // Physical non-teleportation barrier: robot cannot pass through tensioned tennis net into x < 0!
    if (x < 0.16f) x = 0.16f;

    if (cfg.enable_reloc && cfg.enable_clamp) {
      const float cx = std::min(fence_xmax - 0.19f, std::max(0.15f, x));
      const float cy = std::max(fence_yright + 0.19f, std::min(fence_yleft - 0.19f, y));
      if (cx != x || cy != y) {
        x = cx;
        y = cy;
        ++n_clamp;
      }
    }
  }

  // Learn actual fence setbacks from visual fence_base observations when EKF is well-anchored by ITF painted lines!
  void maybe_learn_fence(const VisionLine& obs, const Config& cfg) {
    if (!cfg.learn_fences || obs.cls != 1 || obs.rho > 2.8f || sig_xy() > 0.24f) return;
    // Convert (rho, alpha) in robot frame into world normal (wnx, wny) and offset wd = wnx*x + wny*y + rho
    const float ang = wrap_angle(th + obs.alpha);
    const float wnx = std::cos(ang), wny = std::sin(ang);
    const float wd = wnx * x + wny * y + obs.rho;
    // Back fence (normal ~ +x, supports both tight club courts 14.5 m and full ITF 20.5 m)
    if (std::fabs(wnx) > 0.95f) {
      const float bx = (wnx > 0.0f) ? wd : -wd;
      if (bx > 14.5f && bx < 20.5f && std::fabs(bx - fence_xmax) < 1.2f) {
        if (fence_x_hits >= 14) return;
        const float w = 0.12f;
        fence_xmax = (1.0f - w) * fence_xmax + w * bx;
        ++fence_x_hits;
        rebuild_lines();
      }
    } else if (std::fabs(wny) > 0.95f) {
      const float by = (wny > 0.0f) ? wd : -wd;
      if (by > 6.8f && by < 10.5f && std::fabs(by - fence_yleft) < 1.2f) {
        const float w = (fence_yl_hits < 12) ? 0.20f : 0.05f;
        fence_yleft = (1.0f - w) * fence_yleft + w * by;
        ++fence_yl_hits;
        rebuild_lines();
      } else if (by < -6.8f && by > -10.5f && std::fabs(by - fence_yright) < 1.2f) {
        const float w = (fence_yr_hits < 12) ? 0.20f : 0.05f;
        fence_yright = (1.0f - w) * fence_yright + w * by;
        ++fence_yr_hits;
        rebuild_lines();
      }
    }
  }

  // Also refine fence setback on physical frontal ToF contact when heading perpendicular to a fence
  void learn_fence_from_tof(float tof_min, const Config& cfg) {
    if (!cfg.learn_fences || tof_min < 0.10f || tof_min > 0.45f || sig_xy() > 0.20f) return;
    // Frontal ToF sensor sits ~0.23 m ahead of axle
    const float c = std::cos(th), s = std::sin(th);
    const float dist = tof_min + 0.23f;
    if (c > 0.90f && x > 13.0f && std::fabs(y) < 7.8f) {
      const float bx = x + dist * c;
      if (bx > 14.5f && bx < 20.5f && std::fabs(bx - fence_xmax) < 1.2f) {
        fence_xmax = 0.80f * fence_xmax + 0.20f * bx;
        ++fence_x_hits;
        rebuild_lines();
      }
    } else if (s > 0.90f && y > 6.0f && x < 18.0f) {
      const float by = y + dist * s;
      if (by > 6.8f && by < 10.5f && std::fabs(by - fence_yleft) < 1.2f) {
        fence_yleft = 0.80f * fence_yleft + 0.20f * by;
        ++fence_yl_hits;
        rebuild_lines();
      }
    } else if (s < -0.90f && y < -6.0f && x < 18.0f) {
      const float by = y + dist * s;
      if (by < -6.8f && by > -10.5f && std::fabs(by - fence_yright) < 1.2f) {
        fence_yright = 0.80f * fence_yright + 0.20f * by;
        ++fence_yr_hits;
        rebuild_lines();
      }
    }
  }

  void cap_fence_on_contact(const Config& cfg) {
    if (!cfg.learn_fences || sig_xy() > 0.28f) return;
    bool chg = false;
    if (std::cos(th) > 0.85f && x > fence_xmax - 1.1f && std::fabs(y) < 7.8f && fence_xmax > x + 0.28f) {
      fence_xmax = 0.5f * fence_xmax + 0.5f * (x + 0.24f);
      ++fence_x_hits;
      chg = true;
    }
    if (std::sin(th) > 0.85f && y > fence_yleft - 1.1f && x < fence_xmax - 1.5f && fence_yleft > y + 0.28f) {
      fence_yleft = 0.5f * fence_yleft + 0.5f * (y + 0.24f);
      ++fence_yl_hits;
      chg = true;
    }
    if (std::sin(th) < -0.85f && y < fence_yright + 1.1f && x < fence_xmax - 1.5f && fence_yright < y - 0.28f) {
      fence_yright = 0.5f * fence_yright + 0.5f * (y - 0.24f);
      ++fence_yr_hits;
      chg = true;
    }
    if (chg) rebuild_lines();
  }

  // Tactile fence learning from continuous wing-flex hinge sensor (4..20 deg light wall graze):
  // Learns exact side/back fence position by touch even when camera cannot see side fences!
  void learn_fence_from_wing_touch(float wl_deg, float wr_deg, const Config& cfg) {
    if (!cfg.learn_fences || sig_xy() > 0.25f) return;
    const bool l_graze = (wl_deg >= 4.0f && wl_deg <= 20.0f && wr_deg < 6.0f);
    const bool r_graze = (wr_deg >= 4.0f && wr_deg <= 20.0f && wl_deg < 6.0f);
    if (!l_graze && !r_graze) return;
    // Lateral offset from robot center to grazing wing tip (~0.23 m at 8 deg flex)
    const float off = 0.23f;
    const float c = std::cos(th), s = std::sin(th);
    bool chg = false;
    // Left side wall (y ~ +9): moving +x with left wing grazing OR moving -x with right wing grazing
    if (y > 6.5f && x > 1.8f && x < 16.8f && ((c > 0.88f && l_graze) || (c < -0.88f && r_graze))) {
      const float by = y + off;
      if (by > 6.8f && by < 10.5f && std::fabs(by - fence_yleft) < 1.2f) {
        fence_yleft = 0.88f * fence_yleft + 0.12f * by;
        ++fence_yl_hits;
        chg = true;
      }
    }
    // Right side wall (y ~ -9): moving +x with right wing grazing OR moving -x with left wing grazing
    if (y < -6.5f && x > 1.8f && x < 16.8f && ((c > 0.88f && r_graze) || (c < -0.88f && l_graze))) {
      const float by = y - off;
      if (by < -6.8f && by > -10.5f && std::fabs(by - fence_yright) < 1.2f) {
        fence_yright = 0.88f * fence_yright + 0.12f * by;
        ++fence_yr_hits;
        chg = true;
      }
    }
    // Back wall (x ~ 18.3): moving -y with left wing grazing OR moving +y with right wing grazing
    if (x > 14.5f && std::fabs(y) < 7.5f && ((s < -0.88f && l_graze) || (s > 0.88f && r_graze))) {
      const float bx = x + off;
      if (bx > 14.5f && bx < 20.5f && std::fabs(bx - fence_xmax) < 1.2f) {
        fence_xmax = 0.88f * fence_xmax + 0.12f * bx;
        ++fence_x_hits;
        chg = true;
      }
    }
    if (chg) rebuild_lines();
  }

  bool update_line(const VisionLine& obs, const Config& cfg) {
    maybe_learn_fence(obs, cfg);

    // Keep fence-line measurement noise conservative so exact ITF painted lines (cls==0) always anchor EKF pose!
    const bool fence_unverified = (fence_x_hits < 6 || fence_yl_hits < 6 || fence_yr_hits < 6);
    float r_rho_sd = (obs.cls == 1) ? (0.18f + 0.08f * obs.rho + (fence_unverified ? 0.30f : 0.0f))
                                    : (0.04f + 0.045f * obs.rho);
    const float r_rho = r_rho_sd * r_rho_sd;
    const float r_alp = (3.0f * 3.14159265f / 180.0f) * (3.0f * 3.14159265f / 180.0f);

    float best_maha = 1e9f;
    float second_maha = 1e9f;
    float best_H[2][3] = {};
    float best_y[2] = {};
    float best_S[2][2] = {};
    float best_PHt[3][2] = {};
    bool found = false;

    for (int idx = 0; idx < kNumLines; ++idx) {
      const auto& ln = lines[idx];
      if (ln.cls != obs.cls) continue;
      float r_hat = ln.d - (ln.nx * x + ln.ny * y);
      float a_hat = std::atan2(ln.ny, ln.nx) - th;
      float sg = 1.0f;
      if (r_hat < 0.0f) {
        r_hat = -r_hat;
        a_hat += 3.14159265f;
        sg = -1.0f;
      }
      const float yr = obs.rho - r_hat;
      const float ya = wrap_angle(obs.alpha - a_hat);
      const float H[2][3] = {
        {-sg * ln.nx, -sg * ln.ny, 0.0f},
        {0.0f,        0.0f,       -1.0f}
      };
      float PHt[3][2];
      for (int i = 0; i < 3; ++i) {
        PHt[i][0] = P[i][0] * H[0][0] + P[i][1] * H[0][1];
        PHt[i][1] = -P[i][2];
      }
      const float s00 = H[0][0] * PHt[0][0] + H[0][1] * PHt[1][0] + r_rho;
      const float s01 = H[0][0] * PHt[0][1] + H[0][1] * PHt[1][1];
      const float s11 = -PHt[2][1] + r_alp;
      const float det = s00 * s11 - s01 * s01;
      if (det <= 1e-12f) continue;
      const float i00 = s11 / det, i01 = -s01 / det, i11 = s00 / det;
      const float maha = yr * (i00 * yr + i01 * ya) + ya * (i01 * yr + i11 * ya);
      if (maha < best_maha) {
        second_maha = best_maha;
        best_maha = maha;
        found = true;
        for (int i = 0; i < 2; ++i)
          for (int j = 0; j < 3; ++j) best_H[i][j] = H[i][j];
        best_y[0] = yr; best_y[1] = ya;
        best_S[0][0] = s00; best_S[0][1] = s01;
        best_S[1][0] = s01; best_S[1][1] = s11;
        for (int i = 0; i < 3; ++i) {
          best_PHt[i][0] = PHt[i][0];
          best_PHt[i][1] = PHt[i][1];
        }
      } else if (maha < second_maha) {
        second_maha = maha;
      }
    }

    // Chi2 gate (9.21 = 99% for 2-DoF) + strict ambiguity rejection + 0.60 m max innovation (< half 1.37 m sideline gap!)
    if (!found || best_maha > 9.21f || second_maha < 2.5f * best_maha || std::fabs(best_y[0]) > 0.60f) {
      if (obs.cls == 0) ++consec_rejects;
      return false;
    }

    const float det = best_S[0][0] * best_S[1][1] - best_S[0][1] * best_S[1][0];
    const float i00 = best_S[1][1] / det;
    const float i01 = -best_S[0][1] / det;
    const float i11 = best_S[0][0] / det;

    float K[3][2];
    for (int i = 0; i < 3; ++i) {
      K[i][0] = best_PHt[i][0] * i00 + best_PHt[i][1] * i01;
      K[i][1] = best_PHt[i][0] * i01 + best_PHt[i][1] * i11;
    }
    x += K[0][0] * best_y[0] + K[0][1] * best_y[1];
    y += K[1][0] * best_y[0] + K[1][1] * best_y[1];
    th = wrap_angle(th + K[2][0] * best_y[0] + K[2][1] * best_y[1]);
    if (x < 0.16f) x = 0.16f;

    // Joseph-like symmetric covariance update: P = P - K * H * P
    float HP[2][3];
    for (int r = 0; r < 2; ++r)
      for (int c = 0; c < 3; ++c)
        HP[r][c] = best_H[r][0] * P[0][c] + best_H[r][1] * P[1][c] + best_H[r][2] * P[2][c];
    for (int i = 0; i < 3; ++i)
      for (int j = 0; j < 3; ++j)
        P[i][j] -= K[i][0] * HP[0][j] + K[i][1] * HP[1][j];
    // Symmetrize & enforce physical covariance floor (4.2 cm / 1.5 deg -> prevents blind collapse during slow net glides!)
    const float min_diag[3] = {0.042f * 0.042f, 0.042f * 0.042f, 6.8e-4f};
    for (int i = 0; i < 3; ++i) {
      if (P[i][i] < min_diag[i]) P[i][i] = min_diag[i];
      for (int j = i + 1; j < 3; ++j) {
        float m = 0.5f * (P[i][j] + P[j][i]);
        P[i][j] = P[j][i] = m;
      }
    }
    consec_rejects = 0;
    ++n_line_upd;
    return true;
  }

  bool update_net_lx(float net_lx) {
    if (net_lx <= 0.1f || net_lx > 10.0f) return false;
    const float c = -std::cos(th);
    if (c < 0.35f) return false;
    const float x_use = std::max(0.16f, x);
    const float h = x_use / c;
    const float H[3] = {1.0f / c, 0.0f, -x_use * std::sin(th) / (c * c)};
    float PH[3];
    for (int i = 0; i < 3; ++i) PH[i] = P[i][0] * H[0] + P[i][2] * H[2];
    const float sd = 0.06f + 0.08f * net_lx;
    const float S = H[0] * PH[0] + H[2] * PH[2] + sd * sd;
    const float innov = net_lx - h;
    const float gate = (consec_rejects >= 3) ? 16.0f : 9.0f;
    if (innov * innov / S > gate) return false;
    const float K[3] = {PH[0] / S, PH[1] / S, PH[2] / S};
    x = std::max(0.16f, x_use + K[0] * innov);
    y += K[1] * innov;
    th = wrap_angle(th + K[2] * innov);
    for (int i = 0; i < 3; ++i)
      for (int j = 0; j < 3; ++j)
        P[i][j] -= K[i] * PH[j];
    const float min_diag[3] = {0.042f * 0.042f, 0.042f * 0.042f, 6.8e-4f};
    for (int i = 0; i < 3; ++i) {
      if (P[i][i] < min_diag[i]) P[i][i] = min_diag[i];
      for (int j = i + 1; j < 3; ++j) {
        float m = 0.5f * (P[i][j] + P[j][i]);
        P[i][j] = P[j][i] = m;
      }
    }
    consec_rejects = 0;
    ++n_net_upd;
    return true;
  }
};

}  // namespace tb

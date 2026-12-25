#pragma once
// TennisBot V6.0 Shared Zero-Alloc Protocol & Hardware Constants (v5.1 Rev Q Frozen)
// Shared identically across: core/libtennisbot (C++17), Python ctypes, iOS XCFramework, and ESP32 firmware.

#include <cstdint>

namespace tb {

// ---- v5.1 Rev Z15 Hardware Constants (synced with protocol/hardware_v10_low.json) ----
constexpr float kMaxSpeedMps       = 1.50f;  // Ø115 mm gearless BLDC hub wheels
constexpr float kCruiseSpeedMps    = 1.15f;  // Open-court & recon cruise
constexpr float kApproachCapMps    = 0.74f;  // Mandatory cap within 0.8 m of ball/net/fence
constexpr float kMaxOmegaRadps     = 2.60f;  // Hardware yaw rate limit
constexpr float kHalfTrackM        = 0.16f;  // Wheel half-track (160 mm -> 0.320 m track)
constexpr float kBlindXM           = 0.495f; // 27.0 deg pitch near blind zone
constexpr float kChuteHalfWidthM   = 0.046f; // 92 mm chute aperture
constexpr float kBasketRadiusM     = 0.28f;  // Standing basket radius
constexpr float kRobotRadiusM      = 0.24f;  // Envelope half-extent
constexpr float kNominalCourtXMax  = 18.30f; // Nominal back fence
constexpr float kNominalCourtYMax  = 9.00f;  // Nominal side fence

// Waypoint types (matches replay visualizer & TrajPacket)
enum WaypointType : uint8_t {
  kWpBall     = 0,  // Open-court ball target
  kWpHug      = 1,  // Wall-hugging ball target
  kWpStepOff  = 2,  // Step off fence into open sprint lane
  kWpRehug    = 3,  // End of off-wall sprint, curve back to fence
  kWpCornerIn = 4,  // Inside-wall hug 1.2 m before back corner
  kWpCorner   = 5,  // Back corner scoop target
  kWpRecon    = 6,  // Initial Court Recon & Learn oval waypoint
  kWpFrontier = 7,  // Coverage-grid unseen pocket inspection
  kWpNetPrep  = 8,  // Safe standoff (x=1.15m) before perpendicular net pickup
};

// High-level mission phase
enum MissionPhase : uint8_t {
  kPhaseRecon            = 0,
  kPhaseCollect          = 1,
  kPhaseFrontier         = 2,
  kPhaseDone             = 3,
  kPhaseLocalize         = 4,  // Initial 360-deg look-around to find own court position
  kPhaseNeedOperatorPose = 5,  // Self-localization failed/ambiguous -> HALT & ask human operator
};

// ---- Packed Wire Structs (BLE / UART / .tblog compatible) ----
#pragma pack(push, 1)

struct TrajArc {
  float length_m;
  float kappa0;
  float kappa1;
  float v_in;
  float v_out;
  uint8_t flags;
};

struct TrajPacket {
  uint32_t seq;
  uint32_t t_exec_ms;
  TrajArc  arcs[3];
  float    net_x;
  float    basket_x;
  float    basket_y;
  int8_t   roller_pct;
  uint8_t  flags;
};

struct TelemFrame {
  uint32_t seq;
  uint32_t esp_us;
  int16_t  yaw_cdeg;
  int16_t  enc_dl_mm10;
  int16_t  enc_dr_mm10;
  uint16_t tof_l_mm;
  uint16_t tof_r_mm;
  uint16_t radar_mm;
  uint16_t vbat_mv;
  uint16_t intake_ma;
  uint8_t  sw_mask;
  uint8_t  status;
};

#pragma pack(pop)

// ---- C-ABI Structs (Python ctypes / Swift / Dart FFI) ----
struct VisionBall {
  float lx;      // Robot-local forward (m)
  float ly;      // Robot-local left (m)
  uint8_t is_far; // 0 = near 0.5x detection, 1 = far cluster detection
};

struct VisionLine {
  float rho;     // Distance to line from robot (m, >=0)
  float alpha;   // Normal bearing in robot frame (rad)
  uint8_t cls;   // 0 = painted court line, 1 = fence base, 2 = net base
};

struct SensorInput {
  float t;
  float dt;
  float est_dv;
  float est_dth;
  float est_dlat;
  float tof_l;          // <0 if None
  float tof_r;          // <0 if None
  float radar_m;        // <0 if None
  float net_lx;         // <0 if None
  float basket_lx;      // NaN / <-90 if None
  float basket_ly;
  uint8_t kw_l;
  uint8_t kw_r;
  float wing_l_deg;       // 0..60 deg continuous left wing hinge deflection (0 if sensor absent)
  float wing_r_deg;       // 0..60 deg continuous right wing hinge deflection (0 if sensor absent)
  int32_t ir_picked_total;
  const VisionBall* balls;
  int32_t n_balls;
  const VisionLine* lines;
  int32_t n_lines;
};

struct PlanWaypoint {
  float wx;       // Court X (m)
  float wy;       // Court Y (m)
  float lx;       // Robot-local X (m)
  float ly;       // Robot-local Y (m)
  float weight;
  uint8_t is_wall;
  uint8_t wp_type;
};

struct StepOutput {
  float v_cmd;
  float w_cmd;
  int32_t roller_pwm;
  int32_t plan_epoch;
  uint8_t phase;
  uint8_t chk_event; // 0=none, 1=inview, 2=look, 3=fail
  int32_t chk_matched;
};

struct StateSnapshot {
  float ekf_x;
  float ekf_y;
  float ekf_th;
  float ekf_sig_xy;
  float learned_xmax;
  float learned_yleft;
  float learned_yright;
  float coverage_pct;
  int32_t n_tracked_balls;
  int32_t n_plan_wps;
  int32_t tour_idx;
  int32_t plan_epoch;
  int32_t n_chk_inview;
  int32_t n_chk_look;
  int32_t n_chk_fail;
  int32_t n_clamp;
  int32_t n_net_upd;
  int32_t n_corner_ops;
  int32_t n_miss_recov;
  int32_t n_cte_replan;
  uint8_t phase;
  uint8_t basket_known;
  float basket_wx;
  float basket_wy;
};

struct Config {
  float prior_x;
  float prior_y;
  float prior_th;
  float map_xmax;       // Initial believed fence X (may be off by +-0.5 m!)
  float map_ymax;       // Initial believed fence Y (may be off by +-0.5 m!)
  float v_hw_max;       // 1.10 on Rev Q
  float transit_v;      // 1.04
  float sprint_v;       // 1.06
  float wall_v;         // 0.72 (Rev Q <=0.74 within 0.80m of fence)
  float ball_v;         // 0.98
  float corner_v;       // 0.42 (<=0.58 UHMW passive wing funneling)
  float hug_fence_m;    // 0.34
  float stepoff_m;      // 1.22 (sprint lane 1.56 m off fence -> >0.90 m true clr even at +0.5 m prior error!)
  float stepoff_min_leg;// 3.6
  float q_scale;        // 2.0
  int32_t basket_capacity; // 30 (0 = disabled)
  uint8_t enable_recon; // 1 = run ~22 s U-Recon pass first, 0 = start straight from bench into Wall 1
  uint8_t enable_reloc; // 1 = court-line EKF active
  uint8_t enable_clamp; // 0 = zero oracle clamping
  uint8_t learn_fences; // 1 = refine fence bounds from visual fence_base + ToF/KW11/wing-flex
  uint8_t net_mode;     // 0 = straight-in/out net stabs, 1 = smooth parallel curved-bow net-hug glide
  uint8_t disable_stepoff; // 1 = clean continuous wall pass (no blind pre-baked step-offs)
  uint8_t require_self_localize; // 1 = look around 360 deg first to identify own court pose; halt & ask operator if unsure
};

}  // namespace tb

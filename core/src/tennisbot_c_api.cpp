// TennisBot V7.3b C-ABI Entrypoint (Python ctypes / iOS Swift XCFramework / Dart FFI)
#include <cstdlib>
#include "tennisbot/traj_exec.hpp"

#if defined(__GNUC__) || defined(__clang__)
#define TB_EXPORT __attribute__((visibility("default"), used))
#else
#define TB_EXPORT
#endif

extern "C" {

TB_EXPORT void* tb_alloc(int32_t bytes) {
  return (bytes > 0) ? std::calloc(1, static_cast<size_t>(bytes)) : nullptr;
}

TB_EXPORT void tb_free(void* ptr) {
  std::free(ptr);
}

TB_EXPORT void* tb_create() {
  return new tb::V60Brain();
}

TB_EXPORT void tb_destroy(void* handle) {
  delete static_cast<tb::V60Brain*>(handle);
}

TB_EXPORT void tb_default_config(tb::Config* cfg) {
  if (!cfg) return;
  cfg->prior_x = 1.85f;
  cfg->prior_y = 7.85f;
  cfg->prior_th = 0.0f;
  cfg->map_xmax = tb::kNominalCourtXMax;
  cfg->map_ymax = tb::kNominalCourtYMax;
  cfg->v_hw_max = tb::kMaxSpeedMps;
  cfg->transit_v = 1.04f;
  cfg->sprint_v = 1.06f;
  cfg->wall_v = 0.72f;
  cfg->ball_v = 0.98f;
  cfg->corner_v = 0.42f;
  cfg->hug_fence_m = 0.34f;
  cfg->stepoff_m = 1.28f;
  cfg->stepoff_min_leg = 3.6f;
  cfg->q_scale = 2.0f;
  cfg->basket_capacity = 30;
  cfg->enable_recon = 0;
  cfg->enable_reloc = 1;
  cfg->enable_clamp = 0;
  cfg->learn_fences = 1;
  cfg->net_mode = 1;
  cfg->disable_stepoff = 1;
  cfg->require_self_localize = 1;
}

TB_EXPORT void tb_reset(void* handle, const tb::Config* cfg) {
  if (!handle || !cfg) return;
  static_cast<tb::V60Brain*>(handle)->reset(*cfg);
}

TB_EXPORT void tb_set_operator_pose(void* handle, float x, float y, float th) {
  if (!handle) return;
  static_cast<tb::V60Brain*>(handle)->set_operator_pose(x, y, th);
}

TB_EXPORT tb::StepOutput tb_step(void* handle, const tb::SensorInput* in) {
  if (!handle || !in) return tb::StepOutput{};
  return static_cast<tb::V60Brain*>(handle)->step(*in);
}

TB_EXPORT int32_t tb_get_plan(void* handle, tb::PlanWaypoint* out_buf, int32_t max_wps) {
  if (!handle || !out_buf || max_wps <= 0) return 0;
  const auto* brain = static_cast<const tb::V60Brain*>(handle);
  const int32_t n = std::min<int32_t>(brain->planner.n_plan, max_wps);
  for (int32_t i = 0; i < n; ++i) out_buf[i] = brain->planner.plan[i];
  return n;
}

TB_EXPORT tb::StateSnapshot tb_get_state(void* handle, float t) {
  if (!handle) return tb::StateSnapshot{};
  return static_cast<const tb::V60Brain*>(handle)->snapshot(t);
}

}  // extern "C"

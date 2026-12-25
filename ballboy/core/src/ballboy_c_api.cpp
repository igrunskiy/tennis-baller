// OP-COURT POCKET (BallBoy Mini) C-ABI Entrypoint (Python ctypes / Swift / Dart FFI)
#include <cstddef>
#include <cstdlib>
#include "ballboy/ballboy_brain.hpp"

#if defined(__GNUC__) || defined(__clang__)
#define BB_EXPORT __attribute__((visibility("default"), used))
#else
#define BB_EXPORT
#endif

extern "C" {

BB_EXPORT void bb_abi_sizes(size_t* cfg_sz, size_t* in_sz, size_t* out_sz) {
  if (cfg_sz) *cfg_sz = sizeof(ballboy::BallBoyConfig);
  if (in_sz) *in_sz = sizeof(ballboy::BallBoyInput);
  if (out_sz) *out_sz = sizeof(ballboy::BallBoyOutput);
}

BB_EXPORT void* bb_create() { return new ballboy::BallBoyBrain(); }

BB_EXPORT void bb_destroy(void* handle) {
  delete static_cast<ballboy::BallBoyBrain*>(handle);
}

BB_EXPORT void bb_default_config(ballboy::BallBoyConfig* cfg) {
  ballboy::default_config(cfg);
}

BB_EXPORT void bb_reset(void* handle, const ballboy::BallBoyConfig* cfg) {
  if (!handle || !cfg) return;
  static_cast<ballboy::BallBoyBrain*>(handle)->reset(*cfg);
}

BB_EXPORT void bb_set_park_pose(void* handle, float x, float y, float th) {
  if (!handle) return;
  static_cast<ballboy::BallBoyBrain*>(handle)->set_park_pose(x, y, th);
}

BB_EXPORT ballboy::BallBoyOutput bb_step(void* handle, const ballboy::BallBoyInput* in) {
  if (!handle || !in) return ballboy::BallBoyOutput{};
  return static_cast<ballboy::BallBoyBrain*>(handle)->step(*in);
}

BB_EXPORT ballboy::BallBoyStateSnapshot bb_get_state(void* handle, uint8_t ball_count) {
  if (!handle) return ballboy::BallBoyStateSnapshot{};
  return static_cast<const ballboy::BallBoyBrain*>(handle)->snapshot(ball_count);
}

}  // extern "C"

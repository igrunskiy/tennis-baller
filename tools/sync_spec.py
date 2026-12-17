#!/usr/bin/env python3
"""
Canonical spec sync & drift verifier for TennisBot.

Reads protocol/tennisbot_spec.json and:
  - Generates firmware/include/tennisbot_protocol.h (--generate)
  - Verifies Dart (protocol.dart), Swift (TennisBotBleManager.swift), and C++
    (tennisbot_protocol.h) all match the canonical UUIDs, device name, protocol
    version, watchdog timeout, and bitmasks (--check).
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SPEC_PATH = ROOT / "protocol" / "tennisbot_spec.json"
CPP_HEADER = ROOT / "firmware" / "include" / "tennisbot_protocol.h"
DART_PROTO = ROOT / "packages" / "tennisbot_core" / "lib" / "src" / "protocol.dart"
SWIFT_BLE = ROOT / "app_flutter" / "ios" / "Runner" / "TennisBotBleManager.swift"
WEB_BENCH = ROOT / "web_controller" / "index.html"


def render_cpp_header(spec: dict) -> str:
    ble = spec["ble"]
    cp = spec["camera_pose_default"]
    sf = spec["safety_and_fsm"]
    cf = ble["cmd_flags"]
    tsf = ble["telem_status_flags"]
    sw = ble["telem_switch_mask"]
    tof_cad = cp.get("front_tof_pose_cad_mm", [238.0, 58.0, 105.0])
    tof_yaw = cp.get("front_tof_yaw_deg", 6.0)
    return f"""#pragma once
// AUTO-GENERATED from protocol/tennisbot_spec.json by tools/sync_spec.py — DO NOT EDIT BY HAND.

#include <stdint.h>

namespace tennisbot {{

constexpr uint8_t kProtocolVersion = {spec["protocol_version"]};
constexpr const char* kDeviceName = "{spec["device_name"]}";

constexpr const char* kServiceUuid = "{ble["service_uuid"]}";
constexpr const char* kCmdUuid = "{ble["cmd_uuid"]}";
constexpr const char* kTelemUuid = "{ble["telem_uuid"]}";
constexpr const char* kProtoVerUuid = "{ble["proto_ver_uuid"]}";

constexpr uint32_t kWatchdogMs = {ble["esp32_watchdog_ms"]};
constexpr uint16_t kTelemPeriodMs = {round(1000 / ble["telem_hz"])};
constexpr uint16_t kConnIntervalMinUnits = {round(ble["preferred_conn_interval_ms"][0] / 1.25)}; // {ble["preferred_conn_interval_ms"][0]} ms
constexpr uint16_t kConnIntervalMaxUnits = {round(ble["preferred_conn_interval_ms"][1] / 1.25)}; // {ble["preferred_conn_interval_ms"][1]} ms

// CMD flags (byte 3)
constexpr uint8_t kCmdFlagEstopLatch = {cf["estop_latch"]};
constexpr uint8_t kCmdFlagResetEpoch = {cf["reset_epoch_bit"]};
constexpr uint8_t kCmdFlagAutoUnjamEn = {cf["auto_unjam_en"]};
constexpr uint8_t kCmdFlagEstopClear = {cf["estop_clear"]};

// TELEM switch_mask (byte 2)
constexpr uint8_t kSwLeftArm = {sw["left_arm"]};
constexpr uint8_t kSwRightArm = {sw["right_arm"]};
constexpr uint8_t kSwThroatIr = {sw["throat_ir"]};
constexpr uint8_t kSwBasketOrStandOpen = {sw["basket_or_stand_open"]};
constexpr uint8_t kSwRadarClose = {sw["radar_24ghz_close"]};
constexpr uint8_t kSwCurrentBump = {sw["current_sense_bump"]};

// TELEM status_flags (byte 4)
constexpr uint8_t kStatusEstopLatched = {tsf["estop_latched"]};
constexpr uint8_t kStatusWatchdogStop = {tsf["watchdog_stop"]};
constexpr uint8_t kStatusLowBattLatched = {tsf["low_batt_latched"]};
constexpr uint8_t kStatusChuteJam = {tsf["chute_jam"]};
constexpr uint8_t kStatusBasketFull = {tsf["basket_full"]};
constexpr uint8_t kStatusResetEpochAck = {tsf["reset_epoch_ack"]};
constexpr uint8_t kStatusIrFouled = {tsf["ir_fouled_by_leaf"]};
constexpr uint8_t kStatusSwQuarantined = {tsf["switch_quarantined"]};

// Battery & basket defaults (47k/10k divider -> linear ADC1 band, 1000 ms sag dwell)
constexpr uint16_t kBatteryCutoffMv = {sf["battery_cutoff_mv"]};
constexpr uint16_t kBatteryRecoverMv = {sf["battery_recover_mv"]};
constexpr uint32_t kBatterySagDwellMs = {sf["battery_sag_dwell_ms"]};
constexpr uint8_t kDefaultBasketCapacity = {sf["default_basket_capacity"]};

// V8.8 Zero-Blindspot CAD geometry ({cp["status"]})
// Front 2x VL53L1X ToF: X_cad = {int(round(tof_cad[0]))} mm, Y = +/-{int(round(tof_cad[1]))} mm, Z = {int(round(tof_cad[2]))} mm, forward +X, +/-{tof_yaw:.0f} deg yaw.
constexpr uint16_t kMountHeightMm = {round(cp["mount_height_m"] * 1000)};
constexpr uint16_t kIntakeForwardOffsetMm = {round(cp["intake_forward_offset_m"] * 1000)};
constexpr uint16_t kRampLipForwardOffsetMm = {round(cp["ramp_lip_forward_offset_m"] * 1000)};
constexpr uint16_t kFunnelHalfWidthMm = {round(cp["funnel_half_width_m"] * 1000)};
constexpr uint16_t kWallWiperHalfWidthMm = {round(cp["wall_wiper_half_width_m"] * 1000)};
constexpr int16_t kIntakeLateralOffsetMm = {round(cp["intake_lateral_offset_m"] * 1000)};

}} // namespace tennisbot
"""


def check_sync(spec: dict) -> list[str]:
    errors: list[str] = []
    ble = spec["ble"]

    expected_cpp = render_cpp_header(spec)
    if not CPP_HEADER.exists() or CPP_HEADER.read_text() != expected_cpp:
        errors.append(f"{CPP_HEADER.relative_to(ROOT)} is out of sync with protocol/tennisbot_spec.json (run tools/sync_spec.py --generate)")

    for path in (DART_PROTO, SWIFT_BLE, WEB_BENCH):
        txt = path.read_text()
        for key in ("service_uuid", "cmd_uuid", "telem_uuid", "proto_ver_uuid"):
            if ble[key] not in txt:
                errors.append(f"{path.relative_to(ROOT)} missing canonical {key}={ble[key]}")
        if spec["device_name"] not in txt:
            errors.append(f"{path.relative_to(ROOT)} missing canonical device_name={spec['device_name']}")

    # Verify tightened esp32_watchdog_ms & backwards-compatible 6-byte TELEM safety bits across targets
    wd_ms = ble["esp32_watchdog_ms"]
    sw = ble["telem_switch_mask"]
    tsf = ble["telem_status_flags"]
    dart_txt = DART_PROTO.read_text()
    swift_txt = SWIFT_BLE.read_text()
    web_txt = WEB_BENCH.read_text()
    if f"esp32WatchdogMs = {wd_ms}" not in dart_txt:
        errors.append(f"protocol.dart missing canonical esp32WatchdogMs = {wd_ms}")
    if f"esp32WatchdogMs = {wd_ms}" not in swift_txt:
        errors.append(f"TennisBotBleManager.swift missing canonical esp32WatchdogMs = {wd_ms}")
    if f"esp32WatchdogMs: {wd_ms}" not in web_txt:
        errors.append(f"web_controller/index.html missing canonical esp32WatchdogMs: {wd_ms}")
    for needle in (
        "swBasketOrStandOpen = 1 << 3",
        "swRadarClose = 1 << 4",
        "swCurrentBump = 1 << 5",
        "statusIrFouled = 1 << 6",
        "statusSwQuarantined = 1 << 7",
    ):
        if needle not in dart_txt:
            errors.append(f"protocol.dart missing canonical TELEM bit ({needle})")
    for needle in (
        f"swBasketOrStandOpen: UInt8 = {sw['basket_or_stand_open']}",
        f"swRadarClose: UInt8 = {sw['radar_24ghz_close']}",
        f"swCurrentBump: UInt8 = {sw['current_sense_bump']}",
        f"statusIrFouled: UInt8 = {tsf['ir_fouled_by_leaf']}",
        f"statusSwQuarantined: UInt8 = {tsf['switch_quarantined']}",
    ):
        if needle not in swift_txt:
            errors.append(f"TennisBotBleManager.swift missing canonical TELEM bit ({needle})")
    for needle in (
        f"SW_BASKET_OR_STAND_OPEN: {sw['basket_or_stand_open']}",
        f"SW_RADAR_CLOSE: {sw['radar_24ghz_close']}",
        f"SW_CURRENT_BUMP: {sw['current_sense_bump']}",
        f"STATUS_IR_FOULED: {tsf['ir_fouled_by_leaf']}",
        f"STATUS_SW_QUARANTINED: {tsf['switch_quarantined']}",
    ):
        if needle not in web_txt:
            errors.append(f"web_controller/index.html missing canonical TELEM bit ({needle})")

    # Verify V8.8 Zero-Blindspot camera pose & safety defaults in Dart core and Flutter settings
    cp = spec["camera_pose_default"]
    sf = spec["safety_and_fsm"]
    geo_txt = (ROOT / "packages/tennisbot_core/lib/src/geometry.dart").read_text()
    fsm_txt = (ROOT / "packages/tennisbot_core/lib/src/fsm.dart").read_text()
    set_txt = (ROOT / "app_flutter/lib/services/settings_store.dart").read_text()
    if "const CameraPose.v88(" not in geo_txt:
        errors.append("geometry.dart missing canonical CameraPose.v88() constructor")
    if "const CameraPose.v9ApexPeak(" not in geo_txt:
        errors.append("geometry.dart missing CameraPose.v9ApexPeak() constructor")
    for field, needle in [
        ("mount_height_m", f"this.mountHeightM = {cp['mount_height_m']}"),
        ("pitch_down_deg", f"this.nominalPitchDownDeg = {cp['pitch_down_deg']}"),
        ("intake_forward_offset_m", f"this.intakeForwardOffsetM = {cp['intake_forward_offset_m']}"),
        ("ramp_lip_forward_offset_m", f"this.rampLipForwardOffsetM = {cp['ramp_lip_forward_offset_m']}"),
        ("intake_lateral_offset_m", f"this.intakeLateralOffsetM = {cp['intake_lateral_offset_m']}"),
        ("funnel_half_width_m", f"this.funnelHalfWidthM = {cp['funnel_half_width_m']}"),
        ("wall_wiper_half_width_m", f"this.wallWiperHalfWidthM = {cp['wall_wiper_half_width_m']}"),
    ]:
        if needle not in geo_txt:
            errors.append(f"geometry.dart missing canonical V8.8 {field} ({needle})")
    if f"this.basketCapacity = {sf['default_basket_capacity']}" not in fsm_txt:
        errors.append(f"fsm.dart basketCapacity out of sync with {sf['default_basket_capacity']}")
    for field, needle in [
        ("driveMaxSpeedPct", f"this.driveMaxSpeedPct = {sf['drive_max_speed_pct']}"),
    ]:
        if needle not in set_txt:
            errors.append(f"settings_store.dart {field} out of sync ({needle})")
    if "this.hardwareProfile = HardwareProfile.v10Low," not in set_txt:
        errors.append("settings_store.dart must default to HardwareProfile.v10Low")
    if "CameraPose.v10Low(" not in set_txt:
        errors.append("settings_store.dart toCameraPose() must support CameraPose.v10Low()")

    # Verify canonical V10-Low-Fixed v4.2 contract across C++, Dart, Flutter, and Python sim
    v10_path = ROOT / "protocol" / "hardware_v10_low.json"
    if v10_path.exists():
        v10 = json.loads(v10_path.read_text())
        v10_cap = int(v10["mass_and_inertia"]["basket_capacity_balls"])
        v10_tw = float(v10["sim_hardware_variant"]["track_width_m"])
        v10_cp = v10["camera_and_sensors"]["camera_pose_v10_low"]
        v9_hw_txt = (ROOT / "firmware/include/tennisbot_v9_hw.h").read_text()
        main_cpp_txt = (ROOT / "firmware/src/main.cpp").read_text()
        odom_dart_txt = (ROOT / "packages/tennisbot_core/lib/src/odometry.dart").read_text()
        sim_txt = (ROOT / "tools/sim_halfcourt_v2_honest.py").read_text()

        if f"HardwareProfile.v10Low => {v10_cp['mount_height_m']}," not in set_txt:
            errors.append(f"settings_store.dart v10Low defaultMountHeightM out of sync ({v10_cp['mount_height_m']})")
        if f"HardwareProfile.v10Low => {v10_cp['pitch_down_deg']}," not in set_txt:
            errors.append(f"settings_store.dart v10Low defaultPitchDownDeg out of sync ({v10_cp['pitch_down_deg']})")
        if f"this.nominalPitchDownDeg = {v10_cp['pitch_down_deg']}," not in set_txt:
            errors.append(f"settings_store.dart AppSettings nominalPitchDownDeg out of sync ({v10_cp['pitch_down_deg']})")
        v10_enc = v10["drivetrain_and_mobility"]["wheel_encoders"]
        v10_ticks = int(v10_enc["ticks_per_wheel_rev"])
        v10_vmax = float(v10["drivetrain_and_mobility"]["max_linear_speed_mps"])
        if f"kV10BasketCapacity = {v10_cap};" not in v9_hw_txt:
            errors.append(f"tennisbot_v9_hw.h missing canonical kV10BasketCapacity = {v10_cap};")
        if f"kV10TrackWidthM = {v10_tw:.3f}f;" not in v9_hw_txt:
            errors.append(f"tennisbot_v9_hw.h missing canonical kV10TrackWidthM = {v10_tw:.3f}f;")
        if f"kV10EncTicksPerWheelRev = {v10_ticks};" not in v9_hw_txt:
            errors.append(f"tennisbot_v9_hw.h missing canonical kV10EncTicksPerWheelRev = {v10_ticks};")
        if f"kV10MaxLinearSpeedMps = {v10_vmax:.2f}f;" not in v9_hw_txt:
            errors.append(f"tennisbot_v9_hw.h missing canonical kV10MaxLinearSpeedMps = {v10_vmax:.2f}f;")
        if f"this.trackWidthM = {v10_tw:.3f}" not in odom_dart_txt:
            errors.append(f"odometry.dart missing canonical trackWidthM = {v10_tw:.3f}")
        if f"this.ticksPerWheelRev = {v10_ticks}" not in odom_dart_txt:
            errors.append(f"odometry.dart missing canonical ticksPerWheelRev = {v10_ticks}")
        if "kBasketCap = kV10BasketCapacity;" not in main_cpp_txt:
            errors.append("firmware/src/main.cpp must use kV10BasketCapacity for V10 builds")
        if f"HardwareProfile.v10Low => {v10_cap}," not in set_txt:
            errors.append(f"settings_store.dart HardwareProfile.v10Low basket capacity out of sync ({v10_cap})")
        if "const CameraPose.v10Low(" not in geo_txt:
            errors.append("geometry.dart missing canonical CameraPose.v10Low() constructor")
        for needle in (
            f"this.mountHeightM = {v10_cp['mount_height_m']}",
            f"this.intakeForwardOffsetM = {v10_cp['intake_forward_offset_m']}",
            f"this.rampLipForwardOffsetM = {v10_cp['ramp_lip_forward_offset_m']}",
            f"this.intakeLateralOffsetM = {v10_cp['intake_lateral_offset_m']}",
        ):
            if needle not in geo_txt:
                errors.append(f"geometry.dart CameraPose.v10Low out of sync ({needle})")
        # Ensure sim_halfcourt_v2_honest.py loads ToF/radar/mast dynamically from JSON (no stale hardcoded floats!)
        for forbidden in ("tof_x=0.262", "radar_x=0.308", "mast_x=0.105"):
            if forbidden in sim_txt:
                errors.append(f"sim_halfcourt_v2_honest.py contains stale hardcoded sensor coord ({forbidden}); must read from hardware_v10_low.json")

    return errors


def main() -> int:
    ap = argparse.ArgumentParser(description="Generate & verify canonical protocol artifacts.")
    ap.add_argument("--generate", action="store_true", help="Write firmware/include/tennisbot_protocol.h")
    ap.add_argument("--check", action="store_true", help="Verify Dart, Swift, C++, and Web match tennisbot_spec.json")
    args = ap.parse_args()

    spec = json.loads(SPEC_PATH.read_text())
    if args.generate:
        CPP_HEADER.parent.mkdir(parents=True, exist_ok=True)
        CPP_HEADER.write_text(render_cpp_header(spec))
        print(f"Generated {CPP_HEADER.relative_to(ROOT)}")

    if args.check or not args.generate:
        errs = check_sync(spec)
        if errs:
            print("SPEC SYNC FAILED:")
            for e in errs:
                print(f"  - {e}")
            return 1
        print("SPEC SYNC PASSED (JSON == Dart == Swift == C++ == Web)")
    return 0


if __name__ == "__main__":
    sys.exit(main())

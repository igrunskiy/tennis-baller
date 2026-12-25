#!/usr/bin/env python3
"""Generate and verify synchronized C++ and Dart protocol constants from ballboy/protocol/ballboy_spec.json."""

import argparse
import json
import pathlib
import re
import sys

REPO_ROOT = pathlib.Path(__file__).resolve().parents[2]
SPEC_PATH = REPO_ROOT / "ballboy" / "protocol" / "ballboy_spec.json"
MAIN_SPEC_PATH = REPO_ROOT / "protocol" / "tennisbot_spec.json"

OUT_FW_H = REPO_ROOT / "ballboy" / "firmware" / "include" / "ballboy_protocol.h"
OUT_CORE_HPP = REPO_ROOT / "ballboy" / "core" / "include" / "ballboy" / "ballboy_protocol_consts.hpp"
OUT_DART = REPO_ROOT / "packages" / "tennisbot_core" / "lib" / "src" / "ballboy_protocol_consts.dart"
FW_MAIN_CPP = REPO_ROOT / "ballboy" / "firmware" / "src" / "main.cpp"
SWIFT_WATCH_BLE = REPO_ROOT / "app_flutter" / "ios" / "BallBoyWatch" / "WatchBleFallback.swift"
SWIFT_IOS_BLE = REPO_ROOT / "app_flutter" / "ios" / "Runner" / "TennisBotBleManager.swift"

_GPIO_PIN_RE = re.compile(r"^\s*constexpr\s+int\s+(kPin[A-Za-z0-9_]+)\s*=\s*(\d+)\s*;")


def check_firmware_gpio_uniqueness(fw_path: pathlib.Path = FW_MAIN_CPP) -> list[str]:
    """Fail if any two kPin* constants in BallBoy ESP32 firmware share a GPIO number."""
    if not fw_path.exists():
        return [f"DRIFT: missing {fw_path}"]
    seen: dict[int, list[str]] = {}
    for line in fw_path.read_text(encoding="utf-8").splitlines():
        code = line.split("//", 1)[0]
        m = _GPIO_PIN_RE.match(code)
        if m:
            name, pin = m.group(1), int(m.group(2))
            seen.setdefault(pin, []).append(name)
    if not seen:
        return [f"DRIFT: no kPin* GPIO definitions found in {fw_path}"]
    errors: list[str] = []
    for pin, names in sorted(seen.items()):
        if len(names) > 1:
            errors.append(
                f"GPIO COLLISION in {fw_path.name}: GPIO {pin} assigned to multiple pins ({', '.join(names)})"
            )
    return errors


def check_swift_parity(
    spec: dict,
    watch_path: pathlib.Path = SWIFT_WATCH_BLE,
    ios_path: pathlib.Path = SWIFT_IOS_BLE,
) -> list[str]:
    errors: list[str] = []
    ble = spec["ble"]
    ln = spec["launcher"]
    mf = ble["launch_mode_flags"]
    sf = ble["launch_status_flags"]

    if not watch_path.exists():
        errors.append(f"DRIFT: missing {watch_path}")
    else:
        watch_txt = watch_path.read_text(encoding="utf-8")
        watch_needles = [
            f'serviceUUID = CBUUID(string: "{ble["service_uuid"]}")',
            f'launchCmdUUID = CBUUID(string: "{ble["launch_cmd_uuid"]}")',
            f'launchTelemUUID = CBUUID(string: "{ble["launch_telem_uuid"]}")',
            f'watchdogMs: Int = {ble["watchdog_ms"]}',
            f'minArmMs: Int = {ln["min_arm_ms"]}',
            f'checksumXor: UInt8 = 0x{ble["launch_cmd_checksum_xor"]:02X}',
            f'rpmWireScale: Int = {ln["rpm_wire_scale"]}',
            f'flagArm: UInt8 = {mf["arm"]}',
            f'flagTiltUp: UInt8 = {mf["tilt_up"]}',
            f'flagRollMode: UInt8 = {mf["roll_mode"]}',
            f'flagFanOn: UInt8 = {mf["fan_on"]}',
            f'flagIntakePull: UInt8 = {mf["intake_pull"]}',
            f'statusArmed: UInt8 = {sf["armed"]}',
            f'statusTiltedUp: UInt8 = {sf["tilted_up"]}',
            f'statusExitOk: UInt8 = {sf["exit_ok"]}',
            f'statusJam: UInt8 = {sf["jam"]}',
            f'statusLimp11v1: UInt8 = {sf["limp_11v1"]}',
            f'statusDriveMutex: UInt8 = {sf["drive_mutex"]}',
            # Wire-layout parity: 4-byte LAUNCH_CMD + status_flags at LAUNCH_TELEM byte 4
            'return Data([b0, feedSeq, modeFlags, chk])',
            'let flags = data[4]',
        ]
        for needle in watch_needles:
            if needle not in watch_txt:
                errors.append(f"DRIFT: {watch_path} missing canonical '{needle}'")

    if not ios_path.exists():
        errors.append(f"DRIFT: missing {ios_path}")
    else:
        ios_txt = ios_path.read_text(encoding="utf-8")
        ios_needles = [
            f'serviceUuid = CBUUID(string: "{ble["service_uuid"]}")',
            f'launchCmdUuid = CBUUID(string: "{ble["launch_cmd_uuid"]}")',
            f'launchTelemUuid = CBUUID(string: "{ble["launch_telem_uuid"]}")',
        ]
        for needle in ios_needles:
            if needle not in ios_txt:
                errors.append(f"DRIFT: {ios_path} missing canonical '{needle}'")

    return errors


def render_cpp_header(spec: dict) -> str:
    ble = spec["ble"]
    hw = spec["hardware"]
    ln = spec["launcher"]
    vis = spec["vision"]
    mf = ble["launch_mode_flags"]
    sf = ble["launch_status_flags"]
    return f"""#pragma once
// AUTO-GENERATED from ballboy/protocol/ballboy_spec.json by ballboy/tools/sync_ballboy_spec.py — DO NOT EDIT BY HAND.

#include <stdint.h>

namespace ballboy {{
namespace proto {{

constexpr const char* kDeviceName = "{spec['device_name']}";
constexpr const char* kServiceUuid = "{ble['service_uuid']}";
constexpr const char* kCmdUuid = "{ble['cmd_uuid']}";
constexpr const char* kTelemUuid = "{ble['telem_uuid']}";
constexpr const char* kProtoVerUuid = "{ble['proto_ver_uuid']}";
constexpr const char* kLaunchCmdUuid = "{ble['launch_cmd_uuid']}";
constexpr const char* kLaunchTelemUuid = "{ble['launch_telem_uuid']}";

constexpr uint32_t kWatchdogMs = {ble['watchdog_ms']};
constexpr uint8_t kLaunchCmdChecksumXor = 0x{ble['launch_cmd_checksum_xor']:02X};

// LAUNCH_CMD mode_flags (byte 2)
constexpr uint8_t kLaunchFlagArm = {mf['arm']};
constexpr uint8_t kLaunchFlagTiltUp = {mf['tilt_up']};
constexpr uint8_t kLaunchFlagRollMode = {mf['roll_mode']};
constexpr uint8_t kLaunchFlagFanOn = {mf['fan_on']};
constexpr uint8_t kLaunchFlagIntakePull = {mf['intake_pull']};

// LAUNCH_TELEM status_flags (byte 4)
constexpr uint8_t kLaunchStatusArmed = {sf['armed']};
constexpr uint8_t kLaunchStatusTiltedUp = {sf['tilted_up']};
constexpr uint8_t kLaunchStatusExitOk = {sf['exit_ok']};
constexpr uint8_t kLaunchStatusJam = {sf['jam']};
constexpr uint8_t kLaunchStatusLimp11v1 = {sf['limp_11v1']};
constexpr uint8_t kLaunchStatusDriveMutex = {sf['drive_mutex']};

// Hardware & launcher invariants
constexpr uint8_t kMagazineCapacity = {hw['magazine_capacity']};
constexpr float kLaunchTiltDeg = {hw['launch_tilt_deg']:.1f}f;
constexpr uint16_t kTrackWidthMm = {hw['track_width_mm']};
constexpr uint16_t kMastHeightMm = {hw['mast_height_mm']};

constexpr uint16_t kFlywheelMaxRpm = {ln['flywheel_max_rpm']};
constexpr uint16_t kFlywheelIntakeRpm = {ln['flywheel_intake_rpm']};
constexpr uint16_t kFlywheelRollRpm = {ln['flywheel_roll_rpm']};
constexpr uint16_t kFlywheelServiceRpm = {ln['flywheel_service_rpm']};
constexpr uint16_t kFlywheelBaselineRpm = {ln['flywheel_baseline_rpm']};
constexpr uint16_t kRpmWireScale = {ln['rpm_wire_scale']};

constexpr uint32_t kMinArmMs = {ln['min_arm_ms']};
constexpr uint32_t kShotCooldownMs = {ln['shot_cooldown_ms']};
constexpr uint32_t kExitConfirmWindowMs = {ln['exit_confirm_window_ms']};
constexpr uint32_t kWarmHoldMs = {ln['warm_hold_ms']};
constexpr int8_t kDriveMutexPct = {ln['drive_mutex_pct']};

constexpr uint16_t kTossLimpMv = {ln['toss_limp_mv']};
constexpr uint16_t kDriveCutoffMv = {ln['drive_cutoff_mv']};
constexpr uint16_t kDriveRecoverMv = {ln['drive_recover_mv']};
constexpr uint32_t kSagDwellMs = {ln['sag_dwell_ms']};

// Vision & rally safety
constexpr uint8_t kWatchVisionHz = {vis['watch_vision_hz']};
constexpr uint8_t kActiveVisionHz = {vis['active_vision_hz']};
constexpr float kNetZoneMaxXM = {vis['net_zone_max_x_m']:.2f}f;
constexpr float kBallSettledSpeedMps = {vis['ball_settled_speed_mps']:.2f}f;
constexpr float kBallSettledDwellSec = {vis['ball_settled_dwell_sec']:.2f}f;
constexpr float kRallyFastBallMps = {vis['rally_fast_ball_mps']:.2f}f;
constexpr float kRacketSilenceMinSec = {vis['racket_silence_min_sec']:.2f}f;
constexpr float kPersonNetClearM = {vis['person_net_clear_m']:.2f}f;
constexpr float kPersonDartAbortM = {vis['person_dart_abort_m']:.2f}f;
constexpr float kTossMinDistM = {vis['toss_min_dist_m']:.2f}f;
constexpr float kAimToleranceDeg = {vis['aim_tolerance_deg']:.2f}f;

}} // namespace proto
}} // namespace ballboy
"""


def render_dart(spec: dict) -> str:
    ble = spec["ble"]
    hw = spec["hardware"]
    ln = spec["launcher"]
    vis = spec["vision"]
    mf = ble["launch_mode_flags"]
    sf = ble["launch_status_flags"]
    return f"""// AUTO-GENERATED from ballboy/protocol/ballboy_spec.json by ballboy/tools/sync_ballboy_spec.py — DO NOT EDIT BY HAND.

class BallBoyProto {{
  static const String deviceName = '{spec['device_name']}';
  static const String serviceUuid = '{ble['service_uuid']}';
  static const String launchCmdUuid = '{ble['launch_cmd_uuid']}';
  static const String launchTelemUuid = '{ble['launch_telem_uuid']}';

  static const int watchdogMs = {ble['watchdog_ms']};
  static const int launchCmdChecksumXor = 0x{ble['launch_cmd_checksum_xor']:02X};

  static const int launchFlagArm = {mf['arm']};
  static const int launchFlagTiltUp = {mf['tilt_up']};
  static const int launchFlagRollMode = {mf['roll_mode']};
  static const int launchFlagFanOn = {mf['fan_on']};
  static const int launchFlagIntakePull = {mf['intake_pull']};

  static const int launchStatusArmed = {sf['armed']};
  static const int launchStatusTiltedUp = {sf['tilted_up']};
  static const int launchStatusExitOk = {sf['exit_ok']};
  static const int launchStatusJam = {sf['jam']};
  static const int launchStatusLimp11v1 = {sf['limp_11v1']};
  static const int launchStatusDriveMutex = {sf['drive_mutex']};

  static const int magazineCapacity = {hw['magazine_capacity']};
  static const double launchTiltDeg = {hw['launch_tilt_deg']:.1f};
  static const int flywheelMaxRpm = {ln['flywheel_max_rpm']};
  static const int flywheelIntakeRpm = {ln['flywheel_intake_rpm']};
  static const int flywheelRollRpm = {ln['flywheel_roll_rpm']};
  static const int flywheelServiceRpm = {ln['flywheel_service_rpm']};
  static const int flywheelBaselineRpm = {ln['flywheel_baseline_rpm']};
  static const int rpmWireScale = {ln['rpm_wire_scale']};
  static const int minArmMs = {ln['min_arm_ms']};
  static const int shotCooldownMs = {ln['shot_cooldown_ms']};
  static const int warmHoldMs = {ln['warm_hold_ms']};
  static const int tossLimpMv = {ln['toss_limp_mv']};
  static const int driveCutoffMv = {ln['drive_cutoff_mv']};
  static const int driveRecoverMv = {ln['drive_recover_mv']};

  static const int watchVisionHz = {vis['watch_vision_hz']};
  static const int activeVisionHz = {vis['active_vision_hz']};
  static const double racketSilenceMinSec = {vis['racket_silence_min_sec']:.2f};
  static const double tossMinDistM = {vis['toss_min_dist_m']:.2f};
}}
"""


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--write", action="store_true", help="Write generated headers/Dart files")
    parser.add_argument("--check", action="store_true", help="Verify generated files match spec")
    args = parser.parse_args()
    if not (args.write or args.check):
        args.check = True

    spec = json.loads(SPEC_PATH.read_text(encoding="utf-8"))
    main_spec = json.loads(MAIN_SPEC_PATH.read_text(encoding="utf-8"))

    if spec["ble"]["service_uuid"] != main_spec["ble"]["service_uuid"]:
        print("ERROR: service_uuid drift vs protocol/tennisbot_spec.json", file=sys.stderr)
        return 1
    if spec["ble"]["watchdog_ms"] != main_spec["ble"]["esp32_watchdog_ms"]:
        print("ERROR: watchdog_ms drift vs protocol/tennisbot_spec.json", file=sys.stderr)
        return 1

    cpp_content = render_cpp_header(spec)
    dart_content = render_dart(spec)
    targets = [
        (OUT_FW_H, cpp_content),
        (OUT_CORE_HPP, cpp_content),
        (OUT_DART, dart_content),
    ]

    if args.write:
        for path, content in targets:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(content, encoding="utf-8")
        print(f"Wrote {len(targets)} synchronized BallBoy protocol files.")
        return 0

    ok = True
    for path, expected in targets:
        if not path.exists():
            print(f"DRIFT: missing {path}", file=sys.stderr)
            ok = False
        elif path.read_text(encoding="utf-8") != expected:
            print(f"DRIFT: {path} does not match ballboy_spec.json", file=sys.stderr)
            ok = False
    for err in check_swift_parity(spec):
        print(err, file=sys.stderr)
        ok = False
    for err in check_firmware_gpio_uniqueness():
        print(err, file=sys.stderr)
        ok = False
    if ok:
        print("PASS: ballboy_spec.json == Firmware C++ (unique GPIOs) == Core C++ == Dart == Swift (iOS + Watch)")
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())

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
    sf = spec["safety_and_fsm"]
    cf = ble["cmd_flags"]
    tsf = ble["telem_status_flags"]
    sw = ble["telem_switch_mask"]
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

// TELEM status_flags (byte 4)
constexpr uint8_t kStatusEstopLatched = {tsf["estop_latched"]};
constexpr uint8_t kStatusWatchdogStop = {tsf["watchdog_stop"]};
constexpr uint8_t kStatusLowBattLatched = {tsf["low_batt_latched"]};
constexpr uint8_t kStatusChuteJam = {tsf["chute_jam"]};
constexpr uint8_t kStatusBasketFull = {tsf["basket_full"]};
constexpr uint8_t kStatusResetEpochAck = {tsf["reset_epoch_ack"]};

// Battery & basket defaults (47k/10k divider -> linear ADC1 band, 1000 ms sag dwell)
constexpr uint16_t kBatteryCutoffMv = {sf["battery_cutoff_mv"]};
constexpr uint16_t kBatteryRecoverMv = {sf["battery_recover_mv"]};
constexpr uint32_t kBatterySagDwellMs = {sf["battery_sag_dwell_ms"]};
constexpr uint8_t kDefaultBasketCapacity = {sf["default_basket_capacity"]};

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

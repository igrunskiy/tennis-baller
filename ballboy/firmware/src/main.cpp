// OP-COURT POCKET (BallBoy Mini) ESP32-WROOM-32 NimBLE Firmware
// Reuses shared TennisBot BLE service + SafetyController, adding LAUNCH_CMD & LAUNCH_TELEM
// for twin RS-390 brushed pinch wheels, DS3218 +26 deg tilt servo, and MG90S 1-ball gate.

#include <Arduino.h>
#include <NimBLEDevice.h>

#include "ballboy_launcher_safety.h"

namespace {

// Drive MDD3A pins (20 kHz silent PWM)
constexpr int kPinDriveLA = 25;
constexpr int kPinDriveLB = 26;
constexpr int kPinDriveRA = 27;
constexpr int kPinDriveRB = 14;

// Twin RS-390 pinch/toss MDD3A pins (0 mA idle when PWM=0)
constexpr int kPinPinchA = 13;
constexpr int kPinPinchB = 16;

// Servos & MOSFETs
constexpr int kPinTiltServo = 17;   // DS3218 20kg (+26 deg launch / 0 deg flat)
constexpr int kPinGateServo = 18;   // MG90S dual-prong 1-ball escapement
constexpr int kPinFanMosfet = 23;   // 4010 phone cooling fan MOSFET

// Sensors
constexpr int kPinIntakeIr = 22;
constexpr int kPinExitIr = 19;
constexpr int kPinTach = 21;
constexpr int kPinVbatAdc = 34;

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBench = true;
#else
constexpr bool kUsbBench = false;
#endif

ballboy::LauncherSafetyController g_ctrl(kUsbBench);
NimBLECharacteristic* g_telem_char = nullptr;
NimBLECharacteristic* g_launch_telem_char = nullptr;
volatile uint32_t g_tach_pulses = 0;

void IRAM_ATTR on_tach_edge() { g_tach_pulses++; }

uint16_t read_vbat_mv() {
  const uint32_t raw = analogRead(kPinVbatAdc);
  // 47k / 10k divider -> Vbat = Vadc * 5.7
  return static_cast<uint16_t>((raw * 3300UL * 57UL) / (4095UL * 10UL));
}

class DriveCmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    const std::string v = c->getValue();
    if (v.size() == 4) {
      g_ctrl.on_drive_cmd(reinterpret_cast<const uint8_t*>(v.data()), millis());
    }
  }
};

class LaunchCmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    const std::string v = c->getValue();
    if (v.size() == 4) {
      g_ctrl.on_launch_cmd(reinterpret_cast<const uint8_t*>(v.data()), millis());
    }
  }
};

class ServerCallbacks : public NimBLEServerCallbacks {
  void onDisconnect(NimBLEServer*) override {
    g_ctrl.on_ble_disconnect();
    NimBLEDevice::startAdvertising();
  }
};

}  // namespace

void setup() {
  Serial.begin(115200);
  pinMode(kPinIntakeIr, INPUT_PULLUP);
  pinMode(kPinExitIr, INPUT_PULLUP);
  pinMode(kPinTach, INPUT_PULLUP);
  pinMode(kPinFanMosfet, OUTPUT);
  digitalWrite(kPinFanMosfet, LOW);
  attachInterrupt(digitalPinToInterrupt(kPinTach), on_tach_edge, RISING);

  g_ctrl.configure_boot_voltage(read_vbat_mv());

  NimBLEDevice::init(ballboy::proto::kDeviceName);
  auto* srv = NimBLEDevice::createServer();
  srv->setCallbacks(new ServerCallbacks());
  auto* svc = srv->createService(ballboy::proto::kServiceUuid);

  auto* cmd_c = svc->createCharacteristic(ballboy::proto::kCmdUuid,
                                          NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  cmd_c->setCallbacks(new DriveCmdCallbacks());

  g_telem_char = svc->createCharacteristic(ballboy::proto::kTelemUuid, NIMBLE_PROPERTY::NOTIFY);

  auto* ver_c = svc->createCharacteristic(ballboy::proto::kProtoVerUuid, NIMBLE_PROPERTY::READ);
  const uint8_t pv = tennisbot::kProtocolVersion;
  ver_c->setValue(&pv, 1);

  auto* lcmd_c = svc->createCharacteristic(ballboy::proto::kLaunchCmdUuid,
                                           NIMBLE_PROPERTY::WRITE | NIMBLE_PROPERTY::WRITE_NR);
  lcmd_c->setCallbacks(new LaunchCmdCallbacks());

  g_launch_telem_char =
      svc->createCharacteristic(ballboy::proto::kLaunchTelemUuid, NIMBLE_PROPERTY::NOTIFY);

  svc->start();
  auto* adv = NimBLEDevice::getAdvertising();
  adv->addServiceUUID(ballboy::proto::kServiceUuid);
  adv->start();
}

void loop() {
  static uint32_t last_telem_ms = 0;
  static uint32_t last_tach_ms = 0;
  static uint16_t rpm_est = 0;

  const uint32_t now = millis();
  if ((now - last_tach_ms) >= 50) {
    noInterrupts();
    const uint32_t p = g_tach_pulses;
    g_tach_pulses = 0;
    interrupts();
    // 2 pulses/rev optical slotted disc -> RPM = p * 60000 / (2 * dt_ms)
    rpm_est = static_cast<uint16_t>((p * 30000UL) / (now - last_tach_ms));
    last_tach_ms = now;
  }

  uint8_t sw_mask = 0;
  if (digitalRead(kPinIntakeIr) == LOW) sw_mask |= tennisbot::kSwThroatIr;
  const bool exit_blocked = (digitalRead(kPinExitIr) == LOW);

  tennisbot::MotorOut drive_out{};
  ballboy::LaunchOut launch_out{};
  g_ctrl.step(now, read_vbat_mv(), sw_mask, rpm_est, exit_blocked, &drive_out, &launch_out);
  digitalWrite(kPinFanMosfet, launch_out.fan_on ? HIGH : LOW);

  if ((now - last_telem_ms) >= tennisbot::kTelemPeriodMs) {
    last_telem_ms = now;
    uint8_t lbuf[6];
    g_ctrl.pack_launch_telem(lbuf);
    if (g_launch_telem_char) {
      g_launch_telem_char->setValue(lbuf, sizeof(lbuf));
      g_launch_telem_char->notify();
    }
  }
  delay(10);
}

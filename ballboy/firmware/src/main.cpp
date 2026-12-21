// OP-COURT POCKET (BallBoy Mini) ESP32-WROOM-32 NimBLE Firmware
// Reuses shared TennisBot BLE service + SafetyController, adding LAUNCH_CMD & LAUNCH_TELEM
// for twin RS-390 brushed pinch wheels, DS3218 +26 deg tilt servo, and MG90S 1-ball gate.

#include <Arduino.h>
#include <NimBLEDevice.h>

#include "ballboy_launcher_safety.h"

namespace {

// Drive MDD3A pins (20 kHz silent LEDC PWM, channels 0..3)
constexpr int kPinDriveLA = 25;
constexpr int kPinDriveLB = 26;
constexpr int kPinDriveRA = 27;
constexpr int kPinDriveRB = 14;

// Twin RS-390 pinch/toss MDD3A pins (20 kHz LEDC PWM, channels 4..5, 0 mA idle when 0)
constexpr int kPinPinchA = 13;
constexpr int kPinPinchB = 16;

// Servos (50 Hz 16-bit LEDC PWM, channels 6..7) & Fan MOSFET
constexpr int kPinTiltServo = 17;   // DS3218 20kg (+26 deg launch / 0 deg flat)
constexpr int kPinGateServo = 18;   // MG90S dual-prong 1-ball escapement
constexpr int kPinFanMosfet = 23;   // 4010 phone cooling fan MOSFET

// Sensors
constexpr int kPinIntakeIr = 22;
constexpr int kPinExitIr = 19;
constexpr int kPinTach = 21;
constexpr int kPinVbatAdc = 34;

constexpr int kMotorPwmHz = 20000;
constexpr int kMotorPwmBits = 8;
constexpr int kServoPwmHz = 50;
constexpr int kServoPwmBits = 16;

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBench = true;
#else
constexpr bool kUsbBench = false;
#endif

portMUX_TYPE g_ctrl_mux = portMUX_INITIALIZER_UNLOCKED;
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

void write_mdd3a(int ch_a, int ch_b, int8_t pct) {
  const int mag = (pct < 0) ? -pct : pct;
  const uint32_t duty = static_cast<uint32_t>((mag * 255) / 100);
  if (pct > 0) {
    ledcWrite(ch_a, duty);
    ledcWrite(ch_b, 0);
  } else if (pct < 0) {
    ledcWrite(ch_a, 0);
    ledcWrite(ch_b, duty);
  } else {
    ledcWrite(ch_a, 0);
    ledcWrite(ch_b, 0);
  }
}

void write_servo_us(int ch, uint16_t pulse_us) {
  // 50 Hz = 20,000 us period -> 16-bit duty = pulse_us * 65535 / 20000
  const uint32_t duty = (static_cast<uint32_t>(pulse_us) * 65535UL) / 20000UL;
  ledcWrite(ch, duty);
}

class DriveCmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    const std::string v = c->getValue();
    if (v.size() == 4) {
      portENTER_CRITICAL(&g_ctrl_mux);
      g_ctrl.on_drive_cmd(reinterpret_cast<const uint8_t*>(v.data()), millis());
      portEXIT_CRITICAL(&g_ctrl_mux);
    }
  }
};

class LaunchCmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    const std::string v = c->getValue();
    if (v.size() == 4) {
      portENTER_CRITICAL(&g_ctrl_mux);
      g_ctrl.on_launch_cmd(reinterpret_cast<const uint8_t*>(v.data()), millis());
      portEXIT_CRITICAL(&g_ctrl_mux);
    }
  }
};

class ServerCallbacks : public NimBLEServerCallbacks {
  void onDisconnect(NimBLEServer*) override {
    portENTER_CRITICAL(&g_ctrl_mux);
    g_ctrl.on_ble_disconnect();
    portEXIT_CRITICAL(&g_ctrl_mux);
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

  // Initialize silent 20 kHz LEDC channels for drive & RS-390 pinch wheels
  const int motor_pins[6] = {kPinDriveLA, kPinDriveLB, kPinDriveRA,
                             kPinDriveRB, kPinPinchA,  kPinPinchB};
  for (int ch = 0; ch < 6; ++ch) {
    ledcSetup(ch, kMotorPwmHz, kMotorPwmBits);
    ledcAttachPin(motor_pins[ch], ch);
    ledcWrite(ch, 0);
  }
  // Initialize 50 Hz servo channels (Tilt = 0 deg flat @ 1000 us, Gate = closed @ 1100 us)
  ledcSetup(6, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinTiltServo, 6);
  write_servo_us(6, 1000);
  ledcSetup(7, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinGateServo, 7);
  write_servo_us(7, 1100);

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
  static uint32_t gate_pulse_until_ms = 0;
  static uint16_t rpm_est = 0;

  const uint32_t now = millis();
  if ((now - last_tach_ms) >= 50) {
    noInterrupts();
    const uint32_t p = g_tach_pulses;
    g_tach_pulses = 0;
    interrupts();
    rpm_est = static_cast<uint16_t>((p * 30000UL) / (now - last_tach_ms));
    last_tach_ms = now;
  }

  uint8_t sw_mask = 0;
  if (digitalRead(kPinIntakeIr) == LOW) sw_mask |= tennisbot::kSwThroatIr;
  const bool exit_blocked = (digitalRead(kPinExitIr) == LOW);
  const uint16_t vbat = read_vbat_mv();

  tennisbot::MotorOut drive_out{};
  ballboy::LaunchOut launch_out{};
  portENTER_CRITICAL(&g_ctrl_mux);
  g_ctrl.step(now, vbat, sw_mask, rpm_est, exit_blocked, &drive_out, &launch_out);
  portEXIT_CRITICAL(&g_ctrl_mux);

  // 1. Drive motors (20 kHz silent PWM)
  write_mdd3a(0, 1, drive_out.left_pct);
  write_mdd3a(2, 3, drive_out.right_pct);

  // 2. Twin RS-390 pinch/toss motors (closed-loop proportional trim around feed-forward)
  int8_t pinch_pct = 0;
  if (launch_out.intake_pull_cmd) {
    pinch_pct = -22;  // Slow inward pull (target: 1150 RPM, duty includes brushed load margin)
  } else if (launch_out.flywheel_rpm_cmd > 0) {
    const int ff = static_cast<int>((static_cast<uint32_t>(launch_out.flywheel_rpm_cmd) * 100UL) /
                                    9000UL);
    const int err = (static_cast<int>(launch_out.flywheel_rpm_cmd) - static_cast<int>(rpm_est)) / 120;
    int cmd = ff + err;
    if (cmd < 12) cmd = 12;
    if (cmd > 100) cmd = 100;
    pinch_pct = static_cast<int8_t>(cmd);
  }
  write_mdd3a(4, 5, pinch_pct);

  // 3. DS3235 35kg tilt servo (-8 deg pickup @ 822 us, 0 deg flat park/roll @ 1000 us, +26 deg launch @ 1580 us)
  uint16_t tilt_us = 1000;
  if (launch_out.intake_pull_cmd) {
    tilt_us = 822;   // -8 deg nose-down pickup tilt (Rev 4; linear from 0 deg @ 1000 us / +26 deg @ 1580 us)
  } else if (launch_out.tilt_up_cmd) {
    tilt_us = 1580;  // +26 deg nose-up -> 1-bounce baseline toss
  }
  write_servo_us(6, tilt_us);
  if (launch_out.gate_fire_pulse) {
    gate_pulse_until_ms = now + 250;
  }
  write_servo_us(7, (now < gate_pulse_until_ms) ? 1850 : 1100);
  digitalWrite(kPinFanMosfet, launch_out.fan_on ? HIGH : LOW);

  // 4. Notify BOTH base TELEM (6 bytes) and LAUNCH_TELEM (6 bytes) at 4 Hz
  if ((now - last_telem_ms) >= tennisbot::kTelemPeriodMs) {
    last_telem_ms = now;
    uint8_t base_buf[6];
    uint8_t launch_buf[6];
    portENTER_CRITICAL(&g_ctrl_mux);
    const tennisbot::TelemState bt = g_ctrl.safety().build_telemetry();
    base_buf[0] = static_cast<uint8_t>(bt.vbat_mv & 0xFFu);
    base_buf[1] = static_cast<uint8_t>((bt.vbat_mv >> 8) & 0xFFu);
    base_buf[2] = bt.switch_mask;
    base_buf[3] = bt.ball_count;
    base_buf[4] = bt.status_flags;
    base_buf[5] = bt.seq;
    g_ctrl.pack_launch_telem(launch_buf);
    portEXIT_CRITICAL(&g_ctrl_mux);

    if (g_telem_char) {
      g_telem_char->setValue(base_buf, sizeof(base_buf));
      g_telem_char->notify();
    }
    if (g_launch_telem_char) {
      g_launch_telem_char->setValue(launch_buf, sizeof(launch_buf));
      g_launch_telem_char->notify();
    }
  }
  delay(10);
}

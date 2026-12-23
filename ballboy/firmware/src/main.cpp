// OP-COURT POCKET Rev 5 ESP32-WROOM-32 NimBLE Firmware (Arduino-ESP32 core 2.x, pinned @6.9.0)
// Composes shared TennisBot BLE service + SafetyController, adding:
//   - Cytron MDD3A (3A/ch IN1/IN2) for 2x JGA25-370 12V 1000 RPM drive gearmotors
//   - Cytron MDD10A (10A/ch Sign-Magnitude PWM + DIR!) for 2x RS-390 pinch/toss wheels
//   - DS3235 180 deg 35kg tilt servo w/ 1.86x pushrod IK centered @ 1500 us
//     (-8 deg = 1410 us, 0 deg = 1500 us, +26 deg = 2004 us)
//   - MG90S dual-prong 1-ball escapement at u=230 mm (+38 deg off spine, +75 deg clear swing)
//   - micros()-period tach (2 PPR, 100 ms timeout -> 0 RPM), intake stall guard, instant ESTOP cut,
//     true 0.45 s floating-point toss soft-start, and calibrated analogReadMilliVolts() EMA battery ADC.

#include <Arduino.h>
#include <NimBLEDevice.h>

#include "ballboy_launcher_safety.h"

namespace {

// Drive MDD3A pins (IN1/IN2, 3A/ch, 20 kHz high-speed LEDC ch 0..3)
constexpr int kPinDriveLA = 25;
constexpr int kPinDriveLB = 26;
constexpr int kPinDriveRA = 27;
constexpr int kPinDriveRB = 14;

// Twin RS-390 MDD10A pins (Sign-Magnitude: PWM + DIR! 10A/ch, 1 motor/ch, HS LEDC ch 4..5)
constexpr int kPinPinchLPwm = 13;
constexpr int kPinPinchLDir = 16;
constexpr int kPinPinchRPwm = 32;
constexpr int kPinPinchRDir = 33;

// Servos (50 Hz 16-bit low-speed LEDC ch 8..9) & Fan MOSFET
constexpr int kPinTiltServo = 17;   // DS3235 180 deg 35kg (neutral 1500 us)
constexpr int kPinGateServo = 18;   // MG90S dual-prong 1-ball gate
constexpr int kPinFanMosfet = 23;   // 4010 phone cooling fan MOSFET

// Sensors
constexpr int kPinIntakeIr = 22;
constexpr int kPinExitIr = 19;
constexpr int kPinTach = 21;        // 2 PPR optical/Hall tach on left pinch wheel
constexpr int kPinVbatAdc = 34;     // 56k / 10k divider -> Vbat = Vadc * 6.6 (14.6V -> 2.21V linear!)

constexpr uint32_t kTachPpr = 2;
constexpr uint32_t kTachTimeoutUs = 100000UL;
constexpr int kMotorPwmHz = 20000;
constexpr int kMotorPwmBits = 8;
constexpr int kServoPwmHz = 50;
constexpr int kServoPwmBits = 16;

// DS3235 180 deg calibrated endpoints (11.11 us/deg around 1500 us, exact 4-bar pushrod IK!)
constexpr uint16_t kTiltPickupUs = 1410;  // -8 deg barrel -> -8.1 deg servo
constexpr uint16_t kTiltParkUs   = 1500;  //  0 deg barrel ->  0.0 deg servo (neutral)
constexpr uint16_t kTiltLaunchUs = 2004;  // +26 deg barrel -> +45.4 deg servo

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBench = true;
#else
constexpr bool kUsbBench = false;
#endif

portMUX_TYPE g_ctrl_mux = portMUX_INITIALIZER_UNLOCKED;
portMUX_TYPE g_tach_mux = portMUX_INITIALIZER_UNLOCKED;
ballboy::LauncherSafetyController g_ctrl(kUsbBench);
NimBLECharacteristic* g_telem_char = nullptr;
NimBLECharacteristic* g_launch_telem_char = nullptr;
volatile uint32_t g_last_tach_us = 0;
volatile uint32_t g_tach_period_us = 0;

void IRAM_ATTR on_tach_edge() {
  const uint32_t now_us = micros();
  portENTER_CRITICAL_ISR(&g_tach_mux);
  const uint32_t prev = g_last_tach_us;
  if (prev != 0) {
    const uint32_t dt = now_us - prev;
    if (dt > 500UL) g_tach_period_us = dt;  // glitch filter (>60,000 RPM)
  }
  g_last_tach_us = now_us;
  portEXIT_CRITICAL_ISR(&g_tach_mux);
}

uint16_t read_vbat_mv() {
  // Calibrated ADC with 8-sample average + EMA to resolve the 11.1 V vs 10.8 V band cleanly!
  static float vbat_ema = 0.0f;
  uint32_t sum_mv = 0;
  for (int i = 0; i < 8; ++i) {
    sum_mv += analogReadMilliVolts(kPinVbatAdc);
  }
  const float sample = (static_cast<float>(sum_mv) / 8.0f) * 6.6f;  // 56k / 10k divider
  if (vbat_ema < 100.0f) vbat_ema = sample;
  else vbat_ema = vbat_ema * 0.85f + sample * 0.15f;
  return static_cast<uint16_t>(vbat_ema + 0.5f);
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

void write_mdd10a(int pwm_ch, int dir_pin, int8_t pct) {
  // Cytron MDD10A Sign-Magnitude mode: DIR digital HIGH/LOW + 20 kHz PWM magnitude!
  const int mag = (pct < 0) ? -pct : pct;
  const uint32_t duty = static_cast<uint32_t>((mag * 255) / 100);
  digitalWrite(dir_pin, (pct < 0) ? HIGH : LOW);
  ledcWrite(pwm_ch, duty);
}

void write_servo_us(int ch, uint16_t pulse_us) {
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
  pinMode(kPinPinchLDir, OUTPUT);
  pinMode(kPinPinchRDir, OUTPUT);
  digitalWrite(kPinPinchLDir, LOW);
  digitalWrite(kPinPinchRDir, LOW);
  attachInterrupt(digitalPinToInterrupt(kPinTach), on_tach_edge, RISING);
  analogSetAttenuation(ADC_11db);

  // Drive MDD3A: HS LEDC ch 0..3
  const int drive_pins[4] = {kPinDriveLA, kPinDriveLB, kPinDriveRA, kPinDriveRB};
  for (int ch = 0; ch < 4; ++ch) {
    ledcSetup(ch, kMotorPwmHz, kMotorPwmBits);
    ledcAttachPin(drive_pins[ch], ch);
    ledcWrite(ch, 0);
  }
  // RS-390 MDD10A PWM pins: HS LEDC ch 4..5
  const int pinch_pwm_pins[2] = {kPinPinchLPwm, kPinPinchRPwm};
  for (int i = 0; i < 2; ++i) {
    ledcSetup(4 + i, kMotorPwmHz, kMotorPwmBits);
    ledcAttachPin(pinch_pwm_pins[i], 4 + i);
    ledcWrite(4 + i, 0);
  }
  // Servos: LS LEDC ch 8..9 (neutral 1500 us park, 1100 us gate closed)
  ledcSetup(8, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinTiltServo, 8);
  write_servo_us(8, kTiltParkUs);
  ledcSetup(9, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinGateServo, 9);
  write_servo_us(9, 1100);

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
  static uint32_t last_pinch_step_ms = 0;
  static uint32_t gate_pulse_until_ms = 0;
  static uint32_t stall_start_ms = 0;
  static uint32_t coast_until_ms = 0;
  static uint32_t last_spin_active_ms = 0;
  static int8_t last_spin_dir = 0;
  static float slew_pct = 0.0f;
  static float pi_int = 0.0f;

  const uint32_t now = millis();
  const uint32_t now_us = micros();
  portENTER_CRITICAL(&g_tach_mux);
  const uint32_t last_edge = g_last_tach_us;
  const uint32_t period_us = g_tach_period_us;
  portEXIT_CRITICAL(&g_tach_mux);

  uint16_t rpm_est = 0;
  if (last_edge != 0 && (now_us - last_edge) < kTachTimeoutUs && period_us > 0) {
    const uint32_t rpm_raw = 60000000UL / (period_us * kTachPpr);
    rpm_est = static_cast<uint16_t>(rpm_raw > 15000UL ? 15000UL : rpm_raw);
  }

  const bool intake_blocked = (digitalRead(kPinIntakeIr) == LOW);
  const bool exit_blocked = (digitalRead(kPinExitIr) == LOW);
  const uint16_t vbat = read_vbat_mv();

  // Intake stall guard: > 600 ms with |slew_pct| > 40% and rpm < 200 -> latch jam & cut!
  bool intake_stall_fault = false;
  if (slew_pct < -40.0f && rpm_est < 200) {
    if (stall_start_ms == 0) stall_start_ms = now;
    else if ((now - stall_start_ms) >= 600) {
      intake_stall_fault = true;
      stall_start_ms = 0;
    }
  } else {
    stall_start_ms = 0;
  }

  tennisbot::MotorOut drive_out{};
  ballboy::LaunchOut launch_out{};
  portENTER_CRITICAL(&g_ctrl_mux);
  g_ctrl.step(now, vbat, 0, rpm_est, exit_blocked, &drive_out, &launch_out, intake_stall_fault, intake_blocked);
  portEXIT_CRITICAL(&g_ctrl_mux);

  // 1. Drive motors (MDD3A IN1/IN2, 20 kHz silent PWM)
  write_mdd3a(0, 1, drive_out.left_pct);
  write_mdd3a(2, 3, drive_out.right_pct);

  // 2. Twin RS-390 pinch/toss motors on MDD10A (Sign-Magnitude PWM + DIR, 1 motor/ch!)
  const uint32_t dt_ms = (last_pinch_step_ms == 0) ? 10 : (now - last_pinch_step_ms);
  last_pinch_step_ms = now;
  const float vbat_scale = 12000.0f / static_cast<float>(vbat < 9500 ? 9500 : vbat);
  int8_t req_dir = 0;
  float target_pct = 0.0f;
  if (launch_out.intake_pull_cmd) {
    req_dir = -1;
    const float err = static_cast<float>(ballboy::proto::kFlywheelIntakeRpm) - static_cast<float>(rpm_est);
    const float pre_cmd = 18.0f * vbat_scale + err * 0.045f + pi_int;
    if (fabsf(slew_pct - (-pre_cmd)) <= 2.0f && pre_cmd > 12.0f && pre_cmd < 85.0f) {
      pi_int = constrain(pi_int + err * (dt_ms * 0.001f) * 0.06f, -15.0f, 30.0f);
    }
    target_pct = -constrain(18.0f * vbat_scale + err * 0.045f + pi_int, 12.0f, 85.0f);
  } else if (launch_out.flywheel_rpm_cmd > 0) {
    req_dir = +1;
    const float ff = ((static_cast<float>(launch_out.flywheel_rpm_cmd) * 100.0f) / 9500.0f) * vbat_scale;
    const float err = static_cast<float>(launch_out.flywheel_rpm_cmd) - static_cast<float>(rpm_est);
    const float pre_cmd = ff + err * 0.012f + pi_int;
    const bool not_slewing = (fabsf(slew_pct - pre_cmd) <= 2.0f);
    if (not_slewing && pre_cmd > 12.0f && pre_cmd < 99.0f) {
      pi_int = constrain(pi_int + err * (dt_ms * 0.001f) * 0.025f, -10.0f, 20.0f);
    }
    target_pct = constrain(ff + err * 0.012f + pi_int, 12.0f, 100.0f);
  } else {
    pi_int = 0.0f;
  }

  // Enforce 150 ms coast dead-time on direction reversal (persists across idle ticks until spun down!)
  if (req_dir != 0 && last_spin_dir != 0 && req_dir != last_spin_dir) {
    coast_until_ms = now + 150;
    slew_pct = 0.0f;
    pi_int = 0.0f;
    last_spin_dir = 0;
  }
  if (target_pct == 0.0f || now < coast_until_ms) {
    slew_pct = 0.0f;
    if (last_spin_dir != 0 && (now - last_spin_active_ms) >= 150 && rpm_est < 100) {
      last_spin_dir = 0;
    }
  } else {
    const float max_step = static_cast<float>(dt_ms) * (100.0f / 450.0f);
    if (target_pct > slew_pct + max_step) slew_pct += max_step;
    else if (target_pct < slew_pct - max_step) slew_pct -= max_step;
    else slew_pct = target_pct;
    last_spin_dir = req_dir;
    last_spin_active_ms = now;
  }
  const int8_t pinch_pct = static_cast<int8_t>(slew_pct);
  write_mdd10a(4, kPinPinchLDir, pinch_pct);
  write_mdd10a(5, kPinPinchRDir, static_cast<int8_t>(-pinch_pct));  // counter-rotating right wheel

  // 3. DS3235 180 deg tilt servo (calibrated around 1500 us neutral!) & MG90S gate (+75 deg clear swing!)
  uint16_t tilt_us = kTiltParkUs;
  if (launch_out.intake_pull_cmd) {
    tilt_us = kTiltPickupUs;
  } else if (launch_out.tilt_up_cmd) {
    tilt_us = kTiltLaunchUs;
  }
  write_servo_us(8, tilt_us);
  if (launch_out.gate_fire_pulse) {
    gate_pulse_until_ms = now + 260;
  }
  write_servo_us(9, (now < gate_pulse_until_ms) ? 1950 : 1100);
  digitalWrite(kPinFanMosfet, launch_out.fan_on ? HIGH : LOW);

  // 4. Notify BOTH base TELEM (6 bytes) and LAUNCH_TELEM (6 bytes) strictly at TX time (250 ms)
  if ((now - last_telem_ms) >= tennisbot::kTelemPeriodMs) {
    last_telem_ms = now;
    uint8_t base_buf[6];
    uint8_t launch_buf[6];
    portENTER_CRITICAL(&g_ctrl_mux);
    const tennisbot::TelemState bt = g_ctrl.safety().build_telemetry();
    tennisbot::SafetyController::encode_telemetry(bt, base_buf);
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

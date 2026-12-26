// OP-COURT POCKET Rev 7 ESP32-WROOM-32 NimBLE Firmware (Sub-$175 Full-Featured, 3S 18650 11.1V!)
//   - Drive: 2x DRV8871 (R_ILIM=29k -> 2.2A) for transverse direct-drive JGA25-370 12V 1000 RPM (0 bevels!)
//   - Pinch/Toss: 1x XY-160D dual 7A/15A MOSFET (ENA/ENB PWM + IN1/IN2 phase!) for 2x RS-390 (R>=1.4 Ω)
//   - Tilt: DS3218 180 deg 20kg (bounded 4-bar 5.01x -> 100 kg*cm, 843/1186/2158 us, 6V 5A buck!)
//   - Sled Feed: 1x DRV8871 (R_ILIM=120k -> 0.53A/~32N) + JGA25-370 300 RPM + 528 mm GT2 + KW11 (GPIO 35)!

#include <Arduino.h>
#include <NimBLEDevice.h>

#include "ballboy_actuator_loop.h"

namespace {

// Drive 2x DRV8871 pins (IN1/IN2, 2.2A limit, 20 kHz high-speed LEDC ch 0..3)
constexpr int kPinDriveLA = 25;
constexpr int kPinDriveLB = 26;
constexpr int kPinDriveRA = 27;
constexpr int kPinDriveRB = 14;

// Twin RS-390 XY-160D dual 7A/15A MOSFET pins (ENA/ENB PWM ch 4..5 + IN1/IN2 phase; motor B leads reversed!)
constexpr int kPinPinchLPwm = 13;  // XY-160D ENA
constexpr int kPinPinchLDir = 16;  // XY-160D IN1/IN3
constexpr int kPinPinchRPwm = 32;  // XY-160D ENB
constexpr int kPinPinchRDir = 33;  // XY-160D IN2/IN4 (complement of IN1/IN3!)

// Tilt Servo (50 Hz LS LEDC ch 8), Motorized Sled DRV8871 (20 kHz HS LEDC ch 6..7) & 5010 Fan MOSFET
constexpr int kPinTiltServo   = 17;  // DS3218 180 deg 20kg (843 / 1186 / 2158 us)
constexpr int kPinSledIn1     = 18;  // DRV8871 IN1 (fwd = HIGH, PWM)
constexpr int kPinSledIn2     = 4;   // DRV8871 IN2 (rev = HIGH, PWM; IN1=IN2=HIGH active brake!)
constexpr int kPinSledHomeSw  = 35;  // KW11 home limit switch (LOW = homed @ u=19 mm, ext 10k pullup)
constexpr int kPinFanMosfet   = 23;  // 5010 silent phone cooling fan MOSFET

// Sensors
constexpr int kPinIntakeIr = 22;
constexpr int kPinExitIr = 19;
constexpr int kPinTach = 21;        // 2 PPR optical/Hall tach on left pinch wheel
constexpr int kPinVbatAdc = 34;     // 56k / 10k divider -> Vbat = Vadc * 6.6 (14.6V -> 2.21V linear!)

// Rev 6.4/Rev 7 12m LED beacon, active piezo chirp & external PAUSE / CLEAR JAM chassis button (free GPIOs!)
constexpr int kPinStatusLed   = 5;   // 3-LED status bar driver (active HIGH)
constexpr int kPinPiezoBuzzer = 15;  // Active piezo chirp buzzer (active HIGH)
constexpr int kPinChassisBtn  = 36;  // External PAUSE / CLEAR JAM button (VP input-only, ext 10k pull-up, active LOW; avoids GPIO 35 sled home switch!)

#ifndef BALLBOY_PILOT_CRANK_KICKER
constexpr uint32_t kTachPpr = 2;
constexpr uint32_t kTachTimeoutUs = 100000UL;
#endif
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
ballboy::BallBoyActuatorLoop g_loop;
NimBLECharacteristic* g_telem_char = nullptr;
NimBLECharacteristic* g_launch_telem_char = nullptr;

#ifndef BALLBOY_PILOT_CRANK_KICKER
portMUX_TYPE g_tach_mux = portMUX_INITIALIZER_UNLOCKED;
volatile uint32_t g_last_tach_us = 0;
volatile uint32_t g_tach_period_us = 0;

bool poll_chassis_button_press(uint32_t now_ms) {
  static bool last_raw = false;
  static bool stable_pressed = false;
  static uint32_t last_change_ms = 0;
  const bool raw_pressed = (digitalRead(kPinChassisBtn) == LOW);
  if (raw_pressed != last_raw) {
    last_raw = raw_pressed;
    last_change_ms = now_ms;
  }
  if ((now_ms - last_change_ms) >= 35UL && raw_pressed != stable_pressed) {
    stable_pressed = raw_pressed;
    if (stable_pressed) return true;  // Short press edge
  }
  return false;
}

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
#endif

uint16_t read_vbat_mv() {
  // Calibrated ADC with 8-sample average + EMA to resolve the 10.2 V limp / 9.9 V cutoff band cleanly!
  static float vbat_ema = 0.0f;
  uint32_t sum_mv = 0;
  for (int i = 0; i < 8; ++i) {
    sum_mv += analogReadMilliVolts(kPinVbatAdc);
  }
#ifdef BALLBOY_PILOT_CRANK_KICKER
  constexpr float kVbatDividerScale = 5.0f;  // Off-the-shelf 25V voltage module (30k / 7.5k = 5:1)
#else
  constexpr float kVbatDividerScale = 6.6f;  // Rev 7.1 56k / 10k divider
#endif
  const float sample = (static_cast<float>(sum_mv) / 8.0f) * kVbatDividerScale;
  if (vbat_ema < 100.0f) vbat_ema = sample;
  else vbat_ema = vbat_ema * 0.85f + sample * 0.15f;
  return static_cast<uint16_t>(vbat_ema + 0.5f);
}

void write_drv8871(int ch_a, int ch_b, int8_t pct) {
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

void write_xy160d_pair(int8_t pct) {
  // XY-160D dual 7A/15A MOSFET H-bridge: write complementary IN1/IN2 phase ONCE for BOTH channels!
  // Wire Motor B leads physically reversed on XY-160D so both wheels counter-rotate outward for toss/roll!
  const int mag = (pct < 0) ? -pct : pct;
  const uint32_t duty = static_cast<uint32_t>((mag * 255) / 100);
  const bool rev = (pct < 0);
  if (mag == 0) {
    digitalWrite(kPinPinchLDir, LOW);
    digitalWrite(kPinPinchRDir, LOW);
  } else {
    digitalWrite(kPinPinchLDir, rev ? HIGH : LOW);
    digitalWrite(kPinPinchRDir, rev ? LOW : HIGH);
  }
  ledcWrite(4, duty);  // ENA (Left RS-390)
  ledcWrite(5, duty);  // ENB (Right RS-390, leads reversed)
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
  pinMode(kPinStatusLed, OUTPUT);
  digitalWrite(kPinStatusLed, LOW);
  pinMode(kPinPiezoBuzzer, OUTPUT);
  digitalWrite(kPinPiezoBuzzer, LOW);
  pinMode(kPinChassisBtn, INPUT);  // GPIO 36 (VP) has no internal pull-up; use external 10k to 3.3V
  pinMode(kPinPinchLDir, OUTPUT);
  pinMode(kPinPinchRDir, OUTPUT);
  digitalWrite(kPinPinchLDir, LOW);
  digitalWrite(kPinPinchRDir, LOW);
#ifndef BALLBOY_PILOT_CRANK_KICKER
  attachInterrupt(digitalPinToInterrupt(kPinTach), on_tach_edge, RISING);
#endif
  analogSetAttenuation(ADC_11db);

  // Drive DRV8871: HS LEDC ch 0..3
  const int drive_pins[4] = {kPinDriveLA, kPinDriveLB, kPinDriveRA, kPinDriveRB};
  for (int ch = 0; ch < 4; ++ch) {
    ledcSetup(ch, kMotorPwmHz, kMotorPwmBits);
    ledcAttachPin(drive_pins[ch], ch);
    ledcWrite(ch, 0);
  }
  // RS-390 XY-160D PWM pins: HS LEDC ch 4..5
  const int pinch_pwm_pins[2] = {kPinPinchLPwm, kPinPinchRPwm};
  for (int i = 0; i < 2; ++i) {
    ledcSetup(4 + i, kMotorPwmHz, kMotorPwmBits);
    ledcAttachPin(pinch_pwm_pins[i], 4 + i);
    ledcWrite(4 + i, 0);
  }
  // Tilt servo: LS LEDC ch 8 | Pilot #1C Crank-Slider Servo (ch 9) OR Rev 7.1 Motorized GT2 Sled (ch 6..7)
  ledcSetup(8, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinTiltServo, 8);
  write_servo_us(8, ballboy::kTiltParkUs);
#ifdef BALLBOY_PILOT_CRANK_KICKER
  ledcSetup(9, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinSledIn1, 9);
  write_servo_us(9, ballboy::kKickerRestUs);
#else
  ledcSetup(6, kMotorPwmHz, kMotorPwmBits);
  ledcAttachPin(kPinSledIn1, 6);
  ledcWrite(6, 0);
  ledcSetup(7, kMotorPwmHz, kMotorPwmBits);
  ledcAttachPin(kPinSledIn2, 7);
  ledcWrite(7, 0);
  pinMode(kPinSledHomeSw, INPUT);
#endif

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

  const uint32_t now = millis();
  uint16_t rpm_est = 0;
#ifndef BALLBOY_PILOT_CRANK_KICKER
  const uint32_t now_us = micros();
  portENTER_CRITICAL(&g_tach_mux);
  const uint32_t last_edge = g_last_tach_us;
  const uint32_t period_us = g_tach_period_us;
  portEXIT_CRITICAL(&g_tach_mux);

  if (last_edge != 0 && (now_us - last_edge) < kTachTimeoutUs && period_us > 0) {
    const uint32_t rpm_raw = 60000000UL / (period_us * kTachPpr);
    rpm_est = static_cast<uint16_t>(rpm_raw > 15000UL ? 15000UL : rpm_raw);
  }
#endif

  ballboy::ActuatorInputs in{};
  in.now_ms = now;
  in.vbat_mv = read_vbat_mv();
  in.rpm_est = rpm_est;
  in.intake_ir_blocked = (digitalRead(kPinIntakeIr) == LOW);
#ifdef BALLBOY_PILOT_CRANK_KICKER
  in.exit_ir_blocked = false;
  in.sled_homed = true;
  in.chassis_btn_pressed = false;
#else
  in.exit_ir_blocked = (digitalRead(kPinExitIr) == LOW);
  in.sled_homed = (digitalRead(kPinSledHomeSw) == LOW);
  in.chassis_btn_pressed = poll_chassis_button_press(now);
#endif

  const ballboy::ActuatorOutputs out = g_loop.step_locked(
      g_ctrl, in, []() { portENTER_CRITICAL(&g_ctrl_mux); },
      []() { portEXIT_CRITICAL(&g_ctrl_mux); });

  // Apply hardware outputs
  digitalWrite(kPinStatusLed, out.status_led_on ? HIGH : LOW);
  digitalWrite(kPinPiezoBuzzer, out.piezo_on ? HIGH : LOW);
  write_drv8871(0, 1, out.drive_out.left_pct);
  write_drv8871(2, 3, out.drive_out.right_pct);
  write_xy160d_pair(out.pinch_pct);
  write_servo_us(8, out.tilt_us);
#ifdef BALLBOY_PILOT_CRANK_KICKER
  write_servo_us(9, out.kicker_us);
#else
  ledcWrite(6, out.sled_in1);
  ledcWrite(7, out.sled_in2);
#endif
  digitalWrite(kPinFanMosfet, out.fan_on ? HIGH : LOW);

  // Notify BOTH base TELEM (6 bytes) and LAUNCH_TELEM (6 bytes) strictly at TX time (250 ms)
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

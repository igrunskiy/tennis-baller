// OP-COURT POCKET Rev 7 ESP32-WROOM-32 NimBLE Firmware (Sub-$175 Full-Featured, 3S 18650 11.1V!)
//   - Drive: 2x DRV8871 (R_ILIM=29k -> 2.2A) for transverse direct-drive JGA25-370 12V 1000 RPM (0 bevels!)
//   - Pinch/Toss: 1x XY-160D dual 7A/15A MOSFET (ENA/ENB PWM + IN1/IN2 phase!) for 2x RS-390 (R>=1.4 Ω)
//   - Tilt: DS3218 180 deg 20kg (bounded 4-bar 5.01x -> 100 kg*cm, 843/1186/2158 us, 6V 5A buck!)
//   - Sled Feed: 1x DRV8871 (R_ILIM=120k -> 0.53A/~32N) + JGA25-370 300 RPM + 528 mm GT2 + KW11 (GPIO 35)!

#include <Arduino.h>
#include <NimBLEDevice.h>

#include "ballboy_launcher_safety.h"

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

constexpr uint32_t kTachPpr = 2;
constexpr uint32_t kTachTimeoutUs = 100000UL;
constexpr int kMotorPwmHz = 20000;
constexpr int kMotorPwmBits = 8;
constexpr int kServoPwmHz = 50;
constexpr int kServoPwmBits = 16;

// Exact Rev 6.3 bounded DS3235 4-bar IK (5.01x @ -8 deg, horn X in [-114.1, -90.5]!):
constexpr uint16_t kTiltPickupUs = 843;   // -8 deg barrel -> -159.9 deg servo
constexpr uint16_t kTiltParkUs   = 1186;  //  0 deg barrel -> -129.1 deg servo
constexpr uint16_t kTiltLaunchUs = 2158;  // +26 deg barrel ->  -41.6 deg servo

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

// Rev 6.4 local physical feedback & chassis pause state
enum class FwBeacon : uint8_t { Ready = 0, TossWarn = 1, Intake = 2, Paused = 3, Jam = 4 };
bool g_chassis_paused = false;
uint32_t g_chirp_until_ms = 0;

void update_status_led(uint32_t now_ms, FwBeacon st) {
  bool on = false;
  switch (st) {
    case FwBeacon::Jam:      on = ((now_ms / 120UL) % 2UL) == 0; break;  // Fast strobe
    case FwBeacon::TossWarn: on = ((now_ms / 180UL) % 2UL) == 0; break;  // Pre-toss blink
    case FwBeacon::Paused:   on = ((now_ms / 500UL) % 2UL) == 0; break;  // Slow heartbeat
    case FwBeacon::Intake:   on = ((now_ms / 300UL) % 2UL) == 0; break;
    case FwBeacon::Ready:    on = true; break;
  }
  digitalWrite(kPinStatusLed, on ? HIGH : LOW);
}

void trigger_chirp(uint32_t now_ms, uint16_t dur_ms) {
  g_chirp_until_ms = now_ms + dur_ms;
}

void update_piezo_chirp(uint32_t now_ms) {
  digitalWrite(kPinPiezoBuzzer, (now_ms < g_chirp_until_ms) ? HIGH : LOW);
}

bool poll_chassis_button_press(uint32_t now_ms) {
  static bool last_raw = true;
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
  // Tilt servo: LS LEDC ch 8 | Motorized GT2 sled DRV8871: HS LEDC ch 6..7 | Home limit switch
  ledcSetup(8, kServoPwmHz, kServoPwmBits);
  ledcAttachPin(kPinTiltServo, 8);
  write_servo_us(8, kTiltParkUs);
  ledcSetup(6, kMotorPwmHz, kMotorPwmBits);
  ledcAttachPin(kPinSledIn1, 6);
  ledcWrite(6, 0);
  ledcSetup(7, kMotorPwmHz, kMotorPwmBits);
  ledcAttachPin(kPinSledIn2, 7);
  ledcWrite(7, 0);
  pinMode(kPinSledHomeSw, INPUT);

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

  // Bidirectional stall guard: > 600 ms with |slew_pct| > 40% (intake OR forward toss/roll!) and rpm < 200 -> latch jam & cut!
  bool intake_stall_fault = false;
  if (fabsf(slew_pct) > 40.0f && rpm_est < 200) {
    if (stall_start_ms == 0) stall_start_ms = now;
    else if ((now - stall_start_ms) >= 600) {
      intake_stall_fault = true;
      stall_start_ms = 0;
    }
  } else {
    stall_start_ms = 0;
  }

  static uint16_t tilt_us_now = kTiltParkUs;
  static uint16_t last_tilt_tgt = kTiltParkUs;
  const bool tilt_settled_in = (abs(static_cast<int>(tilt_us_now) - static_cast<int>(last_tilt_tgt)) <= 40);
  // Physical chassis button: short press clears jam_latched if active, else toggles safe pause
  if (poll_chassis_button_press(now)) {
    portENTER_CRITICAL(&g_ctrl_mux);
    const bool jam_now = (g_ctrl.build_launch_telem().status_flags & ballboy::proto::kLaunchStatusJam) != 0;
    if (jam_now) {
      const uint8_t clr[4] = {0, 0, 0, tennisbot::kCmdFlagEstopClear};
      g_ctrl.on_drive_cmd(clr, now);
      g_chassis_paused = false;
    } else {
      g_chassis_paused = !g_chassis_paused;
    }
    portEXIT_CRITICAL(&g_ctrl_mux);
    trigger_chirp(now, jam_now ? 80 : 140);
  }

  tennisbot::MotorOut drive_out{};
  ballboy::LaunchOut launch_out{};
  uint8_t launch_status = 0;
  portENTER_CRITICAL(&g_ctrl_mux);
  g_ctrl.step(now, vbat, 0, rpm_est, exit_blocked, &drive_out, &launch_out, intake_stall_fault, intake_blocked, tilt_settled_in);
  launch_status = g_ctrl.build_launch_telem().status_flags;
  portEXIT_CRITICAL(&g_ctrl_mux);

  if (g_chassis_paused) {
    drive_out.left_pct = 0;
    drive_out.right_pct = 0;
    launch_out.flywheel_rpm_cmd = 0;
    launch_out.intake_pull_cmd = false;
    launch_out.tilt_up_cmd = false;
    launch_out.gate_fire_pulse = false;
  }

  // Rev 6.4+ 12m LED status bar & non-blocking piezo chirp feedback
  static FwBeacon prev_beacon = FwBeacon::Ready;
  FwBeacon beacon = FwBeacon::Ready;
  if ((launch_status & ballboy::proto::kLaunchStatusJam) != 0) beacon = FwBeacon::Jam;
  else if (g_chassis_paused) beacon = FwBeacon::Paused;
  else if (launch_out.tilt_up_cmd || launch_out.flywheel_rpm_cmd > ballboy::proto::kFlywheelIntakeRpm) beacon = FwBeacon::TossWarn;
  else if (launch_out.intake_pull_cmd) beacon = FwBeacon::Intake;
  if (beacon != prev_beacon) {
    if (beacon == FwBeacon::Jam) trigger_chirp(now, 220);
    else if (beacon == FwBeacon::TossWarn) trigger_chirp(now, 90);
    else if (beacon == FwBeacon::Intake) trigger_chirp(now, 60);
    prev_beacon = beacon;
  }
  update_status_led(now, beacon);
  update_piezo_chirp(now);

  // 1. Drive motors (2x DRV8871 IN1/IN2, 2.2 A limit, 20 kHz silent PWM)
  write_drv8871(0, 1, drive_out.left_pct);
  write_drv8871(2, 3, drive_out.right_pct);

  // 2. Twin RS-390 pinch/toss motors on XY-160D dual 7A/15A MOSFET (single phase write, motor B leads reversed!)
  const uint32_t dt_ms = (last_pinch_step_ms == 0) ? 10 : (now - last_pinch_step_ms);
  last_pinch_step_ms = now;
  const float vbat_scale = 12000.0f / static_cast<float>(vbat < 9500 ? 9500 : vbat);
  const bool sled_homed = (digitalRead(kPinSledHomeSw) == LOW);
  int8_t req_dir = 0;
  float target_pct = 0.0f;
  if (launch_out.intake_pull_cmd && sled_homed) {
    req_dir = -1;
    const float err = static_cast<float>(ballboy::proto::kFlywheelIntakeRpm) - static_cast<float>(rpm_est);
    const float pre_cmd = 18.0f * vbat_scale + err * 0.045f + pi_int;
    if (fabsf(slew_pct - (-pre_cmd)) <= 2.0f && pre_cmd > 12.0f && pre_cmd < 85.0f) {
      pi_int = constrain(pi_int + err * (dt_ms * 0.001f) * 0.06f, -15.0f, 30.0f);
    }
    target_pct = -constrain(18.0f * vbat_scale + err * 0.045f + pi_int, 12.0f, 85.0f);
  } else if (launch_out.flywheel_rpm_cmd > 0 && !launch_out.intake_pull_cmd) {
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
  write_xy160d_pair(pinch_pct);

  // 3. Smooth DS3218 20kg 4-bar tilt slew (450 ms, zero boot jump, exact 843 / 1186 / 2158 us!)
  uint16_t tilt_tgt = kTiltParkUs;
  if (launch_out.intake_pull_cmd) tilt_tgt = kTiltPickupUs;
  else if (launch_out.tilt_up_cmd) tilt_tgt = kTiltLaunchUs;
  last_tilt_tgt = tilt_tgt;
  const int16_t max_us_step = static_cast<int16_t>((dt_ms * 1315UL) / 450UL);
  if (tilt_tgt > tilt_us_now + max_us_step) tilt_us_now += max_us_step;
  else if (tilt_tgt + max_us_step < tilt_us_now) tilt_us_now -= max_us_step;
  else tilt_us_now = tilt_tgt;
  write_servo_us(8, tilt_us_now);

  // 4. Motorized GT2 Indexed Pusher Sled (DRV8871, R_ILIM=120k -> ~0.53 A / ~32 N cap):
  //    Immediate E-STOP / disconnect / jam / limp cutoff! Pickup RS-390 intake gated on sled_homed!
  enum SledState { SLED_IDLE, SLED_ADVANCE, SLED_BRAKE, SLED_BACKOFF, SLED_HOMING };
  static SledState sled_st = SLED_IDLE;
  static uint32_t sled_t0 = 0;
  const bool sled_permitted = (launch_out.flywheel_rpm_cmd > 0) || launch_out.gate_open_for_pickup;
  if (!sled_permitted) {
    sled_st = SLED_IDLE;
  } else if (launch_out.gate_fire_pulse && sled_st == SLED_IDLE) {
    sled_st = SLED_ADVANCE;
    sled_t0 = now;
  } else if (launch_out.gate_open_for_pickup && !sled_homed && sled_st == SLED_IDLE) {
    sled_st = SLED_HOMING;
    sled_t0 = now;
  }
  uint8_t in1 = 0, in2 = 0;
  if (sled_st == SLED_ADVANCE) {
    in1 = 204; in2 = 0;  // 80% fwd (~0.160 m/s on 20T GT2 pulley, 1900 ms max stroke!)
    if (exit_blocked) { sled_st = SLED_BRAKE; sled_t0 = now; }
    else if ((now - sled_t0) >= 1900) { sled_st = SLED_IDLE; }  // SafetyController latches JAM at 1900 ms!
  } else if (sled_st == SLED_BRAKE) {
    in1 = 255; in2 = 255;  // Active dynamic brake (20 ms)
    if ((now - sled_t0) >= 20) { sled_st = SLED_BACKOFF; sled_t0 = now; }
  } else if (sled_st == SLED_BACKOFF) {
    in1 = 0; in2 = 102;  // 40% reverse (~75 ms = 6 mm anti-rattle backoff!)
    if (sled_homed || (now - sled_t0) >= 75) { sled_st = SLED_IDLE; }
  } else if (sled_st == SLED_HOMING) {
    in1 = 0; in2 = 160;
    if (sled_homed || (now - sled_t0) >= 1800) { sled_st = SLED_IDLE; }
  }
  ledcWrite(6, in1);
  ledcWrite(7, in2);
  // Gate RS-390 intake pull on sled_homed so balls never slam into retracting sled!
  if (launch_out.intake_pull_cmd && !sled_homed) {
    ledcWrite(4, 0);
    ledcWrite(5, 0);
  }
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

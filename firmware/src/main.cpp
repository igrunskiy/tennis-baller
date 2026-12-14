#include <Arduino.h>
#include <NimBLEDevice.h>
#include <Wire.h>

#ifndef TENNISBOT_HW_V8
#include <Adafruit_INA219.h>
#include <VL53L1X.h>
#endif

#include "tennisbot_protocol.h"
#include "tennisbot_safety.h"
#include "tennisbot_v9_hw.h"

using namespace tennisbot;

// =============================================================================
// TennisBot ESP32-WROOM-32 Firmware — V9-Compact-Peak (JSON v2.2) Default
// Build with -DTENNISBOT_HW_V8=1 for legacy V8.8 (TB6612 + 47k/10k divider).
// =============================================================================

// Drive: Cytron MDD3A (dual 3A cont / 5A peak, 20 kHz PWM/PWM)
constexpr int kPinDriveL1 = 25;
constexpr int kPinDriveL2 = 26;
constexpr int kPinDriveR1 = 27;
constexpr int kPinDriveR2 = 14;

#ifdef TENNISBOT_HW_V8
// Legacy V8.8 Intake: TB6612FNG bridged A+B
constexpr int kPinIntakePwm = 18;
constexpr int kPinIntakeIn1 = 19;
constexpr int kPinIntakeIn2 = 21;
constexpr float kDividerRatio = kV8DividerRatio;
constexpr uint8_t kBasketCap = kDefaultBasketCapacity;
#else
// V9-Compact-Peak Intake: 1x DRV8871 on regulated 12V bus (2.0A HW chop, 20 kHz PWM/PWM)
// Frees GPIO 21 for VL53L1X XSHUT_R with zero strapping-pin risk!
constexpr int kPinIntakeIn1 = 18;
constexpr int kPinIntakeIn2 = 19;
constexpr float kDividerRatio = kV9DividerRatio;
constexpr uint8_t kBasketCap = kV9BasketCapacity;

// Internal dry-box I2C (Wire): INA219 @ 0x40 (isolated from external nose ToF bus)
constexpr int kPinWireSda = 23;
constexpr int kPinWireScl = 4;

// External isolated I2C (Wire1 + 100 mA PPTC): 2x VL53L1X @ 0x30 (L) / 0x31 (R)
// Single-XSHUT boot enumeration: Left XSHUT tied HIGH (3.3V), Right XSHUT on GPIO 21.
constexpr int kPinWire1Sda = 15;
constexpr int kPinWire1Scl = 5;
constexpr int kPinTofXshutR = 21;

// HLK-LD2410C 24 GHz mmWave Radar (tucked flush inside 2.0 mm ASA brow fairing)
constexpr int kPinRadarRx = 16;   // ESP32 UART2 RX <- LD2410C TX
constexpr int kPinRadarTx = 17;   // ESP32 UART2 TX -> LD2410C RX
constexpr int kPinRadarOut = 13;  // Digital OUT hardware veto (HIGH = close obstacle <= 0.60 m)
#endif

// Bumper switches (KW11-3Z NC/NO active-LOW), Throat IR, VBAT ADC
constexpr int kPinSwLeftArm = 32;
constexpr int kPinSwRightArm = 33;
constexpr int kPinThroatIr = 22;
constexpr int kPinVbatAdc = 34;

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBenchMode = true;
#else
constexpr bool kUsbBenchMode = false;
#endif

static SafetyController g_safety(kUsbBenchMode, kBasketCap);
static NimBLECharacteristic* g_telem_char = nullptr;
static bool g_ble_connected = false;
static uint32_t g_last_telem_ms = 0;

#ifndef TENNISBOT_HW_V8
static Adafruit_INA219 g_ina219(kIna219Addr);
static bool g_ina219_ok = false;

static VL53L1X g_tof_l;
static VL53L1X g_tof_r;
static bool g_tof_l_ok = false;
static bool g_tof_r_ok = false;
static uint8_t g_tof_l_cm = 0;
static uint8_t g_tof_r_cm = 0;
#endif

// Cross-compatible LEDC helpers for ESP32 Arduino Core 2.x and 3.x
static void pwm_init(int pin, int ch) {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
  (void)ch;
  ledcAttach(pin, 20000, 8);
  ledcWrite(pin, 0);
#else
  ledcSetup(ch, 20000, 8);
  ledcAttachPin(pin, ch);
  ledcWrite(ch, 0);
#endif
}

static void pwm_write(int pin, int ch, int duty) {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
  (void)ch;
  ledcWrite(pin, duty);
#else
  (void)pin;
  ledcWrite(ch, duty);
#endif
}

// Dual-input PWM/PWM driver (used by both Cytron MDD3A drive channels and V9 DRV8871 intake)
static void write_pwm_bridge(int pin_a, int ch_a, int pin_b, int ch_b, int8_t pct) {
  const int pwm = (abs(pct) * 255) / 100;
  if (pct > 0) {
    pwm_write(pin_a, ch_a, pwm);
    pwm_write(pin_b, ch_b, 0);
  } else if (pct < 0) {
    pwm_write(pin_a, ch_a, 0);
    pwm_write(pin_b, ch_b, pwm);
  } else {
    pwm_write(pin_a, ch_a, 0);
    pwm_write(pin_b, ch_b, 0);
  }
}

#ifdef TENNISBOT_HW_V8
static void write_intake_tb6612(int8_t pct) {
  const int pwm = (abs(pct) * 255) / 100;
  if (pct > 0) {
    digitalWrite(kPinIntakeIn1, HIGH);
    digitalWrite(kPinIntakeIn2, LOW);
    pwm_write(kPinIntakePwm, 4, pwm);
  } else if (pct < 0) {
    digitalWrite(kPinIntakeIn1, LOW);
    digitalWrite(kPinIntakeIn2, HIGH);
    pwm_write(kPinIntakePwm, 4, pwm);
  } else {
    digitalWrite(kPinIntakeIn1, LOW);
    digitalWrite(kPinIntakeIn2, LOW);
    pwm_write(kPinIntakePwm, 4, 0);
  }
}
#endif

static uint16_t read_vbat_mv() {
  uint32_t acc = 0;
  for (int i = 0; i < 8; i++) {
    acc += analogReadMilliVolts(kPinVbatAdc);
  }
  return adc_mv_to_vbat_mv(acc / 8.0f, kDividerRatio);
}

#ifndef TENNISBOT_HW_V8
static void init_ld2410c_radar() {
  pinMode(kPinRadarOut, INPUT_PULLDOWN);
  Serial2.begin(kLd2410Baud, SERIAL_8N1, kPinRadarRx, kPinRadarTx);
  delay(50);

  // Configure 0.20 m fine-gate mode + 0.60 m (3-gate) digital OUT hardware veto
  Serial2.write(kLd2410CmdEnableConfig, sizeof(kLd2410CmdEnableConfig));
  delay(25);
  Serial2.write(kLd2410CmdSetFineGate020m, sizeof(kLd2410CmdSetFineGate020m));
  delay(25);
  Serial2.write(kLd2410CmdSetVeto060m, sizeof(kLd2410CmdSetVeto060m));
  delay(25);
  Serial2.write(kLd2410CmdEndConfig, sizeof(kLd2410CmdEndConfig));
  delay(25);
  while (Serial2.available() > 0) {
    (void)Serial2.read();
  }
}

static void init_ina219() {
  Wire.begin(kPinWireSda, kPinWireScl, 100000);
  Wire.setTimeOut(kI2cTimeoutMs);
  g_ina219_ok = g_ina219.begin(&Wire);
  if (g_ina219_ok) {
    g_ina219.setCalibration_32V_2A();
  }
}

static bool configure_single_vl53l1x(VL53L1X& dev, uint8_t new_addr) {
  dev.setBus(&Wire1);
  dev.setTimeout(kI2cTimeoutMs);
  if (!dev.init()) {
    return false;
  }
  dev.setAddress(new_addr);
  dev.setDistanceMode(VL53L1X::Short);
  dev.setROISize(4, 4);    // 15 deg narrow outdoor ROI
  dev.setROICenter(199);   // Optical center of 16x16 SPAD array
  dev.setMeasurementTimingBudget(33000);
  dev.startContinuous(50); // 20 Hz continuous non-blocking
  return true;
}

static void init_dual_tof_wire1() {
  // Single-XSHUT enumeration: hold Right sensor in reset so Left wakes alone at 0x29 -> 0x30,
  // then release Right so it wakes at 0x29 -> 0x31. Avoids ESP32 GPIO 2 / GPIO 12 strapping pins!
  pinMode(kPinTofXshutR, OUTPUT);
  digitalWrite(kPinTofXshutR, LOW);
  delay(10);

  Wire1.begin(kPinWire1Sda, kPinWire1Scl, 400000);
  Wire1.setTimeOut(kI2cTimeoutMs);

  g_tof_l_ok = configure_single_vl53l1x(g_tof_l, kTofLeftAddr);

  digitalWrite(kPinTofXshutR, HIGH);
  delay(15);
  g_tof_r_ok = configure_single_vl53l1x(g_tof_r, kTofRightAddr);
}

static void poll_dual_tof() {
  if (g_tof_l_ok && g_tof_l.dataReady()) {
    const uint16_t mm = g_tof_l.read(false);
    const bool ok = !g_tof_l.timeoutOccurred() &&
                    g_tof_l.ranging_data.range_status == VL53L1X::RangeValid;
    g_tof_l_cm = tof_mm_to_telem_cm(mm, ok);
  }
  if (g_tof_r_ok && g_tof_r.dataReady()) {
    const uint16_t mm = g_tof_r.read(false);
    const bool ok = !g_tof_r.timeoutOccurred() &&
                    g_tof_r.ranging_data.range_status == VL53L1X::RangeValid;
    g_tof_r_cm = tof_mm_to_telem_cm(mm, ok);
  }
}

static uint16_t read_ina219_ma() {
  if (!g_ina219_ok) return 0;
  const float ma = g_ina219.getCurrent_mA();
  if (!isfinite(ma) || ma <= 0.0f) return 0;
  return (ma >= 65535.0f) ? 65535 : static_cast<uint16_t>(ma);
}
#endif

class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* srv, ble_gap_conn_desc* desc) override {
    g_ble_connected = true;
    // Request fast 7.5-15 ms BLE connection interval for iOS low-jitter control (R14)
    srv->updateConnParams(desc->conn_handle, kConnIntervalMinUnits, kConnIntervalMaxUnits, 0, 200);
  }
  void onDisconnect(NimBLEServer*) override {
    g_ble_connected = false;
    g_safety.on_ble_disconnect();
    NimBLEDevice::startAdvertising();
  }
};

class CmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* ch) override {
    const std::string& val = ch->getValue();
    if (val.size() >= 4) {
      g_safety.on_ble_cmd(reinterpret_cast<const uint8_t*>(val.data()), millis());
    }
  }
};

void setup() {
  Serial.begin(115200);
  pinMode(kPinSwLeftArm, INPUT_PULLUP);
  pinMode(kPinSwRightArm, INPUT_PULLUP);
  pinMode(kPinThroatIr, INPUT_PULLUP);
  analogSetPinAttenuation(kPinVbatAdc, ADC_11db);

  // 20 kHz quiet PWM channels (Core 2.x and 3.x compatible)
#ifdef TENNISBOT_HW_V8
  pinMode(kPinIntakeIn1, OUTPUT);
  pinMode(kPinIntakeIn2, OUTPUT);
  const int pins[5] = {kPinDriveL1, kPinDriveL2, kPinDriveR1, kPinDriveR2, kPinIntakePwm};
  for (int ch = 0; ch < 5; ch++) {
    pwm_init(pins[ch], ch);
  }
#else
  const int pins[6] = {
      kPinDriveL1, kPinDriveL2, kPinDriveR1, kPinDriveR2, kPinIntakeIn1, kPinIntakeIn2};
  for (int ch = 0; ch < 6; ch++) {
    pwm_init(pins[ch], ch);
  }

  // Boot-time 18V / 4S 12.8V LiFePO4 / 3S LiPo pack auto-detection (82k/10k divider: >15.2V=18V, >12.75V=LiFePO4 10.8/11.4V, else 3S 9.9/10.5V)
  g_safety.configure_battery_pack(read_vbat_mv());

  init_ld2410c_radar();
  init_ina219();
  init_dual_tof_wire1();
#endif

  NimBLEDevice::init(kDeviceName);
  auto* server = NimBLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());

  auto* svc = server->createService(kServiceUuid);
  auto* cmd_char = svc->createCharacteristic(
      kCmdUuid, NIMBLE_PROPERTY::WRITE_NR | NIMBLE_PROPERTY::WRITE);
  cmd_char->setCallbacks(new CmdCallbacks());

  g_telem_char = svc->createCharacteristic(kTelemUuid, NIMBLE_PROPERTY::NOTIFY);

  auto* ver_char = svc->createCharacteristic(kProtoVerUuid, NIMBLE_PROPERTY::READ);
  uint8_t ver = kProtocolVersion;
  ver_char->setValue(&ver, 1);

  svc->start();
  auto* adv = NimBLEDevice::getAdvertising();
  adv->addServiceUUID(kServiceUuid);
  adv->start();
}

void loop() {
  const uint32_t now = millis();
  uint8_t sw = 0;
  if (digitalRead(kPinSwLeftArm) == LOW) sw |= kSwLeftArm;
  if (digitalRead(kPinSwRightArm) == LOW) sw |= kSwRightArm;
  if (digitalRead(kPinThroatIr) == LOW) sw |= kSwThroatIr;

  uint16_t intake_ma = 0;
  uint16_t total_ma = 0;
#ifndef TENNISBOT_HW_V8
  // No-Lift V9 deletes basket switch (kSwBasketOrStandOpen stays 0).
  // HLK-LD2410C digital OUT hardware veto -> kSwRadarClose (instant forward cut, reverse allowed)
  if (digitalRead(kPinRadarOut) == HIGH) sw |= kSwRadarClose;

  // Non-blocking sensor polls (10 ms I2C timeouts guarantee 100 Hz safety loop never stalls)
  poll_dual_tof();
#ifdef TENNISBOT_INA219_MAIN_BUS
  // Optional 0.05-ohm main 12V bus shunt: feeds 5500 mA virtual drive bump without false 1800 mA intake stalls
  total_ma = static_cast<uint16_t>(min<uint32_t>(65535u, static_cast<uint32_t>(read_ina219_ma()) * 2u));
#else
  // Default stock 0.1-ohm INA219 on DRV8871 intake rail (0..3.2 A): feeds leaf-on-IR (<1200 mA) & stall (>=1800 mA)
  intake_ma = read_ina219_ma();
#endif
#endif

  const uint16_t vbat_mv = read_vbat_mv();
  const MotorOut out = g_safety.step(now, vbat_mv, sw, intake_ma, total_ma);

  write_pwm_bridge(kPinDriveL1, 0, kPinDriveL2, 1, out.left_pct);
  write_pwm_bridge(kPinDriveR1, 2, kPinDriveR2, 3, out.right_pct);
#ifdef TENNISBOT_HW_V8
  write_intake_tb6612(out.intake_pct);
#else
  write_pwm_bridge(kPinIntakeIn1, 4, kPinIntakeIn2, 5, out.intake_pct);
#endif

  const uint32_t since_telem = now - g_last_telem_ms;
  const bool send_periodic = since_telem >= kTelemPeriodMs;
  const bool send_urgent = g_safety.has_urgent_telem() && since_telem >= 25;
  if (g_ble_connected && (send_periodic || send_urgent)) {
    g_last_telem_ms = now;
    const TelemState ts = g_safety.build_telemetry();
#ifndef TENNISBOT_HW_V8
    if (g_tof_l_ok || g_tof_r_ok) {
      uint8_t buf[8];
      SafetyController::encode_telemetry_with_tof(ts, g_tof_l_cm, g_tof_r_cm, buf);
      g_telem_char->setValue(buf, sizeof(buf));
    } else {
      uint8_t buf[6];
      SafetyController::encode_telemetry(ts, buf);
      g_telem_char->setValue(buf, sizeof(buf));
    }
#else
    uint8_t buf[6];
    SafetyController::encode_telemetry(ts, buf);
    g_telem_char->setValue(buf, sizeof(buf));
#endif
    g_telem_char->notify();
  }
  delay(10);
}

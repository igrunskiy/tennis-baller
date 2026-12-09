#include <Arduino.h>
#include <NimBLEDevice.h>

#include "tennisbot_protocol.h"
#include "tennisbot_safety.h"

using namespace tennisbot;

// Pin map (aligned with memory/long-term/architecture.md & V8 flighted-belt single intake motor)
constexpr int kPinDriveL1 = 25;
constexpr int kPinDriveL2 = 26;
constexpr int kPinDriveR1 = 27;
constexpr int kPinDriveR2 = 14;

// TB6612FNG bridged A+B for single JGA25-370 150 RPM V8 belt motor (matches architecture.md pin map)
constexpr int kPinIntakePwm = 18;
constexpr int kPinIntakeIn1 = 19;
constexpr int kPinIntakeIn2 = 21;

constexpr int kPinSwLeftArm = 32;
constexpr int kPinSwRightArm = 33;
constexpr int kPinThroatIr = 22;
constexpr int kPinVbatAdc = 34;

// 47k / 10k resistor divider -> 12.6 V maps to 2.21 V (inside ESP32 ADC1 linear band)
constexpr float kDividerRatio = (47.0f + 10.0f) / 10.0f;

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBenchMode = true;
#else
constexpr bool kUsbBenchMode = false;
#endif

static SafetyController g_safety(kUsbBenchMode);
static NimBLECharacteristic* g_telem_char = nullptr;
static bool g_ble_connected = false;
static uint32_t g_last_telem_ms = 0;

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

static void write_mdd3a_channel(int pin_a, int ch_a, int pin_b, int ch_b, int8_t pct) {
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

static uint16_t read_vbat_mv() {
  uint32_t acc = 0;
  for (int i = 0; i < 8; i++) {
    acc += analogReadMilliVolts(kPinVbatAdc);
  }
  const float pin_mv = acc / 8.0f;
  return static_cast<uint16_t>(pin_mv * kDividerRatio);
}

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
  pinMode(kPinIntakeIn1, OUTPUT);
  pinMode(kPinIntakeIn2, OUTPUT);
  analogSetPinAttenuation(kPinVbatAdc, ADC_11db);

  // 20 kHz quiet PWM channels (Core 2.x and 3.x compatible)
  const int pins[5] = {kPinDriveL1, kPinDriveL2, kPinDriveR1, kPinDriveR2, kPinIntakePwm};
  for (int ch = 0; ch < 5; ch++) {
    pwm_init(pins[ch], ch);
  }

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

  const uint16_t vbat_mv = read_vbat_mv();
  const MotorOut out = g_safety.step(now, vbat_mv, sw);

  write_mdd3a_channel(kPinDriveL1, 0, kPinDriveL2, 1, out.left_pct);
  write_mdd3a_channel(kPinDriveR1, 2, kPinDriveR2, 3, out.right_pct);
  write_intake_tb6612(out.intake_pct);

  const uint32_t since_telem = now - g_last_telem_ms;
  const bool send_periodic = since_telem >= kTelemPeriodMs;
  const bool send_urgent = g_safety.has_urgent_telem() && since_telem >= 25;
  if (g_ble_connected && (send_periodic || send_urgent)) {
    g_last_telem_ms = now;
    uint8_t buf[6];
    SafetyController::encode_telemetry(g_safety.build_telemetry(), buf);
    g_telem_char->setValue(buf, sizeof(buf));
    g_telem_char->notify();
  }
  delay(10);
}

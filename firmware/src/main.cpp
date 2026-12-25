#include <Arduino.h>
#include <NimBLEDevice.h>
#include <Wire.h>

#ifndef TENNISBOT_HW_V8
#include <Adafruit_INA219.h>
#include <VL53L1X.h>
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
#include <driver/pulse_cnt.h>
#else
#include <driver/pcnt.h>
#endif
#endif

#include "tennisbot_protocol.h"
#include "tennisbot_safety.h"
#include "tennisbot_v9_hw.h"
#ifdef TENNISBOT_DRIVE_VESC
#include "tennisbot_vesc.h"
#endif

using namespace tennisbot;

// =============================================================================
// TennisBot ESP32-WROOM-32 Firmware — V10-Low-Fixed v5.1 Rev Z11 Default
// Build flags:
//   -DTENNISBOT_DRIVE_VESC=1 Quiet BLDC hub wheels via Dual Mini VESC (UART2 GPIO 16/17)
//   -DTENNISBOT_MVP_DAY1=1   Legacy brushed Cytron MDD3A + single-phase Hall MVP
//   -DTENNISBOT_USB_BENCH=1  USB bench mode (disables VBAT LVC)
//   -DTENNISBOT_HW_V8=1      Legacy V8.8 (TB6612 + 47k/10k divider)
// =============================================================================

#ifndef TENNISBOT_DRIVE_VESC
// Legacy brushed drive: Cytron MDD3A (dual 3A cont / 5A peak, 20 kHz PWM/PWM)
constexpr int kPinDriveL1 = 25;
constexpr int kPinDriveL2 = 26;
constexpr int kPinDriveR1 = 27;
constexpr int kPinDriveR2 = 14;
#endif

#ifdef TENNISBOT_HW_V8
// Legacy V8.8 Intake: TB6612FNG bridged A+B
constexpr int kPinIntakePwm = 18;
constexpr int kPinIntakeIn1 = 19;
constexpr int kPinIntakeIn2 = 21;
constexpr float kDividerRatio = kV8DividerRatio;
constexpr uint8_t kBasketCap = kDefaultBasketCapacity;
#else
// V9/V10 Intake: 1x DRV8871 on regulated 12V / native 12.8V bus (2.0A HW chop, 20 kHz PWM/PWM)
// Frees GPIO 21 for VL53L1X XSHUT_R with zero strapping-pin risk!
constexpr int kPinIntakeIn1 = 18;
constexpr int kPinIntakeIn2 = 19;
constexpr float kDividerRatio = kV9DividerRatio;
constexpr uint8_t kBasketCap = kV10BasketCapacity;

// Internal dry-box I2C (Wire): INA219 @ 0x40 + BNO085 @ 0x4A (isolated from external nose ToF bus)
constexpr int kPinWireSda = 23;
constexpr int kPinWireScl = 4;

// External isolated I2C (Wire1 + 100 mA PPTC): 2x VL53L1X @ 0x30/0x31 + PCA9546A 0x70 (2x AS5600)
// Single-XSHUT boot enumeration: Left XSHUT tied HIGH (3.3V), Right XSHUT on GPIO 21.
constexpr int kPinWire1Sda = 15;
constexpr int kPinWire1Scl = 5;
constexpr int kPinTofXshutR = 21;

// HLK-LD2410C 24 GHz mmWave Radar (tucked flush inside 2.0 mm ASA brow fairing)
#ifdef TENNISBOT_DRIVE_VESC
// Rev Z11: VESC owns UART2 (GPIO 16/17); LD2410C moves cleanly to UART1 on freed Cytron pins (GPIO 25/26).
constexpr int kPinRadarRx = kPinRadarRxVescMode;  // GPIO 25 RX <- LD2410C TX
constexpr int kPinRadarTx = kPinRadarTxVescMode;  // GPIO 26 TX -> LD2410C RX
static HardwareSerial& g_radar_serial = Serial1;
#else
constexpr int kPinRadarRx = 16;   // ESP32 UART2 RX <- LD2410C TX
constexpr int kPinRadarTx = 17;   // ESP32 UART2 TX -> LD2410C RX
static HardwareSerial& g_radar_serial = Serial2;
#endif
constexpr int kPinRadarOut = 13;  // Digital OUT hardware veto (HIGH = close obstacle <= 0.60 m)
#endif

// Bumper switches (Rev Z16 KW11-3Z wired NC to GND -> HIGH = hit or broken wire fail-safe!)
constexpr int kPinSwLeftArm = 32;
constexpr int kPinSwRightArm = 33;
constexpr int kPinThroatIr = 22;
constexpr int kPinVbatAdc = 34;
#ifdef TENNISBOT_KW11_NC
constexpr int kKw11ActiveLevel = HIGH;
#else
constexpr int kKw11ActiveLevel = LOW;
#endif
#ifdef TENNISBOT_DRIVE_VESC
// Rev Z16: ESP32-switched 5V USB-C phone-charging buck EN (freed from deleted Cytron MDD3A).
// Defaults LOW while actively sweeping/hunting (-35-40% phone heat); 5010 fan stays ON via logic buck!
constexpr int kPinUsbChargeEn = 27;
#endif

#ifdef TENNISBOT_USB_BENCH
constexpr bool kUsbBenchMode = true;
#else
constexpr bool kUsbBenchMode = false;
#endif

static SafetyController g_safety(kUsbBenchMode, kBasketCap);
// Cross-core spinlock guarding g_safety between Core 0 (NimBLE callbacks) and Core 1 (loop()).
static portMUX_TYPE g_safety_mux = portMUX_INITIALIZER_UNLOCKED;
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
static Ld2410Parser g_ld2410;

// V10-Low-Fixed v5.1 Rev Z11 / Rev R:
//   - Rev Z11 (TENNISBOT_DRIVE_VESC): Dual Mini VESC FOC on UART2 (GPIO 16/17) + true 2-direction 90-CPR Hall tach
//   - Legacy MDD3A: Single-phase Hall PCNT (GPIO 36/39) + WheelVelocityPI
#ifdef TENNISBOT_DRIVE_VESC
static VescDualDriver g_vesc(kVescRightCanId, /*invert_left=*/false, /*invert_right=*/true);
#else
static WheelEncoderTracker g_enc;
static WheelVelocityPI g_vel_pi;
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
static pcnt_unit_handle_t g_pcnt_left = nullptr;
static pcnt_unit_handle_t g_pcnt_right = nullptr;
#endif
#endif
static DriveSlewLimiter g_drive_slew;
static RevRWingFlexTracker g_wing_flex;
static bool g_wing_mux_ok = false;
static bool g_bno085_ok = false;
static int8_t g_applied_left_pct = 0;
static int8_t g_applied_right_pct = 0;
static uint32_t g_last_loop_ms = 0;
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
static bool ld2410c_send_cmd_ack(const uint8_t* cmd, size_t len, uint32_t timeout_ms = 120) {
  while (g_radar_serial.available() > 0) {
    (void)g_radar_serial.read();
  }
  g_radar_serial.write(cmd, len);
  const uint32_t start = millis();
  uint8_t hdr[4] = {0, 0, 0, 0};
  while ((millis() - start) < timeout_ms) {
    while (g_radar_serial.available() > 0) {
      hdr[0] = hdr[1];
      hdr[1] = hdr[2];
      hdr[2] = hdr[3];
      hdr[3] = static_cast<uint8_t>(g_radar_serial.read());
      if (hdr[0] == 0xFD && hdr[1] == 0xFC && hdr[2] == 0xFB && hdr[3] == 0xFA) {
        delay(5);
        while (g_radar_serial.available() > 0) {
          (void)g_radar_serial.read();
        }
        return true;
      }
    }
    delay(2);
  }
  return false;
}

static void init_ld2410c_radar() {
  pinMode(kPinRadarOut, INPUT_PULLDOWN);
  g_radar_serial.begin(kLd2410Baud, SERIAL_8N1, kPinRadarRx, kPinRadarTx);
  delay(100);  // Allow HLK-LD2410C cold-boot stabilization

  // Configure 0.20 m fine-gate mode + 0.60 m (3-gate) digital OUT hardware veto with ACK retry
  for (int attempt = 0; attempt < 3; ++attempt) {
    if (ld2410c_send_cmd_ack(kLd2410CmdEnableConfig, sizeof(kLd2410CmdEnableConfig))) {
      (void)ld2410c_send_cmd_ack(kLd2410CmdSetFineGate020m, sizeof(kLd2410CmdSetFineGate020m));
      (void)ld2410c_send_cmd_ack(kLd2410CmdSetVeto060m, sizeof(kLd2410CmdSetVeto060m));
      (void)ld2410c_send_cmd_ack(kLd2410CmdEndConfig, sizeof(kLd2410CmdEndConfig));
      break;
    }
    delay(50);
  }
  while (g_radar_serial.available() > 0) {
    (void)g_radar_serial.read();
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

// V10-Low-Fixed v5.1 Rev R: PCA9546A (0x70) on Wire1 isolates ONLY 2x AS5600 (0x36):
// CH0 = Left wing (0x01), CH1 = Right wing (0x02). 2x VL53L1X stay DIRECT on Wire1.
static bool select_wing_mux_ch(uint8_t ch_mask) {
  Wire1.beginTransmission(kV10WingMuxPca9546aAddr);
  Wire1.write(ch_mask);
  return Wire1.endTransmission() == 0;
}

static bool read_as5600_raw12(uint8_t ch_mask, uint16_t& out_raw12) {
  if (!select_wing_mux_ch(ch_mask)) return false;
  // AS5600 RAW_ANGLE registers: 0x0C (MSB 11:8) and 0x0D (LSB 7:0)
  Wire1.beginTransmission(kV10WingAs5600Addr);
  Wire1.write(static_cast<uint8_t>(0x0C));
  if (Wire1.endTransmission(false) != 0) {
    (void)select_wing_mux_ch(0x00);
    return false;
  }
  const uint8_t got = Wire1.requestFrom(kV10WingAs5600Addr, static_cast<uint8_t>(2));
  if (got != 2) {
    (void)select_wing_mux_ch(0x00);
    return false;
  }
  const uint16_t msb = static_cast<uint16_t>(Wire1.read()) & 0x0Fu;
  const uint16_t lsb = static_cast<uint16_t>(Wire1.read());
  out_raw12 = static_cast<uint16_t>((msb << 8) | lsb);
  (void)select_wing_mux_ch(0x00);  // Deselect mux so Wire1 stays isolated for direct VL53L1X reads
  return true;
}

static void init_rev_r_wing_flex_wire1() {
  // Boot reset PCA9546A register to 0x00 (gracefully skips if unpopulated on Rev Q/Day-1 boards)
  g_wing_mux_ok = select_wing_mux_ch(0x00);
  if (!g_wing_mux_ok) return;
  uint16_t raw_l = 0, raw_r = 0;
  const bool ok_l = read_as5600_raw12(kV10WingMuxChLeft, raw_l);
  const bool ok_r = read_as5600_raw12(kV10WingMuxChRight, raw_r);
  g_wing_flex.tare_left(raw_l, ok_l);
  g_wing_flex.tare_right(raw_r, ok_r);
}

static void poll_rev_r_wing_flex() {
  if (!g_wing_mux_ok) return;
  uint16_t raw_l = 0, raw_r = 0;
  const bool ok_l = read_as5600_raw12(kV10WingMuxChLeft, raw_l);
  const bool ok_r = read_as5600_raw12(kV10WingMuxChRight, raw_r);
  g_wing_flex.update_left(raw_l, ok_l);
  g_wing_flex.update_right(raw_r, ok_r);
}

// Internal Wire0 (GPIO 23/4) BNO085 9-DoF IMU presence probe (0x4A alongside INA219 0x40)
static void init_bno085_wire0() {
  Wire.beginTransmission(kV10ImuBno085Addr);
  g_bno085_ok = (Wire.endTransmission() == 0);
}

static uint16_t read_ina219_ma() {
  if (!g_ina219_ok) return 0;
  const float ma = g_ina219.getCurrent_mA();
  if (!isfinite(ma) || ma <= 0.0f) return 0;
  return (ma >= 65535.0f) ? 65535 : static_cast<uint16_t>(ma);
}

#ifdef TENNISBOT_DRIVE_VESC
// Rev Z11 Dual Mini VESC UART2 (GPIO 16 RX / GPIO 17 TX @ 115200 baud)
static void init_vesc_uart2() {
  Serial2.begin(kVescBaud, SERIAL_8N1, kPinVescRx, kPinVescTx);
  delay(20);
  while (Serial2.available() > 0) {
    (void)Serial2.read();
  }
}
#else
// V10-Low-Fixed v3.2 Option A Hall wheel encoders: ESP32 hardware PCNT on GPIO 36 (VP) & 39 (VN).
// Both pins are input-only with external 10 kOhm pull-ups to 3.3 V; 10-12.5 us hardware glitch
// filter rejects 20 kHz motor PWM EMI while passing max ~935 Hz Hall pulses with >80x margin.
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
static void init_single_pcnt(int pin, pcnt_unit_handle_t& out_unit) {
  pinMode(pin, INPUT);
  pcnt_unit_config_t ucfg = {};
  ucfg.high_limit = 30000;
  ucfg.low_limit = -30000;
  if (pcnt_new_unit(&ucfg, &out_unit) != ESP_OK) {
    out_unit = nullptr;
    return;
  }
  pcnt_glitch_filter_config_t fcfg = {};
  fcfg.max_glitch_ns = 10000;  // 10 us glitch rejection
  pcnt_unit_set_glitch_filter(out_unit, &fcfg);

  pcnt_chan_config_t ccfg = {};
  ccfg.edge_gpio_num = pin;
  ccfg.level_gpio_num = -1;
  pcnt_channel_handle_t chan = nullptr;
  if (pcnt_new_channel(out_unit, &ccfg, &chan) == ESP_OK) {
    pcnt_channel_set_edge_action(
        chan, PCNT_CHANNEL_EDGE_ACTION_INCREASE, PCNT_CHANNEL_EDGE_ACTION_HOLD);
  }
  pcnt_unit_enable(out_unit);
  pcnt_unit_clear_count(out_unit);
  pcnt_unit_start(out_unit);
}

static uint16_t drain_single_pcnt(pcnt_unit_handle_t unit) {
  if (!unit) return 0;
  int cnt = 0;
  pcnt_unit_get_count(unit, &cnt);
  pcnt_unit_clear_count(unit);
  return cnt > 0 ? static_cast<uint16_t>(cnt) : 0;
}

static void init_wheel_encoders_pcnt() {
  init_single_pcnt(kPinEncLeftA, g_pcnt_left);
  init_single_pcnt(kPinEncRightA, g_pcnt_right);
}

static void drain_wheel_encoders_pcnt(uint16_t& raw_l, uint16_t& raw_r) {
  raw_l = drain_single_pcnt(g_pcnt_left);
  raw_r = drain_single_pcnt(g_pcnt_right);
}
#else
static void init_single_pcnt(int pin, pcnt_unit_t unit) {
  pinMode(pin, INPUT);
  pcnt_config_t cfg = {};
  cfg.pulse_gpio_num = pin;
  cfg.ctrl_gpio_num = PCNT_PIN_NOT_USED;
  cfg.channel = PCNT_CHANNEL_0;
  cfg.unit = unit;
  cfg.pos_mode = PCNT_COUNT_INC;
  cfg.neg_mode = PCNT_COUNT_DIS;
  cfg.lctrl_mode = PCNT_MODE_KEEP;
  cfg.hctrl_mode = PCNT_MODE_KEEP;
  cfg.counter_h_lim = 30000;
  cfg.counter_l_lim = -30000;
  pcnt_unit_config(&cfg);
  pcnt_set_filter_value(unit, 1000);  // ~12.5 us glitch filter @ 80 MHz APB
  pcnt_filter_enable(unit);
  pcnt_counter_pause(unit);
  pcnt_counter_clear(unit);
  pcnt_counter_resume(unit);
}

static uint16_t drain_single_pcnt(pcnt_unit_t unit) {
  int16_t cnt = 0;
  pcnt_get_counter_value(unit, &cnt);
  pcnt_counter_clear(unit);
  return cnt > 0 ? static_cast<uint16_t>(cnt) : 0;
}

static void init_wheel_encoders_pcnt() {
  init_single_pcnt(kPinEncLeftA, PCNT_UNIT_0);
  init_single_pcnt(kPinEncRightA, PCNT_UNIT_1);
}

static void drain_wheel_encoders_pcnt(uint16_t& raw_l, uint16_t& raw_r) {
  raw_l = drain_single_pcnt(PCNT_UNIT_0);
  raw_r = drain_single_pcnt(PCNT_UNIT_1);
}
#endif
#endif
#endif

class ServerCallbacks : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer* srv, ble_gap_conn_desc* desc) override {
    g_ble_connected = true;
    // Request fast 7.5-15 ms BLE connection interval for iOS low-jitter control (R14)
    srv->updateConnParams(desc->conn_handle, kConnIntervalMinUnits, kConnIntervalMaxUnits, 0, 200);
  }
  void onDisconnect(NimBLEServer*) override {
    g_ble_connected = false;
    taskENTER_CRITICAL(&g_safety_mux);
    g_safety.on_ble_disconnect();
    taskEXIT_CRITICAL(&g_safety_mux);
#ifndef TENNISBOT_HW_V8
#ifndef TENNISBOT_DRIVE_VESC
    g_vel_pi.reset();
    g_drive_slew.reset();
#endif
    g_applied_left_pct = 0;
    g_applied_right_pct = 0;
#endif
    NimBLEDevice::startAdvertising();
  }
};

class CmdCallbacks : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* ch) override {
    const std::string& val = ch->getValue();
    if (val.size() >= 4) {
      const uint32_t ts = millis();
      taskENTER_CRITICAL(&g_safety_mux);
      g_safety.on_ble_cmd(reinterpret_cast<const uint8_t*>(val.data()), ts);
      taskEXIT_CRITICAL(&g_safety_mux);
    }
  }
};

void setup() {
  Serial.begin(115200);
#ifndef TENNISBOT_MVP_DAY1
  pinMode(kPinSwLeftArm, INPUT_PULLUP);
  pinMode(kPinSwRightArm, INPUT_PULLUP);
  pinMode(kPinThroatIr, INPUT_PULLUP);
#endif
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
#ifdef TENNISBOT_DRIVE_VESC
  // Rev Z15: DRV8871 reversible 25GA-370 intake uses 20 kHz PWM on GPIO 18/19;
  // Dual Mini VESC drives silent hubs over UART2; USB-C charging buck EN (GPIO 27) defaults OFF in sun.
  pinMode(kPinUsbChargeEn, OUTPUT);
  digitalWrite(kPinUsbChargeEn, LOW);
  pwm_init(kPinIntakeIn1, 4);
  pwm_init(kPinIntakeIn2, 5);
  init_vesc_uart2();
  g_safety.set_drive_bump_ma(12000);
#else
  const int pins[6] = {
      kPinDriveL1, kPinDriveL2, kPinDriveR1, kPinDriveR2, kPinIntakeIn1, kPinIntakeIn2};
  for (int ch = 0; ch < 6; ch++) {
    pwm_init(pins[ch], ch);
  }
  init_wheel_encoders_pcnt();
#endif

  // Boot-time 18V / 4S 12.8V LiFePO4 / 3S LiPo pack auto-detection (82k/10k divider: >15.2V=18V, >12.75V=LiFePO4 10.8/11.4V, else 3S 9.9/10.5V)
#ifdef TENNISBOT_BATT_3S_LIPO
  g_safety.configure_battery_pack(read_vbat_mv(), false);
#else
  g_safety.configure_battery_pack(read_vbat_mv(), true);
#endif
#ifdef TENNISBOT_DRIVE_VESC
  // Rev Z16: 5 s LiFePO4 LVC anti-chatter hold & lean 4-sensor stack (no VL53L1X/AS5600)
  g_safety.set_lvc_recover_hold_ms(5000);
  g_safety.set_tof_installed(false);
#endif

  init_ld2410c_radar();
#ifndef TENNISBOT_MVP_DAY1
  init_ina219();
  init_bno085_wire0();
#ifndef TENNISBOT_REV_Z15_NO_WIRE1
  init_dual_tof_wire1();
  init_rev_r_wing_flex_wire1();
#endif
#endif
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
#ifndef TENNISBOT_MVP_DAY1
  if (digitalRead(kPinSwLeftArm) == kKw11ActiveLevel) sw |= kSwLeftArm;
  if (digitalRead(kPinSwRightArm) == kKw11ActiveLevel) sw |= kSwRightArm;
  if (digitalRead(kPinThroatIr) == LOW) sw |= kSwThroatIr;
#endif

  uint16_t intake_ma = 0;
  uint16_t total_ma = 0;
  bool enc_stall_bump = false;
#ifndef TENNISBOT_HW_V8
  const uint32_t dt_ms = (g_last_loop_ms == 0) ? 10 : (now - g_last_loop_ms);
  g_last_loop_ms = now;

#ifdef TENNISBOT_DRIVE_VESC
  // Drain Dual Mini VESC UART2 telemetry (true 2-direction 90-CPR Hall tach + motor current)
  while (Serial2.available() > 0) {
    g_vesc.feed_rx_byte(static_cast<uint8_t>(Serial2.read()), now);
  }
  enc_stall_bump = g_vesc.wheel_stalled();
  total_ma = g_vesc.total_motor_current_ma();
#else
  // Drain hardware PCNT wheel encoder counts and attribute signed direction from previous motor drive
  uint16_t raw_l = 0;
  uint16_t raw_r = 0;
  drain_wheel_encoders_pcnt(raw_l, raw_r);
  g_enc.update(now, raw_l, raw_r, g_applied_left_pct, g_applied_right_pct);
  enc_stall_bump = g_enc.wheel_stalled();
#endif

  // No-Lift V9/V10 deletes basket switch (kSwBasketOrStandOpen stays 0).
  // HLK-LD2410C UART live distance parser + GPIO-13 hardware fallback
  while (g_radar_serial.available() > 0) {
    g_ld2410.feed(static_cast<uint8_t>(g_radar_serial.read()), now);
  }
  const bool radar_uart_live = g_ld2410.is_live(now);
  const uint16_t radar_dist_cm = g_ld2410.distance_cm(now);
  if (digitalRead(kPinRadarOut) == HIGH || (radar_uart_live && radar_dist_cm > 0 && radar_dist_cm <= 60)) {
    sw |= kSwRadarClose;
  }

#ifndef TENNISBOT_MVP_DAY1
#ifndef TENNISBOT_REV_Z15_NO_WIRE1
  // Legacy V10 Wire1 polls (disabled in Rev Z15 where VL53L1X + AS5600/PCA9546A are deleted)
  poll_dual_tof();
  poll_rev_r_wing_flex();
#endif
#ifdef TENNISBOT_INA219_MAIN_BUS
  // Optional 0.05-ohm main 12V bus shunt: feeds virtual drive bump without false 1800 mA intake stalls
  total_ma = static_cast<uint16_t>(min<uint32_t>(65535u, static_cast<uint32_t>(read_ina219_ma()) * 2u));
#else
  // Default stock 0.1-ohm INA219 on DRV8871 intake rail (0..3.2 A): feeds v5.0 ball counter, leaf-on-IR & stall (>=1800 mA)
  intake_ma = read_ina219_ma();
#endif
#endif
#endif

  const uint16_t vbat_mv = read_vbat_mv();
  MotorOut out{};
  bool safety_hard_stop = false;
  taskENTER_CRITICAL(&g_safety_mux);
#ifndef TENNISBOT_HW_V8
  out = g_safety.step(
      now, vbat_mv, sw, intake_ma, total_ma, enc_stall_bump,
      radar_dist_cm, g_tof_l_cm, g_tof_r_cm, radar_uart_live,
      g_ld2410.is_closing(now));
#else
  out = g_safety.step(now, vbat_mv, sw, intake_ma, total_ma, enc_stall_bump);
#endif
  safety_hard_stop = g_safety.is_hard_safety_stop();
  taskEXIT_CRITICAL(&g_safety_mux);

#ifdef TENNISBOT_HW_V8
  write_pwm_bridge(kPinDriveL1, 0, kPinDriveL2, 1, out.left_pct);
  write_pwm_bridge(kPinDriveR1, 2, kPinDriveR2, 3, out.right_pct);
  write_intake_tb6612(out.intake_pct);
#elif defined(TENNISBOT_DRIVE_VESC)
  // Rev Z15: SafetyController owns drive slew (no double slew lag). Emergency 8 A brake fires
  // ONLY on actual safety faults or VESC fault codes; normal pauses use smooth 4 A active brake.
  const bool vesc_fault = g_vesc.any_vesc_fault();
  const bool hard_stop = safety_hard_stop || vesc_fault;
  g_applied_left_pct = vesc_fault ? 0 : out.left_pct;
  g_applied_right_pct = vesc_fault ? 0 : out.right_pct;
  const int8_t eff_intake_pct = vesc_fault ? 0 : out.intake_pct;

  uint8_t vesc_tx[32];
  const size_t drive_len = g_vesc.build_drive_frames(
      g_applied_left_pct, g_applied_right_pct, hard_stop, now, vesc_tx, sizeof(vesc_tx));
  if (drive_len > 0) {
    Serial2.write(vesc_tx, drive_len);
  }
  uint8_t vesc_poll[16];
  const size_t poll_len = g_vesc.build_next_poll_frame(now, vesc_poll, sizeof(vesc_poll));
  if (poll_len > 0) {
    Serial2.write(vesc_poll, poll_len);
  }
  write_pwm_bridge(kPinIntakeIn1, 4, kPinIntakeIn2, 5, eff_intake_pct);
  // Rev Z16 thermal protection: pause USB-C charging while actively sweeping/hunting (-35-40% phone heat);
  // 5010 cooling fan runs continuously off the separate always-on 5V logic buck!
  const bool is_idle_resting =
      (g_applied_left_pct == 0 && g_applied_right_pct == 0 && eff_intake_pct == 0);
  digitalWrite(kPinUsbChargeEn, is_idle_resting ? HIGH : LOW);
#else
  // Legacy MDD3A: Closed-loop velocity PI trim + 200 ms accel / 50 ms brake PWM slew ramp
  const bool enc_live = g_enc.has_encoder_feedback();
  const int8_t pi_l = g_vel_pi.step_channel(
      out.left_pct, g_enc.last_signed_left(), dt_ms, enc_live, enc_stall_bump, true);
  const int8_t pi_r = g_vel_pi.step_channel(
      out.right_pct, g_enc.last_signed_right(), dt_ms, enc_live, enc_stall_bump, false);
  const bool safety_cut = safety_hard_stop || (out.left_pct == 0 && out.right_pct == 0 && out.intake_pct == 0);
  g_drive_slew.step(pi_l, pi_r, dt_ms, safety_cut, g_applied_left_pct, g_applied_right_pct);

  write_pwm_bridge(kPinDriveL1, 0, kPinDriveL2, 1, g_applied_left_pct);
  write_pwm_bridge(kPinDriveR1, 2, kPinDriveR2, 3, g_applied_right_pct);
  write_pwm_bridge(kPinIntakeIn1, 4, kPinIntakeIn2, 5, out.intake_pct);
#endif

  const uint32_t since_telem = now - g_last_telem_ms;
  const bool send_periodic = since_telem >= kTelemPeriodMs;
  bool urgent_pending = false;
  taskENTER_CRITICAL(&g_safety_mux);
  urgent_pending = g_safety.has_urgent_telem();
  taskEXIT_CRITICAL(&g_safety_mux);
  const bool send_urgent = urgent_pending && since_telem >= 25;
  if (g_ble_connected && (send_periodic || send_urgent)) {
    g_last_telem_ms = now;
    TelemState ts{};
    taskENTER_CRITICAL(&g_safety_mux);
    ts = g_safety.build_telemetry();
    taskEXIT_CRITICAL(&g_safety_mux);
#ifndef TENNISBOT_HW_V8
    int16_t enc_dl = 0;
    int16_t enc_dr = 0;
#ifdef TENNISBOT_DRIVE_VESC
    g_vesc.consume_telem_deltas(enc_dl, enc_dr);
    const bool send_12b = g_vesc.has_feedback();
#else
    g_enc.consume_telem_deltas(enc_dl, enc_dr);
#ifdef TENNISBOT_MVP_DAY1
    const bool send_12b = true;
#else
    const bool send_12b = g_enc.has_encoder_feedback();
#endif
#endif
    if (g_wing_flex.any_present()) {
      uint8_t buf[kTelemLenRevR];
      SafetyController::encode_telemetry_rev_r(
          ts, g_tof_l_cm, g_tof_r_cm, enc_dl, enc_dr,
          g_wing_flex.left_halfdeg(), g_wing_flex.right_halfdeg(), buf);
      g_telem_char->setValue(buf, sizeof(buf));
    } else if (send_12b) {
      uint8_t buf[kTelemLenV32];
      SafetyController::encode_telemetry_with_tof_and_enc(
          ts, g_tof_l_cm, g_tof_r_cm, enc_dl, enc_dr, buf);
      g_telem_char->setValue(buf, sizeof(buf));
    } else if (g_tof_l_ok || g_tof_r_ok) {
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

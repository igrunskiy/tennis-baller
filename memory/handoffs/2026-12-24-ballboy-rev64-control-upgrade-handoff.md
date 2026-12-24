# Software → Hardware Handoff: OP-COURT POCKET Rev 6.4 Control & 12m Feedback Upgrade (+$10.50 Net)

**Date:** 2026-12-24  
**Status:** Software & Firmware **DONE & VERIFIED** (`17/17` C++ brain, `7/7` firmware safety, Flutter tests, `sync_ballboy_spec.py --check`) — ready for Hardware BOM & rear-lid / shield-lip update.  
**Scope:** `ballboy/` (`OP-COURT POCKET Rev 6.4` Option A — LOCKED)

---

## 1. Why This Upgrade Matters
Design Lead + Tennis Expert audit caught 4 court-breaking control traps in Rev 6.4:
1. **Docked-Phone Paradox:** The phone is bolted behind the `4.0 mm` Lexan shield `12 m` away — players cannot tap **"Clear Jam"** on the screen during a match.
2. **Pocket Shutter Clicker Fails:** Fights 2 balls in sweaty pockets, fails in pocketless skirts/leggings, sleeps after 3–5 min, and single/double/long-press morse code mis-fires mid-match.
3. **Match-Mode Hand-Wave False Triggers:** Fixed in C++ (`allow_visual_wave = false` default, Practice-only).
4. **12-Meter Feedback Without Overheating Phone:** Default docked screen is now **Cool Dimmed** (keeps phone cool in `95°F` sun!) paired with a bright top **3-LED status bar + 85 dB piezo chirp** readable/audible from `12–15 m`.

---

## 2. BOM Delta (`+$10.50` Net: `~$318 → ~$328`)

| Change | Item | Est. Cost | Placement / Mounting |
|---|---|---:|---|
| **REMOVE** | Generic `$7` Bluetooth camera shutter fob (`Volume Up` HID) | **`-$7.00`** | Replaced by 2-button wrist band |
| **ADD** | **`OP-BAND` 2-Button BLE Wrist Remote** (non-dominant wrist/sweatband; raised yellow dot = `BALL`, recessed orange bar = `CLEAR` / hold `0.8 s` = `FREEZE`) | **`+$12.00`** | Silicone strap / 3D-printed TPU sweatband clip (`< 10 g`) |
| **ADD** | **3-LED WS2812B NeoPixel Bar** (5 V, diffused) | **`+$3.00`** | Clips onto top lip of `phone_shield_frame_rev6` facing court |
| **ADD** | **5 V 85 dB Active Piezo Buzzer** | **`+$1.50`** | Inside `pod_lid_u` vent |
| **ADD** | **12 mm Waterproof Chassis Push-Button** (`PAUSE / CLEAR JAM`) | **`+$1.00`** | Rear `pod_lid_u` next to main power rocker (zero need to unbolt Lexan shield!) |
| **Net Delta** | | **`+$10.50`** | |

---

## 3. Locked ESP32 Pinout (Already Wired in `ballboy/firmware/src/main.cpp`)
Verified zero conflict with existing Rev 7 GPIOs (`4, 13, 14, 16, 17, 18, 19, 21, 22, 23, 25, 26, 27, 32, 33, 34, 35`):
- **`GPIO 5`** (`kPinStatusLed`, OUTPUT) → 3-LED status bar (`Ready` / `TossWarn` / `Scooping` / `Paused` / `Jam`)
- **`GPIO 15`** (`kPinPiezoBuzzer`, OUTPUT) → 5 V 85 dB active piezo chirp (short non-blocking launch/stop/jam alerts)
- **`GPIO 36` (`VP`)** (`kPinChassisBtn`, INPUT, active-LOW w/ external `10 kΩ` pull-up to `3.3 V`) → Physical `PAUSE / CLEAR JAM` button (clears `jam_latched` or toggles safe pause; avoids `GPIO 35` `KW11` sled home limit switch!)

---

## 4. Hardware Action Requested
1. Add a `12 mm` mounting hole on rear `pod_lid_u` for the physical `PAUSE / CLEAR JAM` button (`GPIO 36` / `VP`).
2. Add a small snap/clip ledge on the top lip of the phone holder for the 3-LED status bar (`GPIO 5`) + wire channel for piezo (`GPIO 15`).
3. Update `ballboy/docs/BOM_SHOPPING_LIST.md` (`-$7` pocket shutter → `+$17.50` wrist band + LED bar + piezo + chassis button = `+$10.50` net).

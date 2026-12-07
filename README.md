<h1 align="center">ESP32 Local Flash</h1>

<p align="center">
  <em>A self-contained offline ESP32 flasher that runs from a USB stick, with no install, no admin rights and no internet.</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/runtime-powershell-5391fe?style=flat-square&labelColor=0a0a0a&logo=powershell&logoColor=white">
  <img src="https://img.shields.io/badge/chip-esp32-e7352c?style=flat-square&labelColor=0a0a0a">
  <img src="https://img.shields.io/badge/mode-offline-8a8a8a?style=flat-square&labelColor=0a0a0a">
  <img src="https://img.shields.io/badge/install-none%20needed-3fb950?style=flat-square&labelColor=0a0a0a">
</p>

---

A self-contained, **offline** flashing environment for ESP32 boards (including ESP32
OLED boards such as Heltec WiFi Kit 32, TTGO/LilyGO T-Display, and a plain ESP32 with
an SSD1306 module).

* No installation, no admin rights, no internet.
* Runs from this folder on any Windows 10/11 PC — copy it to a USB stick or a share.
* Everything it needs is already inside `tools\`.

## Use it

1. Plug the ESP32 into USB with a **data** cable (many cheap cables are charge-only).
2. Double-click **`FLASH.bat`**.
3. Pick `1` (Flash firmware) and follow the prompts.

The script finds the COM port, identifies the chip, works out the flash layout and
writes the firmware.

## Put firmware here

Drop your compiled `.bin` file(s) into a sub-folder of `firmware\`, e.g.

```
firmware\oled-clock\oled-clock.ino.bin
firmware\weather-display\merged.bin
```

Both common layouts are detected automatically:

* **one `.bin`** (a merged / combined image) → written at `0x0`
* **Arduino/ESP-IDF set** (`bootloader.bin`, `partitions.bin`, `boot_app0.bin`, app)
  → written at the correct offsets for the detected chip

Anything unusual: add a `flash.txt` next to the bins. See `firmware\README.txt`.

## Menu

| | |
|---|---|
| 1 | Flash firmware |
| 2 | Flash firmware, erasing the chip first (use when a board misbehaves) |
| 3 | Serial monitor — watch `Serial.println()` output; Ctrl+R resets the board |
| 4 | Board info — chip type, MAC address, flash size |
| 5 | List serial ports |
| 6 | Flash at 115200 baud — slower but more reliable on long or poor cables |
| 7 | Erase the whole chip |
| 8 | Back up the current flash to `backups\` before overwriting it |

## What's in here

```
FLASH.bat              the only thing you need to double-click
scripts\               PowerShell that drives esptool
tools\esptool.exe      Espressif esptool v5.4.0, standalone build (see tools\LICENSE)
firmware\              your .bin files go here
backups\               flash dumps from menu option 8
logs\                  a log of every operation
drivers\               notes on USB-serial drivers (the one thing that can need admin)
TROUBLESHOOTING.md     read this when something does not work
```

## Moving it to another PC

Copy the **whole folder**. Nothing is stored outside it and nothing is written to the
registry, so it works from a USB stick, a network share, or `Downloads`.

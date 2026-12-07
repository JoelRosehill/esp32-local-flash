# Troubleshooting

## No COM port appears (menu option 5 shows nothing)

In order of likelihood:

1. **Charge-only USB cable.** Very common. Swap for a cable you know does data.
2. **The USB-serial driver is missing.** See `drivers\README.txt`. This is the one
   part of the process that can need admin rights on a locked-down PC.
3. Try a different USB port, preferably one directly on the PC rather than on a hub.
4. Check Device Manager (`devmgmt.msc`, opens without admin). An unknown device with
   a yellow warning triangle means a driver problem; no new device appearing at all
   means a cable or power problem.

## "Failed to connect to ESP32" / "No serial data received"

The board is there but is not entering the bootloader.

* **Manual bootloader entry:** hold **BOOT** (sometimes labelled `IO0` or `FLASH`),
  tap **EN** (sometimes `RST`), release **BOOT**. Then flash immediately.
* Close anything else using the port — the Arduino IDE serial monitor, PuTTY, or
  another copy of this monitor window.
* If the board browns out during flashing it drops the connection. Some boards need
  an external supply or the battery jumper set correctly.

## Flashing starts, then fails part-way

* Use menu option **6** (115200 baud). High baud rates fail on long or poor cables.
* Use menu option **2** (erase first) — leftover partition data can break a new layout.
* Try a shorter cable or a different port.

## "A fatal error occurred: MD5 of file does not match data in flash"

Usually a failing flash chip or an unstable supply. Erase (option 7), then flash again
at 115200. If it repeats on the same board but not on another, the board is at fault.

## The board flashes fine but shows nothing on the OLED

Not a flashing problem. Check that the firmware matches the board's OLED pins and I2C
address — Heltec boards typically need the OLED reset pin driven high first, and the
address is `0x3C` for most SSD1306 modules.

## The monitor shows garbage characters

Wrong baud rate. Most ESP32 sketches use `115200`; the ESP8266 ROM bootloader prints
its first lines at `74880`.

## Windows blocked the script

Right-click `FLASH.bat` → Properties → tick **Unblock** → OK. This happens when the
folder arrived as a downloaded zip. No admin rights needed.

## Using the raw tool

`tools\esptool.exe` is the standard Espressif tool and can be run directly from a
terminal in this folder, for example:

```
tools\esptool.exe --port COM5 --baud 115200 write-flash 0x0 firmware\mine\merged.bin
```

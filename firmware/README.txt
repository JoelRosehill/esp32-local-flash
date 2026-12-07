PUT YOUR FIRMWARE HERE
======================

Make one sub-folder per project and put its .bin file(s) inside, for example:

  firmware\oled-clock\oled-clock.ino.bin
  firmware\weather\merged.bin

The flasher works out what to do automatically:

  * ONE .bin file (or one named merged / combined / full / factory)
      -> written to address 0x0, treated as a complete merged image

  * The standard Arduino / ESP-IDF set
      bootloader.bin      -> 0x1000 on ESP32 and ESP32-S2, 0x0 on S3/C3/C6/C2/H2
      partitions.bin      -> 0x8000
      boot_app0.bin       -> 0xe000
      <your sketch>.bin   -> 0x10000
    The bootloader address is chosen from the chip the flasher detects, so you do not
    have to care which ESP32 variant you have.


WHERE TO GET THESE FILES
------------------------

Arduino IDE:   Sketch -> Export Compiled Binary. The .bin files appear next to your
               .ino file (or in a build\ sub-folder). Copy the whole set here.

PlatformIO:    .pio\build\<env>\firmware.bin, plus bootloader.bin and partitions.bin
               in the same folder.

ESP-IDF:       build\<project>.bin, build\bootloader\bootloader.bin and
               build\partition_table\partition-table.bin

Vendor or GitHub release downloads: usually a single merged .bin - just drop it into
a folder of its own.


WHEN AUTO-DETECTION IS NOT ENOUGH
---------------------------------

Add a file named  flash.txt  in the project folder. Lines are "offset file", and a few
settings can be given at the top. Everything after # is a comment.

  # flash.txt - example
  chip       = esp32        # optional, otherwise auto-detected
  baud       = 460800       # optional
  flash_mode = dio          # optional
  flash_freq = 40m          # optional
  flash_size = detect       # optional

  0x1000   bootloader.bin
  0x8000   partitions.bin
  0xe000   boot_app0.bin
  0x10000  my-sketch.bin
  0x290000 spiffs.bin

A flash.txt always wins over auto-detection, so it is the right place for SPIFFS or
LittleFS images and for any custom partition layout.

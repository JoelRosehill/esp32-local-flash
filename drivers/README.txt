USB-SERIAL DRIVERS
==================

This flashing environment needs no installation - but Windows does need a driver for
the USB-serial chip on your ESP32 board. That driver install is the one step that can
require admin rights.

The good news first:

* ESP32-S2 / S3 / C3 / C6 boards with NATIVE USB use the built-in Windows CDC driver.
  Nothing to install, ever.
* Windows 10 and 11 ship with, or fetch through Windows Update, the drivers for
  CP2102 (Silicon Labs) and CH343 / CH9102. Most modern boards just work when plugged
  into a PC that has been online.

If a board still shows up as an unknown device:

1. Look at the chip next to the USB socket on the board:
     CP2102 / CP2104 -> Silicon Labs CP210x VCP driver
     CH340 / CH341   -> WCH CH341SER driver
     CH9102 / CH343  -> WCH CH343SER driver
     FT232           -> FTDI VCP driver
2. Install that driver from the vendor. This needs admin rights on most PCs, so
   whoever administers the machine may have to do it once.
3. To keep this folder as self-sufficient as possible, you can park the driver
   installers here in drivers\ so they are on hand - but the installs themselves
   still prompt for admin.

To see what Windows makes of the board: press Win+R, type  devmgmt.msc  and press
Enter. Device Manager opens without admin rights. Look under "Ports (COM & LPT)" for
your board, and under "Other devices" for anything with a yellow warning triangle.

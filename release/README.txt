Chromatic AidKit - easy flasher
===============================

Unofficial custom firmware for the ModRetro Chromatic: save states, force DMG
mode and a custom DMG palette. Project page:
https://github.com/andrea-i/chromatic_aidkit_firmware

Everything needed is in this folder; nothing else has to be installed.
Flashing takes about two minutes. Your settings are kept.

DISCLAIMER: flashing modified firmware is at your own risk. The Chromatic has
proven very hard to brick, and the official ModRetro MR Updater
(https://modretro.com/pages/downloads) can restore the stock firmware at any
time.


Before you start
----------------
- Remove the cartridge. The Chromatic only shows up on USB without one.
- Use a USB data cable (some cables only charge).
- Extract the whole zip first; do not run the flasher from inside the zip.


Windows
-------
1. Double-click flash.bat and follow the prompts.
2. The first time, if the Chromatic's USB-JTAG has no driver yet, the flasher
   opens Zadig: pick "GWU2X", make sure "WinUSB" is selected, click
   "Install Driver", then close Zadig. If you have used the Gowin Programmer
   or the ModRetro MR Updater before, this step is usually skipped.
If Windows SmartScreen warns about flash.bat, click "More info" > "Run anyway".


macOS
-----
1. Right-click flash.command and choose Open, then Open again
   (it is not signed, so a plain double-click is refused the first time).
2. Follow the prompts in the Terminal window.


Linux
-----
1. Open a terminal in this folder and run:   bash flash.sh
2. The first time, it installs udev rules (60-chromatic-aidkit.rules) so the
   Chromatic can be used without root; this asks for your sudo password.


What the flasher does
---------------------
1. Checks the firmware files against SHA256SUMS.
2. Writes the FPGA firmware (firmware/fpga.fs) over the Chromatic's USB-JTAG
   with openFPGALoader.
3. Asks you to switch the Chromatic OFF and ON, so the new FPGA starts.
4. Writes the MCU firmware (bootloader, partition table, app) over the
   Chromatic's serial port with esptool. Settings stored on the MCU are kept.
5. When done: switch the Chromatic OFF, ON and OFF again, then insert a
   cartridge.

Options (Windows: flash.bat -FpgaOnly / -McuOnly / -Port COM5;
         macOS/Linux: ./flash.sh --fpga-only / --mcu-only / --port /dev/ttyACM0)
let you redo a single step, e.g. if the MCU step failed.


Troubleshooting
---------------
- "Chromatic not found": no cartridge, switched ON, data cable, try another
  USB port (avoid hubs).
- MCU step fails: switch the Chromatic OFF and ON (no cartridge) and run the
  flasher again with the MCU-only option.
- To go back to the stock firmware: use the ModRetro MR Updater.


Included tools and licenses
---------------------------
- openFPGALoader (Apache-2.0), https://github.com/trabucayre/openFPGALoader,
  built with libusb (LGPL-2.1, https://github.com/libusb/libusb) and zlib.
- esptool (GPL-2.0), https://github.com/espressif/esptool
- Zadig, Windows only (GPL-3.0), https://zadig.akeo.ie
- The AidKit firmware is GPL-3.0; its source is on the project page.
License texts are in the licenses folder.

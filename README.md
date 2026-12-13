# Chromatic AidKit

Unofficial custom firmware for the ModRetro Chromatic, made to help with the amazing library of Game Boy games, which often lacked save functionality.

It adds a single save state slot, with no need to mod your device with an SD card. It also adds a force DMG mode and a custom DMG palette editor.

> **Disclaimer:** I've flashed this firmware many times during development, even with broken builds, and the Chromatic has proven very hard to brick: it can be restored at any time with the official ModRetro firmware flashing application. That said, flashing modified firmware is at your own risk, and I am not responsible for your device in any way.

## Building and flashing

Each submodule's README covers its toolchain setup in full. In short:

**FPGA**: Gowin FPGA Designer 1.9.12 (a free license from Gowin is required). Build with `gw_sh build.tcl` from `oss-chromatic-console-fpga/esp32t`, or open `evt1_x2.gprj` in the IDE. Flash `evt1_x2.fs` with the Gowin Programmer or `openFPGALoader` over the Chromatic's USB port.

**MCU**: ESP-IDF v5.3, target `esp32`. Build and flash from `oss-chromatic-console-mcu` with `idf.py -p <PORT> flash`.

1. Flash the FPGA first, then the MCU.
2. After flashing, power-cycle the console. Switch it Off, then On, then Off.
3. Insert the cartridge.

## Credits and license

- [ModRetro](https://modretro.com/) for the open-source Chromatic FPGA and MCU firmware this builds on.
- The [Game Boy MiSTer core](https://github.com/MiSTer-devel/Gameboy_MiSTer) and its contributors, including the save state support that AidKit's FPGA save states are adapted from.

Both firmware components are licensed under the GNU General Public License v3.0; see the `LICENSE` file in each submodule.

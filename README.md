# Chromatic AidKit

Chromatic AidKit is an unofficial set of firmware enhancements for the ModRetro Chromatic handheld. It adds save states, a forced DMG (original Game Boy) mode and a custom DMG palette editor to the console's open-source FPGA and MCU firmware.

This project is not affiliated with or endorsed by ModRetro. Flashing modified firmware is at your own risk.

## Features

### Save states
- One save state slot, stored in the MCU's internal flash and protected by CRC-32.
- The complete machine state is captured: CPU, timers, video, sound, link port, work/video/high RAM, OAM, CGB palettes, the cartridge battery RAM and the mapper registers.
- Supported mappers: MBC1, MBC2, MBC3 (without RTC) and MBC5. Carts with other mappers are refused.
- A state is tied to the cartridge it was made with. Loading it with a different game shows WRONG GAME.
- **SAVE STATE** and **LOAD STATE** are on the HOME tab of the menu. Loading asks for confirmation, since it also rewrites the cartridge's battery save.
- Hotkeys with the menu closed: **MENU + SELECT** saves and **MENU + START** loads (a tap is enough).
- A small on-screen indicator shows the progress: amber while busy, green when done, red on error.

### Force DMG mode
- A **FORCE DMG MODE** toggle in the System tab makes every cartridge start as on an original Game Boy. Dual-mode (Game Boy Color compatible) games then run in monochrome with the GB palettes.
- The setting takes effect at the next game start or reset.

### Custom DMG palette
- A 16th palette, **CUSTOM**, next to the stock DMG palettes.
- When CUSTOM is the selected palette, a CUSTOM tab appears in the menu, with an R/G/B editor for each of the four shades.
- The palette is saved in the MCU's settings and kept across power cycles.

## Repository layout

The firmware lives in two git submodules, forked from ModRetro's open-source repositories:

| Directory | Contents | Version |
|---|---|---|
| [`oss-chromatic-console-fpga`](oss-chromatic-console-fpga) | FPGA design (Gowin GW5A-25A), based on the Game Boy MiSTer core | v18.15 |
| [`oss-chromatic-console-mcu`](oss-chromatic-console-mcu) | ESP32 MCU firmware: menu, settings, save state storage | v0.14.0 |

The two halves depend on each other: the MCU's save state and Force DMG features need the matching FPGA build.

Clone with submodules (the FPGA repository has a nested MiSTer submodule):

```bash
git clone --recursive <repository URL>
# or, in an existing clone:
git submodule update --init --recursive
```

## Building and flashing

Each submodule's README covers its toolchain setup in full. In short:

**FPGA**: Gowin FPGA Designer 1.9.12 (a free license from Gowin is required). Build with `gw_sh build.tcl` from `oss-chromatic-console-fpga/esp32t`, or open `evt1_x2.gprj` in the IDE. Flash `evt1_x2.fs` with the Gowin Programmer or `openFPGALoader` over the Chromatic's USB port.

**MCU**: ESP-IDF v5.3, target `esp32`. Build and flash from `oss-chromatic-console-mcu` with `idf.py -p <PORT> flash`.

Notes:
- **Flash the FPGA first.** The MCU's USB serial port is a bridge inside the FPGA, so MCU flashing goes through it.
- **The first MCU install must be a full flash** (`idf.py flash`), because the partition table gains a `savestate` partition. Existing settings are kept. Later updates can use `idf.py app-flash`, which keeps the stored save state.
- USB flashing only works when the console is powered on without a cartridge inserted.
- Power-cycle the console after flashing.

## Credits and license

- [ModRetro](https://modretro.com/) for the open-source Chromatic FPGA and MCU firmware this builds on.
- The [Game Boy MiSTer core](https://github.com/MiSTer-devel/Gameboy_MiSTer) and its contributors, including the save state support that AidKit's FPGA save states are adapted from.

Both firmware components are licensed under the GNU General Public License v3.0; see the `LICENSE` file in each submodule.

# Chromatic AidKit

<p align="center">
  <img src="images/chromatic-force-dmg.png" width="400" alt="A ModRetro Chromatic running a Game Boy Color game in force DMG mode, with a green custom palette">
</p>

Unofficial custom firmware for the ModRetro Chromatic.
It adds three save state slots, with no need to mod your device with an SD card. It also adds a force DMG mode and a custom DMG palette editor.

| Save states | Force DMG mode | Custom DMG palette |
|:---:|:---:|:---:|
| <img src="images/menu-save-state.png" width="260" alt="The HOME tab of the menu with the SAVE STATE and LOAD STATE entries"> | <img src="images/menu-force-dmg.png" width="260" alt="The System tab of the menu with the FORCE DMG MODE toggle set to ON"> | <img src="images/menu-custom-palette.png" width="260" alt="The CUSTOM tab of the menu with R/G/B values for each of the four palette shades"> |

> **Disclaimer:** I've flashed this firmware many times during development, even with broken builds, and the Chromatic has proven very hard to brick: it can be restored at any time with the official ModRetro firmware flashing application. That said, flashing modified firmware is at your own risk, and I am not responsible for your device in any way.

## Save states

### Shortcuts

While playing, with the menu closed:

| Action | Shortcut |
|---|---|
| Save state | Hold **MENU** and press **SELECT** |
| Load state | Hold **MENU** and press **START** |

A small indicator appears on screen: amber while saving or loading, green when done, red if something went wrong.

### From the menu

Open the menu and go to the **HOME** tab:

- **SAVE STATE**: press **A** to save.
- **LOAD STATE**: press **A**, then **A** again to confirm.
- Press **SELECT** on either page to choose the slot (1 to 3). The shortcuts use the selected slot.

Each page shows the slot and the title of the game saved in it (`SLOT 2: TETRIS`). A newly inserted cartridge starts on its most recently saved slot, otherwise an empty one. Saving over another game's state asks for a second **A** press.

Upgrading from the single-slot version keeps your existing save state; it becomes slot 1.

## Easy install

No toolchains or drivers to install: everything needed is in the download.

1. From the [latest release](https://github.com/andrea-i/chromatic_aidkit_firmware/releases/latest), download the zip for your system (Windows, macOS or Linux) and extract it.
2. Remove the cartridge, connect the Chromatic over USB and switch it on.
3. Run the flasher and follow its prompts:
   - **Windows**: double-click `flash.bat`. The first time, it may open Zadig to install the USB driver (pick **GWU2X**, **WinUSB**, **Install Driver**).
   - **macOS**: right-click `flash.command`, choose **Open**, then **Open** again.
   - **Linux**: run `bash flash.sh`. The first time, it installs udev rules with `sudo`.

The flasher writes the FPGA, asks you to power-cycle the console, then writes the MCU. Your settings are kept. See `README.txt` in the zip for details and troubleshooting. The official [ModRetro MR Updater](https://modretro.com/pages/downloads) can restore the stock firmware at any time.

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

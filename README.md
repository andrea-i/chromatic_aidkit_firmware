# Chromatic AidKit

<p align="center">
  <img src="images/chromatic-force-dmg.png" width="400" alt="A ModRetro Chromatic running a Game Boy Color game in force DMG mode, with a green custom palette">
</p>

Unofficial custom firmware for the ModRetro Chromatic, made to help with the amazing library of Game Boy games, which often lacked save functionality.

It adds a single save state slot, with no need to mod your device with an SD card. It also adds a force DMG mode and a custom DMG palette editor.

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

The menu also shows the title of the game in the save slot.

### Good to know

- There is a single slot: saving replaces the previous state.
- Loading a state also replaces the cartridge's own battery save with the one from when the state was made. The load shortcut doesn't ask for confirmation.
- A state only loads with the game it was made with. With a different cartridge, you'll see **WRONG GAME**.
- Supported cartridge types: cartridges without a mapper chip, MBC1, MBC2, MBC3 and MBC5. Together they cover most Game Boy and Game Boy Color games. Other cartridges show **UNSUPPORTED CART**.
- On MBC3 cartridges with a real-time clock, the clock isn't part of the save state.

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

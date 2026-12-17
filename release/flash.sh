#!/usr/bin/env bash
# Chromatic AidKit flasher for Linux and macOS.
# Flashes the FPGA (over the Gowin GWU2X USB-JTAG) and then the MCU (over the
# ESP32 serial port that the FPGA bridges), using only the tools in ./tools.
#
#   ./flash.sh                 flash everything
#   ./flash.sh --fpga-only     FPGA only
#   ./flash.sh --mcu-only      MCU only
#   ./flash.sh --port PORT     use this serial port for the MCU

set -u

ROOT="$(cd "$(dirname "$0")" && pwd)"
TOOLS="$ROOT/tools"
FW="$ROOT/firmware"
OS="$(uname -s)"

GWU2X_VID=33aa
GWU2X_PID=0120
SERIAL_VID=374e
IDCODE=0x1281b      # GW5A-25
UDEV_RULES=/etc/udev/rules.d/60-chromatic-aidkit.rules

FPGA=1
MCU=1
PORT=""

if [ -t 1 ]; then
    C_STEP=$'\e[1;36m'; C_OK=$'\e[32m'; C_WARN=$'\e[33m'; C_ERR=$'\e[1;31m'; C_OFF=$'\e[0m'
else
    C_STEP=""; C_OK=""; C_WARN=""; C_ERR=""; C_OFF=""
fi

step()  { printf '\n%s==> %s%s\n' "$C_STEP" "$1" "$C_OFF"; }
ok()    { printf '    %s%s%s\n' "$C_OK" "$1" "$C_OFF"; }
warn()  { printf '    %s%s%s\n' "$C_WARN" "$1" "$C_OFF"; }
wait_user() { printf '\n%s\n' "$1"; read -r -p "Press Enter to continue " _ </dev/tty; }
die() {
    printf '\n%sERROR: %s%s\n\n' "$C_ERR" "$1" "$C_OFF"
    exit 1
}

usage() {
    sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
}

while [ $# -gt 0 ]; do
    case "$1" in
        --fpga-only) MCU=0 ;;
        --mcu-only)  FPGA=0 ;;
        --port)      shift; PORT="${1:-}" ;;
        --port=*)    PORT="${1#--port=}" ;;
        -h|--help)   usage ;;
        *) die "Unknown option: $1 (see --help)" ;;
    esac
    shift
done
[ $FPGA -eq 0 ] && [ $MCU -eq 0 ] && die "Use --fpga-only or --mcu-only, not both."

case "$OS" in
    Linux)
        OFL="$TOOLS/openFPGALoader"
        ESPTOOL="$TOOLS/esptool"
        ;;
    Darwin)
        OFL="$TOOLS/openFPGALoader"
        if [ "$(uname -m)" = "arm64" ]; then ESPTOOL="$TOOLS/esptool-arm64"; else ESPTOOL="$TOOLS/esptool-amd64"; fi
        # Unsigned downloaded binaries are blocked by Gatekeeper until the
        # quarantine flag is removed.
        xattr -dr com.apple.quarantine "$ROOT" 2>/dev/null || true
        ;;
    *) die "Unsupported system: $OS. Use flash.bat on Windows." ;;
esac

# ---------------------------------------------------------------------------

check_files() {
    for t in "$OFL" "$ESPTOOL"; do
        [ -f "$t" ] || die "$t is missing. Extract the whole zip before running."
        [ -x "$t" ] || chmod +x "$t" 2>/dev/null || die "Cannot make $t executable."
    done

    step "Checking the firmware files"
    [ -f "$ROOT/SHA256SUMS" ] || die "SHA256SUMS is missing. Download the release zip again."
    if command -v sha256sum >/dev/null 2>&1; then
        SUMCMD="sha256sum -c --quiet"
    else
        SUMCMD="shasum -a 256 -c --quiet"
    fi
    (cd "$ROOT" && $SUMCMD SHA256SUMS) || die "Some files are damaged (checksum mismatch). Download the release zip again."
    ok "All files OK."
}

# Linux needs udev rules so that a normal user can open the USB-JTAG and the
# serial port. Installed once, with sudo.
setup_linux_access() {
    [ "$OS" = "Linux" ] || return 0
    [ -f "$UDEV_RULES" ] && return 0
    warn "One-time setup: USB access rules for the Chromatic need to be installed"
    warn "($UDEV_RULES). This asks for your password (sudo)."
    if ! { sudo install -m 0644 "$ROOT/60-chromatic-aidkit.rules" "$UDEV_RULES" &&
           sudo udevadm control --reload-rules &&
           sudo udevadm trigger; }; then
        die "Could not install the udev rules. Copy 60-chromatic-aidkit.rules to /etc/udev/rules.d/ by hand."
    fi
    ok "Installed. If the Chromatic was already connected, unplug and reconnect it."
    sleep 2
}

gwu2x_present() {
    case "$OS" in
        Linux)
            for d in /sys/bus/usb/devices/*; do
                [ "$(cat "$d/idVendor" 2>/dev/null)" = "$GWU2X_VID" ] &&
                [ "$(cat "$d/idProduct" 2>/dev/null)" = "$GWU2X_PID" ] && return 0
            done
            return 1 ;;
        Darwin)
            ioreg -p IOUSB -l -w 0 2>/dev/null | grep -q "\"idVendor\" = $((16#$GWU2X_VID))" ;;
    esac
}

flash_fpga() {
    wait_user "FPGA flashing. Prepare the Chromatic:
  1. Remove the cartridge.
  2. Connect it to this computer with a USB data cable.
  3. Switch it ON."

    setup_linux_access

    step "Looking for the Chromatic"
    local _
    for _ in 1 2 3; do
        gwu2x_present && break
        wait_user "The Chromatic was not found. Check that:
  - there is no cartridge in it,
  - it is switched ON,
  - the USB cable is connected (and is a data cable, not charge-only)."
    done
    gwu2x_present || die "The Chromatic was not found."
    ok "Chromatic USB-JTAG found."

    step "Detecting the FPGA"
    local out
    out="$("$OFL" --cable gwu2x --detect 2>&1)"
    printf '%s\n' "$out" | sed 's/^/    /'
    printf '%s' "$out" | grep -q "$IDCODE" ||
        die "The Chromatic's FPGA (GW5A-25, idcode $IDCODE) was not detected. Power-cycle the Chromatic, reconnect USB and try again."
    ok "FPGA detected."

    step "Writing the FPGA firmware (about a minute; do not disconnect)"
    "$OFL" --cable gwu2x --write-flash --reset "$FW/fpga.fs" ||
        die "Writing the FPGA failed. Switch the Chromatic OFF and ON (no cartridge) and run this again.
       The console can always be restored with the official ModRetro MR Updater."
    ok "FPGA firmware written."
}

chromatic_ports() {
    case "$OS" in
        Linux)
            local d dev
            for d in /sys/class/tty/ttyACM*; do
                [ -e "$d" ] || continue
                dev="$(readlink -f "$d/device")"
                # The interface's parent directory is the USB device.
                [ "$(cat "$dev/../idVendor" 2>/dev/null)" = "$SERIAL_VID" ] && echo "/dev/$(basename "$d")"
            done ;;
        Darwin)
            # The ESP32 bridge is a USB CDC port. Only offer usbmodem ports
            # while a Chromatic (vendor 374e) is on the bus.
            ioreg -p IOUSB -l -w 0 2>/dev/null | grep -q "\"idVendor\" = $((16#$SERIAL_VID))" || return 0
            ls /dev/cu.usbmodem* 2>/dev/null ;;
    esac
}

find_port() {
    [ -n "$PORT" ] && return 0
    step "Looking for the Chromatic's serial port"
    local _ ports n
    for _ in $(seq 1 20); do
        ports="$(chromatic_ports | sort -u)"
        n="$(printf '%s' "$ports" | grep -c . || true)"
        if [ "$n" -eq 1 ]; then PORT="$ports"; ok "Found $PORT."; return 0; fi
        if [ "$n" -gt 1 ]; then
            warn "Several Chromatic serial ports found:"
            printf '%s\n' "$ports" | sed 's/^/      /'
            read -r -p "    Type the port to use: " PORT </dev/tty
            return 0
        fi
        sleep 1
    done
    die "The Chromatic's serial port was not found. Make sure it is ON with no cartridge,
       then run './flash.sh --mcu-only' (or './flash.sh --mcu-only --port /dev/xxx')."
}

flash_mcu() {
    find_port
    local baud
    for baud in 460800 115200; do
        step "Writing the MCU firmware on $PORT at $baud baud (do not disconnect)"
        if "$ESPTOOL" --chip esp32 --port "$PORT" --baud "$baud" write-flash \
            --flash-mode dio --flash-freq 40m --flash-size 4MB \
            0x1000 "$FW/bootloader.bin" \
            0x8000 "$FW/partition-table.bin" \
            0x10000 "$FW/app.bin"; then
            ok "MCU firmware written and verified."
            return 0
        fi
        warn "Writing at $baud baud failed."
        sleep 2
    done
    die "Writing the MCU failed. Switch the Chromatic OFF and ON (no cartridge) and run
       './flash.sh --mcu-only'. Your settings and save state are kept."
}

# ---------------------------------------------------------------------------

printf 'Chromatic AidKit flasher %s\n' "$(head -n1 "$ROOT/VERSION" 2>/dev/null)"
echo "Flashing modified firmware is at your own risk. The official ModRetro MR Updater"
echo "can always restore the stock firmware."

check_files

[ $FPGA -eq 1 ] && flash_fpga

if [ $MCU -eq 1 ]; then
    if [ $FPGA -eq 1 ]; then
        wait_user "Now power-cycle the Chromatic so it starts the new FPGA firmware:
  switch it OFF, then ON again (still no cartridge, USB still connected)."
    else
        setup_linux_access
        wait_user "Make sure the Chromatic is connected, has no cartridge, and is switched ON."
    fi
    flash_mcu
fi

printf '\n%sDone!%s\n' "$C_OK" "$C_OFF"
echo "Switch the Chromatic OFF, ON, and OFF again, then insert a cartridge and play."

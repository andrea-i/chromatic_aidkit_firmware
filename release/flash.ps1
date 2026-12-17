# Chromatic AidKit flasher for Windows.
# Flashes the FPGA (over the Gowin GWU2X USB-JTAG) and then the MCU (over the
# ESP32 serial port that the FPGA bridges), using only the tools in .\tools.
#
#   flash.bat                 flash everything
#   flash.bat -FpgaOnly       FPGA only
#   flash.bat -McuOnly        MCU only
#   flash.bat -Port COM5      use this serial port for the MCU

param(
    [switch]$FpgaOnly,
    [switch]$McuOnly,
    [string]$Port
)

$ErrorActionPreference = 'Continue'
$Root    = $PSScriptRoot
$Tools   = Join-Path $Root 'tools'
$Fw      = Join-Path $Root 'firmware'
$Ofl     = Join-Path $Tools 'openFPGALoader.exe'
$Esptool = Join-Path $Tools 'esptool.exe'
$Zadig   = Join-Path $Tools 'zadig.exe'

$GWU2X_ID   = 'VID_33AA&PID_0120'   # Gowin GWU2X USB-JTAG
$SERIAL_VID = 'VID_374E'            # Chromatic USB (FPGA), ESP32 serial interface
$IDCODE     = '0x1281b'             # GW5A-25

function Write-Step($msg)  { Write-Host ""; Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)    { Write-Host "    $msg" -ForegroundColor Green }
function Write-Warn2($msg) { Write-Host "    $msg" -ForegroundColor Yellow }
function Wait-User($msg)   { Write-Host ""; Write-Host $msg -ForegroundColor White; [void](Read-Host "Press Enter to continue") }
function Stop-Flash($msg) {
    Write-Host ""
    Write-Host "ERROR: $msg" -ForegroundColor Red
    Write-Host ""
    [void](Read-Host "Press Enter to exit")
    exit 1
}

# Runs a tool, echoes its output, and returns the output as one string.
function Invoke-Tool($exe, [string[]]$toolArgs) {
    $lines = & $exe @toolArgs 2>&1 | ForEach-Object { "$_" }
    $lines | ForEach-Object { Write-Host "    $_" }
    return ($lines -join "`n")
}

function Test-Firmware {
    Write-Step "Checking the firmware files"
    $sums = Join-Path $Root 'SHA256SUMS'
    if (-not (Test-Path $sums)) { Stop-Flash "SHA256SUMS is missing. Download the release zip again." }
    foreach ($line in Get-Content $sums) {
        if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { continue }
        $want = $Matches[1].ToLower()
        $file = Join-Path $Root ($Matches[2].Trim())
        if (-not (Test-Path $file)) { Stop-Flash "$($Matches[2]) is missing. Download the release zip again." }
        $have = (Get-FileHash -Algorithm SHA256 $file).Hash.ToLower()
        if ($have -ne $want) { Stop-Flash "$($Matches[2]) is damaged (checksum mismatch). Download the release zip again." }
    }
    Write-Ok "All files OK."
}

function Get-Gwu2x {
    Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -match [regex]::Escape($GWU2X_ID) } |
        Select-Object -First 1
}

function Confirm-Gwu2xDriver {
    for ($try = 0; $try -lt 3; $try++) {
        $dev = Get-Gwu2x
        if (-not $dev) {
            Wait-User ("The Chromatic was not found. Check that:`n" +
                       "  - there is no cartridge in it,`n" +
                       "  - it is switched ON,`n" +
                       "  - the USB cable is connected (and is a data cable, not charge-only).")
            continue
        }
        if ($dev.Status -eq 'OK') { Write-Ok "Chromatic USB-JTAG found."; return }

        Write-Warn2 "The Chromatic's USB-JTAG (GWU2X) has no driver yet. This is a one-time setup."
        if (-not (Test-Path $Zadig)) { Stop-Flash "tools\zadig.exe is missing. Download the release zip again." }
        Write-Host ""
        Write-Host "    Zadig will open (allow it to make changes). In Zadig:" -ForegroundColor White
        Write-Host "      1. Pick 'GWU2X' in the device list" -ForegroundColor White
        Write-Host "         (if it is not listed: Options > List All Devices)." -ForegroundColor White
        Write-Host "      2. Check that the driver on the right of the green arrow is 'WinUSB'." -ForegroundColor White
        Write-Host "      3. Click 'Install Driver', wait for it to finish, then close Zadig." -ForegroundColor White
        Write-Host "    This is the same driver the Gowin Programmer uses." -ForegroundColor White
        Start-Process -FilePath $Zadig -WorkingDirectory $Tools -Wait
        Start-Sleep -Seconds 2
    }
    $dev = Get-Gwu2x
    if (-not $dev)              { Stop-Flash "The Chromatic was not found." }
    if ($dev.Status -ne 'OK')   { Stop-Flash "The GWU2X driver is still not installed. Run tools\zadig.exe and install WinUSB for 'GWU2X'." }
}

function Invoke-FpgaFlash {
    Wait-User ("FPGA flashing. Prepare the Chromatic:`n" +
               "  1. Remove the cartridge.`n" +
               "  2. Connect it to this PC with a USB data cable.`n" +
               "  3. Switch it ON.")

    Write-Step "Looking for the Chromatic"
    Confirm-Gwu2xDriver

    Write-Step "Detecting the FPGA"
    $out = Invoke-Tool $Ofl @('--cable', 'gwu2x', '--detect')
    if ($out -notmatch [regex]::Escape($IDCODE)) {
        Stop-Flash "The Chromatic's FPGA (GW5A-25, idcode $IDCODE) was not detected. Power-cycle the Chromatic, reconnect USB and try again."
    }
    Write-Ok "FPGA detected."

    Write-Step "Writing the FPGA firmware (about a minute; do not disconnect)"
    & $Ofl --cable gwu2x --write-flash --reset (Join-Path $Fw 'fpga.fs')
    if ($LASTEXITCODE -ne 0) {
        Stop-Flash ("Writing the FPGA failed. Switch the Chromatic OFF and ON (no cartridge) and run this again.`n" +
                    "       The console can always be restored with the official ModRetro MR Updater.")
    }
    Write-Ok "FPGA firmware written."
}

function Get-ChromaticPorts {
    Get-PnpDevice -PresentOnly -Class Ports -ErrorAction SilentlyContinue |
        Where-Object { $_.InstanceId -match $SERIAL_VID -and $_.Status -eq 'OK' -and $_.FriendlyName -match '\((COM\d+)\)' } |
        ForEach-Object { if ($_.FriendlyName -match '\((COM\d+)\)') { $Matches[1] } }
}

function Find-McuPort {
    if ($Port) { return $Port }
    Write-Step "Looking for the Chromatic's serial port"
    for ($i = 0; $i -lt 20; $i++) {
        $ports = @(Get-ChromaticPorts)
        if ($ports.Count -eq 1) { Write-Ok "Found $($ports[0])."; return $ports[0] }
        if ($ports.Count -gt 1) {
            Write-Warn2 "Several Chromatic serial ports found: $($ports -join ', ')"
            $p = Read-Host "    Type the port to use (e.g. $($ports[0]))"
            return $p.Trim()
        }
        Start-Sleep -Seconds 1
    }
    Stop-Flash ("The Chromatic's serial port was not found. Make sure it is ON with no cartridge,`n" +
                "       then run 'flash.bat -McuOnly' (or 'flash.bat -McuOnly -Port COMx').")
}

function Invoke-McuFlash {
    $p = Find-McuPort
    $images = @('0x1000',  (Join-Path $Fw 'bootloader.bin'),
                '0x8000',  (Join-Path $Fw 'partition-table.bin'),
                '0x10000', (Join-Path $Fw 'app.bin'))
    foreach ($baud in @('460800', '115200')) {
        Write-Step "Writing the MCU firmware on $p at $baud baud (do not disconnect)"
        & $Esptool --chip esp32 --port $p --baud $baud write-flash `
            --flash-mode dio --flash-freq 40m --flash-size 4MB @images
        if ($LASTEXITCODE -eq 0) { Write-Ok "MCU firmware written and verified."; return }
        Write-Warn2 "Writing at $baud baud failed."
        Start-Sleep -Seconds 2
    }
    Stop-Flash ("Writing the MCU failed. Switch the Chromatic OFF and ON (no cartridge) and run`n" +
                "       'flash.bat -McuOnly'. Your settings and save state are kept.")
}

# ---------------------------------------------------------------------------

$version = if (Test-Path (Join-Path $Root 'VERSION')) { (Get-Content (Join-Path $Root 'VERSION') -TotalCount 1) } else { '' }
Write-Host "Chromatic AidKit flasher $version" -ForegroundColor White
Write-Host "Flashing modified firmware is at your own risk. The official ModRetro MR Updater"
Write-Host "can always restore the stock firmware."

if ($FpgaOnly -and $McuOnly) { Stop-Flash "Use -FpgaOnly or -McuOnly, not both." }
foreach ($t in @($Ofl, $Esptool)) {
    if (-not (Test-Path $t)) { Stop-Flash "$t is missing. Extract the whole zip before running." }
}
Test-Firmware
# Files extracted from a downloaded zip carry the "from the internet" mark,
# which makes Windows ask before running the bundled tools.
Get-ChildItem -Path $Root -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

if (-not $McuOnly) { Invoke-FpgaFlash }

if (-not $FpgaOnly) {
    if (-not $McuOnly) {
        Wait-User ("Now power-cycle the Chromatic so it starts the new FPGA firmware:`n" +
                   "  switch it OFF, then ON again (still no cartridge, USB still connected).")
    } else {
        Wait-User "Make sure the Chromatic is connected, has no cartridge, and is switched ON."
    }
    Invoke-McuFlash
}

Write-Host ""
Write-Host "Done!" -ForegroundColor Green
Write-Host "Switch the Chromatic OFF, ON, and OFF again, then insert a cartridge and play."
Write-Host ""
[void](Read-Host "Press Enter to exit")

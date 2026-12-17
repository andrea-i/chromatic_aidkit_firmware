#!/usr/bin/env python3
"""Build the Chromatic AidKit release bundles.

Two steps:

  collect  Copy hardware-tested firmware into release/firmware/ (committed):
             python tools/package_release.py collect \
                 --fpga oss-chromatic-console-fpga/esp32t/impl/pnr/evt1_x2.fs \
                 --mcu-build oss-chromatic-console-mcu/build

  package  Assemble one zip for one OS from release/ and a folder of tools:
             python tools/package_release.py package --version v1.0.0 \
                 --os windows --tools path/to/tools-windows --out dist

The tools folder holds the executables for that OS (openFPGALoader, esptool,
and zadig.exe on Windows) plus an optional licenses/ subfolder. Standard
library only, so it runs in CI and on any machine with Python 3.8+.
"""

import argparse
import hashlib
import os
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
RELEASE = REPO / "release"
FIRMWARE = RELEASE / "firmware"

# name in the bundle -> where `collect` takes it from (relative to the MCU build dir)
MCU_FILES = {
    "bootloader.bin": "bootloader/bootloader.bin",
    "partition-table.bin": "partition_table/partition-table.bin",
    "app.bin": "mcu_fw.bin",
}
FIRMWARE_FILES = ["fpga.fs", *MCU_FILES]

# The flash scripts hard-code these; `collect` refuses a build that differs.
EXPECTED_FLASH_ARGS = {
    "options": "--flash_mode dio --flash_freq 40m --flash_size 4MB",
    "images": {"0x1000": "bootloader.bin", "0x8000": "partition-table.bin", "0x10000": "app.bin"},
}

SCRIPTS = {
    "windows": ["flash.bat", "flash.ps1"],
    "linux": ["flash.sh", "60-chromatic-aidkit.rules"],
    "macos": ["flash.sh", "flash.command"],
}
REQUIRED_TOOLS = {
    "windows": ["openFPGALoader.exe", "esptool.exe", "zadig.exe"],
    "linux": ["openFPGALoader", "esptool"],
    "macos": ["openFPGALoader", "esptool-arm64", "esptool-amd64"],
}
EXECUTABLE = {"flash.sh", "flash.command"}


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def git_describe(path: Path) -> str:
    try:
        out = subprocess.run(["git", "-C", str(path), "log", "-1", "--format=%h"],
                             capture_output=True, text=True, check=True).stdout.strip()
        dirty = subprocess.run(["git", "-C", str(path), "status", "--porcelain", "--untracked-files=no"],
                               capture_output=True, text=True, check=True).stdout.strip()
        return out + ("-dirty" if dirty else "")
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def check_flash_args(path: Path) -> None:
    lines = [l.strip() for l in path.read_text().splitlines() if l.strip()]
    options, images = lines[0], {}
    for line in lines[1:]:
        addr, name = line.split(None, 1)
        images[addr] = Path(name).name
    images = {a: next((k for k, v in MCU_FILES.items() if Path(v).name == n), n) for a, n in images.items()}
    if options != EXPECTED_FLASH_ARGS["options"] or images != EXPECTED_FLASH_ARGS["images"]:
        sys.exit(f"error: {path} does not match the layout the flash scripts use:\n"
                 f"  got      {options} {images}\n"
                 f"  expected {EXPECTED_FLASH_ARGS['options']} {EXPECTED_FLASH_ARGS['images']}\n"
                 "Update the flash scripts and EXPECTED_FLASH_ARGS together.")


def cmd_collect(args) -> None:
    fpga, build = Path(args.fpga), Path(args.mcu_build)
    check_flash_args(build / "flash_args")
    FIRMWARE.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(fpga, FIRMWARE / "fpga.fs")
    for dst, src in MCU_FILES.items():
        shutil.copyfile(build / src, FIRMWARE / dst)

    fpga_rev = args.fpga_rev or git_describe(fpga.parent)
    mcu_rev = args.mcu_rev or git_describe(build.parent)
    lines = [f"FPGA {fpga_rev}", f"MCU {mcu_rev}", ""]
    lines += [f"{sha256(FIRMWARE / n)}  {n}" for n in FIRMWARE_FILES]
    (FIRMWARE / "SOURCES.txt").write_text("\n".join(lines) + "\n", newline="\n")
    print(f"Collected into {FIRMWARE}:")
    print("\n".join("  " + l for l in lines if l))
    if "dirty" in fpga_rev + mcu_rev or "unknown" in fpga_rev + mcu_rev:
        print("warning: a source tree is not a clean commit; pass --fpga-rev/--mcu-rev to record what was built.")


def add_file(zf: zipfile.ZipFile, src: Path, arcname: str, executable: bool) -> None:
    info = zipfile.ZipInfo.from_file(src, arcname)
    info.compress_type = zipfile.ZIP_DEFLATED
    info.external_attr = ((0o755 if executable else 0o644) | 0o100000) << 16
    with open(src, "rb") as f:
        zf.writestr(info, f.read())


def cmd_package(args) -> None:
    target, tools = args.os, Path(args.tools)
    for name in FIRMWARE_FILES:
        if not (FIRMWARE / name).is_file():
            sys.exit(f"error: release/firmware/{name} is missing; run `collect` first.")
    for name in REQUIRED_TOOLS[target]:
        if not (tools / name).is_file():
            sys.exit(f"error: {tools / name} is missing.")

    top = f"chromatic-aidkit-{args.version}-{target}"
    entries = []  # (source path, path inside the bundle, executable)
    for name in FIRMWARE_FILES:
        entries.append((FIRMWARE / name, f"firmware/{name}", False))
    for name in SCRIPTS[target]:
        entries.append((RELEASE / name, name, name in EXECUTABLE))
    entries.append((RELEASE / "README.txt", "README.txt", False))
    for src in sorted(tools.rglob("*")):
        if not src.is_file():
            continue
        rel = src.relative_to(tools).as_posix()
        if rel.startswith("licenses/"):
            entries.append((src, rel, False))
        else:
            entries.append((src, f"tools/{rel}", target != "windows"))
    entries.append((REPO / "LICENSE", "licenses/AidKit-GPL-3.0.txt", False))

    sources = (FIRMWARE / "SOURCES.txt").read_text().split("\n\n")[0].strip() \
        if (FIRMWARE / "SOURCES.txt").is_file() else ""
    version_text = f"{args.version}\n{sources}\n"
    # Checksums cover the firmware and the tools, so a damaged download is caught.
    sums = "".join(f"{sha256(src)}  {arc}\n" for src, arc, _ in entries
                   if arc.startswith(("firmware/", "tools/")))

    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    zpath = out / f"{top}.zip"
    with zipfile.ZipFile(zpath, "w") as zf:
        for src, arc, exe in entries:
            add_file(zf, src, f"{top}/{arc}", exe)
        for arc, text in (("VERSION", version_text), ("SHA256SUMS", sums)):
            info = zipfile.ZipInfo(f"{top}/{arc}", date_time=(2026, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = (0o644 | 0o100000) << 16
            zf.writestr(info, text)
    print(f"{zpath}  ({zpath.stat().st_size / 1e6:.1f} MB)")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)

    c = sub.add_parser("collect", help="copy tested firmware into release/firmware")
    c.add_argument("--fpga", required=True, help="FPGA bitstream (.fs)")
    c.add_argument("--mcu-build", required=True, help="ESP-IDF build directory")
    c.add_argument("--fpga-rev", help="FPGA source revision (default: git commit of the .fs folder)")
    c.add_argument("--mcu-rev", help="MCU source revision (default: git commit of the build's parent)")
    c.set_defaults(func=cmd_collect)

    k = sub.add_parser("package", help="build one release zip")
    k.add_argument("--version", required=True, help="release version, e.g. v1.0.0")
    k.add_argument("--os", required=True, choices=sorted(SCRIPTS))
    k.add_argument("--tools", required=True, help="folder with this OS's executables")
    k.add_argument("--out", default="dist")
    k.set_defaults(func=cmd_package)

    args = p.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()

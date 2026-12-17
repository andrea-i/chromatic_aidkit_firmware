# Making a release

The release zips contain prebuilt firmware plus the tools to flash it
(openFPGALoader, esptool, and Zadig on Windows) and a one-click script per OS.

1. Build the FPGA and the MCU from committed sources, flash them, and test on hardware.
   For the FPGA, also run the USB read-back test: a bad FPGA build can break MCU flashing.
2. Copy the tested images into `release/firmware/`:

   ```
   python tools/package_release.py collect \
       --fpga oss-chromatic-console-fpga/esp32t/impl/pnr/evt1_x2.fs \
       --mcu-build oss-chromatic-console-mcu/build \
       --fpga-rev <fpga commit> --mcu-rev <mcu commit>
   ```

   `collect` refuses an MCU build whose flash layout differs from the one the
   flash scripts use (`flash_args`). If the partition table moves the app or
   bootloader, update `flash.ps1`, `flash.sh` and `EXPECTED_FLASH_ARGS` together.
3. Commit `release/firmware/` together with the submodule pointers, then tag and push:
   `git tag v1.0.0 && git push origin v1.0.0`.
4. The **Release bundles** workflow builds openFPGALoader, packages
   `chromatic-aidkit-<tag>-{windows,linux,macos}.zip`, and attaches them to a
   **draft** release. Check the draft, test a zip on the device, then publish.

To test packaging without CI, assemble a tools folder by hand and run
`python tools/package_release.py package --version dev --os windows --tools <dir>`.

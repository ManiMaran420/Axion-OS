# BPI-R3 Mini eMMC negotiation (TEST)

Linux 6.18 tests the declared bus widths and timing modes. The DTS retains 8-bit and 200 MHz as upper limits. HS400 at 1.8 V is the highest test mode. HS400 requires an 8-bit bus. HS400 enhanced strobe is not enabled.

The test patch retries timing failures before card registration. It resets the card and tries HS400, HS200, high speed and legacy profiles. An HS200-only profile disables HS400. The driver clears HS400 tuning state at power-off. Each successful initialization must pass an EXT_CSD comparison for modern eMMC. The selected width, timing and requested clock limits remain in effect until the next probe.

U-Boot retains its own automatic mode and width selection. BL2, FIP layout, boot partitions and eMMC persistent settings are unchanged. Initial identification failures are not solved by timing fallback.

## Validation

- Compile the current Noble image using the test workflow.
- Boot from known-good SPI-NAND recovery media first. Back up boot0, boot1 and the eMMC partition table before any installation.
- Test the original 8 GB eMMC and replacement 256 GB eMMC separately.
- Record at least ten cold starts and ten warm restarts. Compare the selected limits, actual clock, CRC, timeout and tuning errors.
- Test sustained reads and verified writes to a dedicated scratch file on an existing test filesystem. Never write directly to a mounted block device.
- Check reboot persistence, suspend/resume and network startup. Keep main unchanged until all checks pass.

Read-only collection after boot:

```sh
dmesg | grep -Ei 'mmc|emmc|tuning'
cat /sys/kernel/debug/mmc0/ios
cat /sys/kernel/debug/mmc0/err_stats
lsblk -o NAME,SIZE,TYPE,MOUNTPOINTS
```

The trial order is a bounded preference list, not an exhaustive throughput benchmark. A successful tuning and EXT_CSD check do not prove sustained signal integrity. Actual clock depends on the MediaTek clock source and divider. HS400 remains experimental. Record data-strobe tuning results, CRC errors and verified sustained transfers before promotion.

The initial HS400 strobe delay `0x14014` follows the [OpenWrt R3 Mini DTS](https://github.com/openwrt/openwrt/blob/main/target/linux/mediatek/dts/mt7986a-bananapi-bpi-r3-mini.dts). The driver tunes the data strobe during initialization. The actual clock may be less than the requested 200 MHz.

## Optional 208 MHz experiment

The native TEST image adds a separate U-Boot extlinux entry named `Axion-HS400-208-TEST`.
The original entry remains the default. Only the alternate DTB enables the 208 MHz trial.
It exceeds the 200 MHz eMMC rating. Data corruption or a failed boot is possible.
Use a spare board or expendable storage. Verify backups and serial recovery before selecting this entry.
The test affects Linux HS200 tuning and HS400 operation. It leaves MPLL, BL2 and U-Boot clocks unchanged.

The observed 416 MHz source gives 104 MHz at a 200 MHz request.
A 208 MHz request permits the MediaTek HS400 divide-by-two mode.
Lower profiles remain available for retryable initialization failures. They cannot protect against later data errors.

Select the test entry once from the serial boot menu. Inspect the running kernel with these read-only commands.

```sh
sudo cat /sys/kernel/debug/mmc0/ios
sudo dmesg | grep -Ei 'eMMC trial|eMMC selected|mmc0|mtk-msdc'
```

Check for 8 bits, HS400 and an actual clock of 208000000 Hz.
A requested clock alone does not confirm success. Stop on CRC, timeout or I/O errors.
Restart and select the original default entry to revert. Do not make the test entry permanent.

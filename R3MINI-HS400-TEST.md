# R3 Mini HS400 clock test

TEST ONLY. Do not install on the production eMMC.

## Scope

- Enable 8-bit HS400 with DS delay 0x14014 and DS drive strength 16 mA.
- Allow a manual 208 MHz request. This is a 4% overclock.
- Keep MPLL at its existing rate.
- Keep the main branch and SPI-NAND recovery unchanged.
- Exact 200 MHz operation remains unresolved.

## Build

Run on a supported build host:

```sh
./compile.sh kernel BOARD=bananapir3mini BRANCH=current KERNEL_CONFIGURE=no
```

Boot the matching kernel and DTB from independent test storage. Do not flash production bootloader partitions.

## Test

Check the mounted devices, active swaps and block holders. Do not change clocks while eMMC is in use.

```sh
lsblk -o NAME,TYPE,SIZE,MOUNTPOINTS
findmnt /
swapon --show
cat /sys/kernel/debug/mmc0/ios
cat /sys/kernel/debug/mmc0/err_stats
cat /sys/kernel/debug/clk/mpll/clk_rate
```

Expect 8-bit HS400 at 104 MHz with a 200 MHz request. Confirm this before requesting 208 MHz.

Only test 208 MHz with a backup and an independent recovery boot path. Do not write to the eMMC.

```sh
echo 208000000 > /sys/kernel/debug/mmc0/clock
cat /sys/kernel/debug/mmc0/ios
cat /sys/kernel/debug/mmc0/err_stats
```

Restore the initial request after the test:

```sh
echo 200000000 > /sys/kernel/debug/mmc0/clock
```

Power cycle and use the original firmware if the device hangs.

## Status

The patch applies to Linux v6.18 with the existing R3 Mini eMMC patch. Full compilation and hardware validation remain pending.

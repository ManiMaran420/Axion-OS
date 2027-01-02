# R3 Mini integration audit • 2027-01-01

## Promotion workflow

The December 31 reports cover one board. They do not certify another build.
At audit time, main a473ae0 lacks the native installer. Old test 305b04f embedded a WRT router. PR 11 replaced it in ad49e13.
Native 4a8d24f lacks the recovery changes from ddfc859.
Keep one native stack. Review PR 9 after hardware validation.
Do not promote the embedded router by itself.

1. Run bash firmware/r3mini/stack/test-native.sh on a clean checkout.
2. Build with firmware/r3mini/stack/build.sh and the verified LuCI and Store inputs.
   A plain Armbian compile skips the overlay.
3. Record the source commit, image digest, package versions, kernel, DTB and modules.
   Inspect the final rootfs for the gateway helper, three drop-ins, local filter and Store trust files.
4. Save eMMC user and boot backups. Keep serial and SPI recovery available.
   Test a spare image. Leave BL2, FIP and boot partitions unchanged.
5. Collect axion-status and service journals after three cold starts and three reboots.
   Repeat after a clean rebuild and an upgrade. Compare with the same manifest.
6. Block promotion on missing components, failed services, lost management or unexpected WAN access.
   Restore the previous image if boot or management fails. Keep board logs private.

## Fault register and acceptance roadmap

| Priority | Evidence or risk | Required result |
|---|---|---|
| P0 CasaOS | Gateway exited 2. Clients hit a stale port. Main failed despite a listening gateway. | Check readiness and retries. Capture the first gateway panic. Verify login, storage and apps after gateway restart. |
| P0 Access | Gateway permits localhost. LuCI binds loopback. Direct LAN requests can fail by design. | Use README tunnels. Verify isolation from LAN, WAN and Docker. Test authenticated LAN access separately. |
| P0 Storage | The diagnostic boot intentionally disabled NVMe. Earlier boots varied. | Compare built and live DT paths, PHY, regulator and reset. Check link and namespace before mounting. Never format automatically. |
| P0 Boot | Earlier CRC warnings and HS200 fallback. Latest sample shows HS400 x8 at 104 MHz actual, 200 requested. | Check clock parents and divider against the running kernel. Confirm fallback and error-free reads. Avoid forced timing. |
| P1 Network | eth0 and wlan0 connected. wlan0 carried the default route. eth1 had no carrier. Earlier DNS and SSH failures. | Verify DHCP, DNS, SSH and APT after reboot. Test AP and client separately. Check rollback before routing changes. |
| P1 Routing | network-plan.conf declares roles only. Docker and nftables can conflict. | Check LAN leases, forwarding, NAT, IPv6 isolation and WAN failover. Preserve Docker rules. |
| P1 Cellular | Prior RM520N detection does not prove cold boot or internet access. | Verify USB enumeration, MBIM or QMI driver, ModemManager, reconnect and DNS. |
| P1 LuCI | Test3 ships Bootstrap and four Axion menu files. BananaWRT v25.12 includes OpenWrt 2020. | Compare mobile and desktop menus, login, network, modem, fan and Store. Test RPC permissions and rollback before enabling writes. |
| P1 Store | Lock lists 208 apps and 119 observers. APT simulated 0.1.15.1 to 0.1.18.1. | Verify signatures, offline reinstall and per-app controls. Recheck driver ABI after kernel updates. Keep unsupported apps blocked. |
| P1 Cooling | Earlier fan startup failed with 217/USER. PWM polarity needs board validation. | Verify service account, sensors, safe fan speed and recovery after sensor loss. |
| P2 Catalog | Recovery excludes the pinned unsafe PsiTransfer template. Storage logged repeated errors. | Verify quarantine and inspect storage logs separately with and without NVMe. |

References include [BananaWRT configuration](https://github.com/SuperKali/BananaWRT/blob/main/config/v25.12/stable/.config)
and [gateway address formats](https://github.com/IceWhaleTech/CasaOS-Gateway/tree/v0.4.4-1).

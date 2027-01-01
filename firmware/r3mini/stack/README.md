# Axion R3 native stack — TEST

Armbian owns the kernel and hardware. Axion-LuCI is the system and router console.
Nexus Hub is the NAS and app platform. No BananaWRT rootfs or router container is included.

| Layer | Preinstalled |
| --- | --- |
| OS | Noble ARM64, existing board and kernel configuration |
| Network | NetworkManager, ModemManager, hostapd, dnsmasq-base, nftables, VPN tools |
| Administration | Axion-LuCI native Debian package (test3 verified CI; test2 read-only fallback) |
| App Store | Pinned TEST-15-1: 208 catalogue entries, 119 native observers, 2 partial ports (IRQbalance now includes native TEST controls); 124 packages including ACTF |
| Thermal | Existing R3 Mini fan agent and local web frontend |
| NAS | CasaOS components, Docker, pinned Nexus Hub catalog |
| Storage | SMB/NFS tools, SMART, NVMe and MMC diagnostics |

LuCI test3 supports existing NetworkManager profile activation with a checkpoint, curated APT operations and power controls. Writes default off. Profile creation/editing, AP config, SMS, DHCP/DNS and firewall policy remain pending. Test2 is read-only.
The image does not auto-create a bridge, WAN, DHCP server, route or firewall rules.
Docker manages its own bridges. Do not flush the global firewall ruleset.

## Build locally

Use a fresh Armbian build checkout. Obtain the pinned LuCI package through the
[authenticated release](https://github.com/ManiMaran420/Axion-LuCI/releases/tag/v0.1.0-test3).
Do not put a GitHub token in the command line, repository or image.

```sh
# Obtain the pinned App Store bundle at the public release below.
sudo apt-get install apt-utils dpkg-dev gnupg
sudo bash firmware/r3mini/stack/build.sh /path/to/axion-luci_0.1.0.test3_arm64.deb /path/to/axion-prebuilt-arm64.tar.gz
```

[App Store TEST-15-1 bundle](https://github.com/ManiMaran420/Axion-LuCI-AppStore/releases/tag/test-15-1) is verified against appstore-lock.json, including every package's SHA-256, ARM64 observer evidence, real IRQbalance service control/rollback/default restoration and disposable signing tests, and the no-HIGH/CRITICAL runtime CVE gate. The target image still needs its own security and physical hardware acceptance checks. The image embeds an independently signed **offline** APT snapshot; its disposable private key never enters the image. Public remote APT updates require separately configured signing. No unported application is installed. The native IRQbalance prerequisite is preinstalled with its service disabled until the administrator opts in.

The verified test3 package and source commit are pinned in `prepare-luci.sh`. The earlier test2 package remains a read-only fallback. Unknown versions and mismatched checksums are rejected. The full image and board hardware still need acceptance testing.

The build verifies the exact package digest, version and architecture. It embeds
CasaOS ARM64 binaries, the Nexus Hub catalog and the fan controller from pinned revisions.
It does not download the management applications on first boot.
Application containers still download on demand.

Maintainers can run the public TEST workflow manually after setting the read-only
`AXION_LUCI_READ_TOKEN` secret. The workflow requires explicit approval for
public TEST artifact and corresponding source distribution. No secret enters the
build environment or artifact. Review licenses and corresponding sources before publication.
The old WRT image and archived signatures are not approval of this new profile.

## First boot

Keep SPI-NAND recovery and verified eMMC backups. Use the local serial console.
Complete Armbian setup. Run:

```sh
sudo axion-test-data
sudo axion-status
sudo axion-setup luci
```

The hardware/compatibility preflight runs automatically at boot and daily. Manual refresh with `sudo axion-test-data` writes `/var/lib/axion-actf/latest.json` (root-only). Share the report manually; no automatic upload. The 208 contracts flag missing adapters and drivers, not verified operations. Never install an OpenWrt kernel module.

The App Store is preinstalled: run `sudo axion-appstore` and forward SSH port 18861 to localhost. Enter its short-lived session key in the browser. App packages are installed from the local APT snapshot. The observer packages only report status, not control underlying services. The installed IRQbalance partial port has a native configuration and rollback panel. It is not hardware-certified.

LuCI prompts for unique credentials. Test3 writes require local console opt-in: `sudo axion-native-enable enable --console-ready`. It listens on local HTTPS port 18443.
For Nexus Hub, use a trusted isolated LAN, disconnect WAN and verify firewall isolation first:

```sh
sudo axion-setup nexus --isolated-lan
```

The gateway runs with localhost-only systemd IP filters. Confirm that these filters
work on the physical MT7986A system before connecting WAN. Do not expose the unconfigured NAS.
The command does not format storage. Select and mount the NVMe explicitly.
Keep the eMMC boot partitions protected. Do not move Docker data until a mount is validated.

Use the existing fan service after verifying board type, PWM polarity and airflow:

```sh
sudo axion-setup fan --verified-hardware
```

SSH access from a trusted host:

```sh
ssh -N -L 18443:127.0.0.1:18443 -L 8080:127.0.0.1:80 -L 8891:127.0.0.1:8891 -L 18861:127.0.0.1:18861 USER@BOARD_IP
```

- LuCI: https://localhost:18443/cgi-bin/luci/admin/status/axion
- Nexus Hub: http://localhost:8080
- App Store: http://localhost:18861 (while the authenticated session is running)
- Fan Control: http://localhost:8891

Compare the LuCI TLS fingerprint independently. No default administrator password or fan key is embedded.

## Acceptance

Test console boot, eMMC, NVMe, Ethernet, Wi-Fi, MBIM, fan cooling, CasaOS and storage.
Test networking changes with rollback before enabling a router policy.
Confirm no WRT rootfs, no WRT container, and no credentials in the image.
Use a recovery medium and verified full eMMC backup including boot0/boot1 and the user area before flashing. The disk image is not a BL2/FIP or boot-partition upgrade; do not overwrite existing boot0/boot1/BL2 or firmware. Verify kernel and boot-chain compatibility individually. Keep MAIN unchanged until hardware approval. 

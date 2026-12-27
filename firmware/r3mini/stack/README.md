# Axion R3 stack — TEST

Armbian owns the kernel and hardware. BananaWRT is the router. CasaOS is the NAS and app platform.

## Target topology

```text
             5G RM520N-GL / Wi-Fi client / optional Ethernet WAN
                                  |
                      BananaWRT network namespace
                      Firewall, DHCP, DNS, VPN, NAT
                             192.168.60.1
                                  |
                         br-lan (host bridge)
                 +----------------+----------------+
               eth0 LAN        eth1 LAN        Wi-Fi AP
                                  |
                       Armbian 192.168.60.2
                       CasaOS  192.168.60.3
                       NVMe NAS + Docker apps
```

The TEST build embeds CasaOS, Docker and an ARM64 BananaWRT root filesystem.
The router uses the original upstream stable 25.12.2 release from 1 December
2026. The build verifies the release identity and published FIT checksum.
It extracts only the root filesystem and records the source manifest.
Armbian provides the kernel, not the BananaWRT kernel.
No storage is formatted. No first-boot download or manual OCI import is needed.

The addresses in network-plan.conf are applied only after explicit production activation. CasaOS runs on
the host; its service IP needs a verified bind configuration. Do not expose
SMB, SSH or CasaOS to a WAN interface. Same-LAN traffic is normally switched
at layer 2, not routed through WRT. Use VLANs or separate routed zones if
all client-to-NAS traffic must pass the WRT firewall.

## Isolated test

Complete Armbian and CasaOS first-boot setup. Use wired or serial console.
The axion-router service imports the embedded payload and starts the isolated
router automatically. It generates a unique root password before starting WRT.

```sh
sudo systemctl status axion-router
sudo journalctl -u axion-router -b
sudo r3-stack status
sudo r3-stack plan
sudo cat /var/lib/axion/router-password
```

Open LuCI from the Armbian host or an SSH tunnel:

```sh
ssh -N -L 8089:192.168.61.1:80 USER@BOARD_IP
```

Open http://127.0.0.1:8089 and log in as root. Change the initial password.
The internal bridge has no physical ports, DHCP, WAN or published ports.
The first-boot service fails closed if the router cannot start with limited
capabilities, configure LAN, load the firewall or respond to LuCI.

Router components retain their upstream licenses. The payload retains the
upstream manifest and package records. See the [BananaWRT source](https://github.com/SuperKali/BananaWRT)
and [ImmortalWrt source](https://github.com/immortalwrt/immortalwrt).
Review corresponding-source obligations before stable redistribution.
The published checksum is not an independent release signature.

## Production routing trial (prebuilt, opt-in)
 
The TEST image contains the production controller, NetworkManager/ModemManager
and the 15-second WAN reconciliation timer. Install does not change the live
network. Armbian owns the physical Wi-Fi radios and RM520N USB MBIM driver;
WRT owns the IPv4 gateway, DHCP, DNS and LAN-to-WAN firewall. Separate
point-to-point transit links and policy routing prevent a failed WAN from using
the other provider's host route. Wi-Fi WAN is preferred; 5G is standby. Two
consecutive reachability checks change route selection after initial activation.
Both providers use host egress NAT in addition to WRT NAT. IPv6, direct LuCI
radio/modem control, inbound WAN port forwards and bonding are not included.

On a **local serial console** (not SSH), verify interface names, distinct Wi-Fi
PHYs, AP support and existing client profile credentials. An existing br-lan,
active bridge members, or conflicting subnets cause preflight to stop; migrate
those configurations separately with backups. Back up the current system.

```sh
sudo r3-stack status
sudo r3-production activate --wifi-profile R3-WiFi-5G --cell-profile r3mini-cellular --apn ebouygtel.com
sudo r3-production status
sudo cat /var/lib/axion/production/ap-password
```

Connect a test device to Ethernet and then to the Axion-R3 AP. Check DHCP,
DNS, LuCI at 192.168.60.1, host at .2, CasaOS at .3, WAN tests with each
provider disconnected and access after reconnect. Once verified, confirm
from the serial console before the ten-minute timer (started before cutover)
expires:

```sh
sudo r3-production confirm
# Or restore previous active NetworkManager profiles and WRT configuration:
sudo r3-production rollback
```

An unconfirmed trial also rolls back after reboot. Snapshots remain under
/var/lib/axion/production; after checking rollback manually, rename this
directory to a new backup name before attempting another trial. The generated
AP key is unique per activation. The cell profile is cloned if present;
otherwise a new GSM connection is created with the configured APN.
CasaOS .3 is a host IP alias, not a separately isolated container; service
binds and Docker-published app ports need on-board verification. Same-LAN
traffic is switched, not routed through WRT. No untested VLAN or firmware
updates are applied. Keep MAIN unchanged until actual Ethernet, Wi-Fi, MBIM,
failover, recovery and reboot tests pass.

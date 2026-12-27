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

The addresses in network-plan.conf are proposed, not applied. CasaOS runs on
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

## Production activation gate

- Identify both Ethernet ports and both Wi-Fi PHYs. Verify AP concurrency.
- Confirm the LAN subnet is unused. Preserve serial recovery and management.
- Configure WRT LAN gateway, DHCP, DNS, firewall and WAN failover.
- Move the selected WAN interfaces into WRT only after verifying driver support.
- Give the modem one control owner. Do not run competing MBIM or AT clients.
- Attach both LAN Ethernet ports and AP to the LAN bridge after console testing.
- Bind and firewall CasaOS on the LAN address. Route host traffic through WRT.
- Test reboot, WAN loss, modem cold start, VLAN policy and rollback.

Production interface handoff, persistent router autostart, Wi-Fi AP, cellular
routing, and DHCP/NAT tests require hardware validation. No automated cutover
is shipped yet. Keep MAIN unchanged until these checks pass.

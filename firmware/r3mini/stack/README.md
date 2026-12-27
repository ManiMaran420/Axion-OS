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

The test image installs pinned CasaOS releases, Docker and the stack utility.
BananaWRT requires a trusted local ARM64 image. No router image is downloaded
or built by this image workflow. No storage is formatted.

The addresses in network-plan.conf are proposed, not applied. CasaOS runs on
the host; its service IP needs a verified bind configuration. Do not expose
SMB, SSH or CasaOS to a WAN interface. Same-LAN traffic is normally switched
at layer 2, not routed through WRT. Use VLANs or separate routed zones if
all client-to-NAS traffic must pass the WRT firewall.

## Isolated test

Complete Armbian and CasaOS first-boot setup. Use wired or serial console.
Load a trusted BananaWRT Linux ARM64 image using your existing OCI workflow.
If the existing container is named bananawrt, inspect its exact image ID:

```sh
sudo docker inspect --format '{{.Image}}' bananawrt
sudo r3-stack status
sudo r3-stack plan
sudo r3-stack stage sha256:REPLACE_WITH_EXACT_IMAGE_ID
```

The utility creates an internal Docker bridge and a separate test router.
DHCP is disabled in this isolated network. No physical ports or host default
route change. Do not use a privileged container. The image must support
netifd and LuCI with the supplied container capabilities. Use an SSH tunnel
to access the test router if needed.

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

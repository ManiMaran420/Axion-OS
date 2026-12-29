#!/bin/bash
set -euo pipefail
[[ "$1" == noble && "$3" == bananapir3mini ]]
[[ $(dpkg --print-architecture) == arm64 ]]
export DEBIAN_FRONTEND=noninteractive
root=/tmp/overlay/axion-stack
apt-get update
apt-get install -y --no-install-recommends network-manager modemmanager \
    libmbim-utils libqmi-utils iproute2 iw hostapd wpasupplicant dnsmasq-base \
    usbutils nftables iptables wireguard-tools openvpn iputils-ping \
    iputils-tracepath util-linux python3 curl ca-certificates openssl rclone \
    samba samba-common-bin cifs-utils nfs-kernel-server nfs-common udevil ntfs-3g exfatprogs mergerfs \
    fuse3 smartmontools nvme-cli mmc-utils unzip gpgv kmod irqbalance
(cd "$root/luci" && sha256sum --strict -c SHA256SUMS)
apt-get install -y "$root/luci/axion-luci.deb"
expected=$(cat "$root/luci/version.txt")
[[ "$expected" == '0.1.0~test2' || "$expected" == '0.1.0~test3' ]]
[[ $(dpkg-query -W -f='${Version}' axion-luci) == "$expected" ]]
bash "$root/install-appstore.sh" "$root/appstore"
bash "$root/install-casaos.sh" --install "$root/casaos"
bash "$root/install-fan.sh" "$root/fan"
install -D -m 0644 "$root/network-plan.conf" /etc/axion/network-plan.conf
install -D -m 0644 "$root/gateway-local.conf" /etc/systemd/system/casaos-gateway.service.d/axion-local.conf
install -m 0755 "$root/axion-setup" /usr/local/sbin/axion-setup
install -m 0755 "$root/axion-status" /usr/local/sbin/axion-status
install -d /usr/share/doc/axion-stack
install -m 0644 "$root/luci/source.txt" /usr/share/doc/axion-stack/luci-source.txt
install -m 0644 "$root/luci/SHA256SUMS" /usr/share/doc/axion-stack/luci-SHA256SUMS
# No network cutover, DHCP server, WAN services, or new routes at image build.
systemctl --root=/ enable NetworkManager.service ModemManager.service
for unit in irqbalance.service hostapd.service nftables.service smbd.service nmbd.service nfs-server.service \
    docker.service docker.socket casaos-gateway.service casaos-message-bus.service \
    casaos-user-service.service casaos-local-storage.service casaos-app-management.service \
    casaos.service rclone.service axion-luci.service r3-control@fan.service r3-fan-web.service; do
    # Some units are static or masked. Do not mask or modify existing policy.
    if systemctl --root=/ is-enabled --quiet "$unit"; then
        systemctl --root=/ disable "$unit"
    fi
done
# Native IRQbalance is installed but not enabled until the local administrator opts in.
[[ $(dpkg-query -W -f='${Status}' irqbalance) == 'install ok installed' ]]
[[ $(systemctl --root=/ is-enabled irqbalance.service || true) == disabled ]]
# Credentials and keys are generated on the target, not in the image.
test ! -e /etc/axion-luci/native-write-enabled
test ! -e /etc/axion-luci/config/rpcd
test ! -e /etc/axion-luci/tls/key.pem
test ! -e /var/lib/r3-fan/key
test ! -e /usr/share/axion/router/router-rootfs.tar.gz
test ! -e /etc/systemd/system/axion-router.service
apt-get clean

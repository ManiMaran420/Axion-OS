#!/bin/bash
set -euo pipefail
[[ "$1" == noble && "$3" == bananapir3mini ]]
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends network-manager modemmanager \
    libmbim-utils libqmi-utils iproute2 iw usbutils nftables iptables iputils-ping util-linux python3 curl \
    ca-certificates openssl rclone samba samba-common-bin cifs-utils udevil \
    ntfs-3g exfatprogs mergerfs fuse3 smartmontools nvme-cli mmc-utils unzip
bash /tmp/overlay/axion-stack/install-casaos.sh --install /tmp/overlay/axion-stack/casaos
install -m 0755 /tmp/overlay/axion-stack/r3-stack /usr/local/sbin/r3-stack
install -D -m 0644 /tmp/overlay/axion-stack/network-plan.conf /etc/axion/network-plan.conf
install -d /usr/share/axion/router
cp -a /tmp/overlay/axion-stack/router/. /usr/share/axion/router/
(cd /usr/share/axion/router && sha256sum -c SHA256SUMS)
install -D -m 0644 /tmp/overlay/axion-stack/axion-router.service /etc/systemd/system/axion-router.service
install -m 0755 /tmp/overlay/axion-stack/r3-production /usr/local/sbin/r3-production
install -m 0644 /tmp/overlay/axion-stack/axion-production.service /etc/systemd/system/
install -m 0644 /tmp/overlay/axion-stack/axion-production.timer /etc/systemd/system/
systemctl --root=/ enable NetworkManager.service docker.service axion-router.service axion-production.timer
apt-get clean

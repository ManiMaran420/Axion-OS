#!/bin/bash
set -euo pipefail
[[ "$1" == noble && "$3" == bananapir3mini ]]
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends network-manager modemmanager \
    libmbim-utils libqmi-utils iproute2 iw usbutils nftables python3 curl \
    ca-certificates rclone samba samba-common-bin cifs-utils udevil \
    ntfs-3g exfatprogs mergerfs fuse3 smartmontools nvme-cli mmc-utils unzip
bash /tmp/overlay/axion-stack/install-casaos.sh --install /tmp/overlay/axion-stack/casaos
install -m 0755 /tmp/overlay/axion-stack/r3-stack /usr/local/sbin/r3-stack
install -D -m 0644 /tmp/overlay/axion-stack/network-plan.conf /etc/axion/network-plan.conf
systemctl --root=/ enable NetworkManager.service docker.service
apt-get clean

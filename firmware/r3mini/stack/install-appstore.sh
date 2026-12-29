#!/bin/bash
set -euo pipefail
root=$1
[[ $(dpkg --print-architecture) == arm64 ]]
(cd "$root" && sha256sum --strict -c SHA256SUMS && gpgv --keyring "$PWD/offline.gpg" dists/test/InRelease)
install -d /usr/share/axion/prebuilt /etc/apt/keyrings
cp -a "$root/." /usr/share/axion/prebuilt/
install -m 0644 "$root/offline.gpg" /etc/apt/keyrings/axion-offline.gpg
cat > /etc/apt/sources.list.d/axion-offline.sources <<'SOURCES'
Types: deb
URIs: file:/usr/share/axion/prebuilt
Suites: test
Components: main
Architectures: arm64
Signed-By: /etc/apt/keyrings/axion-offline.gpg
SOURCES
apt-get update
# Install only the exact pinned local packages. No unported app or OpenWrt binary.
apt-get install -y --no-install-recommends /usr/share/axion/prebuilt/pool/*.deb
while IFS= read -r pkg; do
    [[ $(dpkg-query -W -f='${Status}' "$pkg") == 'install ok installed' ]]
done < "$root/package-names.txt"
# First boot refreshes the local test data. No service is started in the chroot.
systemctl --root=/ enable axion-test-data.timer

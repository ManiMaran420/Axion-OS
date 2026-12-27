#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 1 ]] || { echo "Usage: $0 DEST" >&2; exit 2; }
dest=$(realpath -m "$1")
[[ ! -e "$dest" ]] || { echo "Router payload already exists: $dest" >&2; exit 1; }
release=2026.12.01-0122
source_commit=371bc8c38001bc0481b52a95363b5ca0eba06296
url="https://repo.superkali.me/bananawrt/firmware/v25.12/stable/$release"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
fetch() {
    curl --fail --location --proto '=https' --proto-redir '=https' \
        --retry 3 --max-time 600 "$1" -o "$2"
}
fetch "$url/firmware-info.json" firmware-info.json
jq -e --arg tag "$release" --arg commit "$source_commit" '
    .tag==$tag and .version_line=="v25.12" and .track=="stable" and
    .immortalwrt_version=="25.12.2" and .commit==$commit
' firmware-info.json >/dev/null
entry=$(jq -er '
    [.files | to_entries[] | select(.key | test("^[A-Za-z0-9._-]*bananapi_bpi-r3-mini[A-Za-z0-9._-]*squashfs-sysupgrade\\.itb$"))]
    | if length==1 then .[0] else error("Expected one R3 Mini sysupgrade FIT") end
    | [.key,.value.sha256] | @tsv
' firmware-info.json)
IFS=$'\t' read -r filename digest <<< "$entry"
[[ "$digest" =~ ^[0-9a-f]{64}$ ]]
fetch "$url/$filename" firmware.itb
printf '%s  firmware.itb\n' "$digest" | sha256sum -c -

# FIT images contain the root filesystem; never write a firmware image to disk devices.
mapfile -t nodes < <(fdtget -l firmware.itb /images)
index=-1
for i in "${!nodes[@]}"; do
    if [[ "${nodes[i]}" =~ ^rootfs([@-].*)?$ ]]; then
        [[ $index == -1 ]] || { echo 'Multiple FIT rootfs images' >&2; exit 1; }
        index=$i
    fi
done
[[ $index -ge 0 ]]
dumpimage -T flat_dt -p "$index" -o rootfs.squashfs firmware.itb
[[ $(head -c4 rootfs.squashfs) == hsqs ]]
unsquashfs -no-xattrs -no-progress -d rootfs rootfs.squashfs
root="$work/rootfs"
[[ -f "$root/bin/busybox" && -e "$root/sbin/init" ]]
readelf -h "$root/bin/busybox" | grep -q 'AArch64'
grep -q '25.12.2' "$root/etc/openwrt_release"
[[ -d "$root/etc" && ! -L "$root/etc" && -d "$root/etc/config" && ! -L "$root/etc/config" ]]
[[ -f "$root/etc/shadow" && ! -L "$root/etc/shadow" ]]

# The container uses the Armbian kernel and no physical devices.
rm -rf -- "$root/lib/modules" "$root/etc/modules.d" "$root/etc/modules-boot.d"
find "$root" -xdev \( -type b -o -type c -o -type p -o -type s \) -delete
find "$root" -xdev -type f -perm /6000 -exec chmod a-s {} +
mkdir -p "$root/usr/share/axion"
# Keep upstream package files, but do not run hardware defaults in a container.
if [[ -d "$root/etc/uci-defaults" && ! -L "$root/etc/uci-defaults" ]]; then
    mv "$root/etc/uci-defaults" "$root/usr/share/axion/uci-defaults-original"
    mkdir "$root/etc/uci-defaults"
fi
if [[ -d "$root/etc/rc.d" && ! -L "$root/etc/rc.d" ]]; then
    for link in "$root"/etc/rc.d/S*; do
        [[ -L "$link" ]] || continue
        service=$(basename "$(readlink "$link")")
        case "$service" in
            boot|system|log|rpcd|network|dnsmasq|firewall|uhttpd|dropbear|urandom_seed|done) ;;
            *) rm -- "$link" ;;
        esac
    done
fi
# Explicit isolated LAN configuration. No WAN is exposed on first boot.
rm -f -- "$root/etc/config/network" "$root/etc/config/dhcp" "$root/etc/config/firewall"
cat > "$root/etc/config/network" <<'UCI'
config interface 'loopback'
    option device 'lo'
    option proto 'static'
    option ipaddr '127.0.0.1'
    option netmask '255.0.0.0'

config interface 'lan'
    option device 'eth0'
    option proto 'static'
    option ipaddr '192.168.61.1'
    option netmask '255.255.255.0'
UCI
cat > "$root/etc/config/dhcp" <<'UCI'
config dnsmasq
    option domainneeded '1'
    option localservice '1'
    option noresolv '1'
    option port '0'

config dhcp 'lan'
    option interface 'lan'
    option ignore '1'
UCI
cat > "$root/etc/config/firewall" <<'UCI'
config defaults
    option input 'REJECT'
    option output 'ACCEPT'
    option forward 'REJECT'

config zone
    option name 'lan'
    list network 'lan'
    option input 'ACCEPT'
    option output 'ACCEPT'
    option forward 'REJECT'
UCI
# Lock root in the stored payload; first boot sets a unique password before start.
sed -i 's/^root:[^:]*:/root:!:/' "$root/etc/shadow"
grep -q '^root:!:' "$root/etc/shadow"
mkdir -p "$dest"
tar --numeric-owner --one-file-system --sort=name -czf "$dest/router-rootfs.tar.gz" -C "$root" .
cp firmware-info.json "$dest/firmware-info.json"
printf '%s/%s\n%s  firmware.itb\n' "$url" "$filename" "$digest" > "$dest/source.txt"
(cd "$dest"; sha256sum router-rootfs.tar.gz > SHA256SUMS)
echo 'BananaWRT rootfs prepared for offline Axion provisioning.'

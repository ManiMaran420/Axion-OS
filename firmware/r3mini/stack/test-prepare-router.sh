#!/bin/bash
set -euo pipefail
script=$(realpath "$(dirname "$0")/prepare-router.sh")
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
mkdir -p fixture/bin fixture/payload
printf fixture > fixture/payload/firmware.itb
digest=$(sha256sum fixture/payload/firmware.itb | cut -d' ' -f1)
jq -n --arg hash "$digest" '{tag:"2026.12.01-0122",version_line:"v25.12",track:"stable",immortalwrt_version:"25.12.2",commit:"371bc8c38001bc0481b52a95363b5ca0eba06296",files:{"immortalwrt-mediatek-filogic-bananapi_bpi-r3-mini-squashfs-sysupgrade.itb":{sha256:$hash}}}' > fixture/payload/firmware-info.json
cat > fixture/bin/curl <<'SH'
#!/bin/bash
set -eu
while [[ $# -gt 0 ]]; do
    case "$1" in
        https://*) url=$1; shift ;;
        -o) out=$2; shift 2 ;;
        *) shift ;;
    esac
done
case "$url" in
    */firmware-info.json) cp "$FIXTURE/firmware-info.json" "$out" ;;
    *-sysupgrade.itb) cp "$FIXTURE/firmware.itb" "$out" ;;
    *) exit 1 ;;
esac
SH
cat > fixture/bin/fdtget <<'SH'
#!/bin/sh
printf '%s\n' kernel-1 fdt-1 rootfs-1
SH
cat > fixture/bin/dumpimage <<'SH'
#!/bin/bash
[[ "$4" == 2 ]] || exit 1
while [[ $# -gt 0 ]]; do
    if [[ "$1" == -o ]]; then printf hsqs > "$2"; exit; fi
    shift
done
exit 1
SH
cat > fixture/bin/unsquashfs <<'SH'
#!/bin/bash
set -eu
mkdir -p rootfs/{bin,sbin,etc/config,etc/uci-defaults,etc/rc.d,usr/share,lib/modules,etc/modules.d}
touch rootfs/bin/busybox rootfs/sbin/init rootfs/etc/uci-defaults/hardware
printf '%s\n' 'DISTRIB_RELEASE="25.12.2"' > rootfs/etc/openwrt_release
printf '%s\n' 'root::0:0:99999:7:::' > rootfs/etc/shadow
ln -s ../init.d/network rootfs/etc/rc.d/S20network
ln -s ../init.d/mtd rootfs/etc/rc.d/S99mtd
SH
cat > fixture/bin/readelf <<'SH'
#!/bin/sh
echo 'Machine: AArch64'
SH
chmod +x fixture/bin/*
export FIXTURE="$PWD/fixture/payload"
export PATH="$PWD/fixture/bin:$PATH"
bash "$script" "$PWD/fixture/out"
(cd fixture/out; sha256sum -c SHA256SUMS)
tar -xOzf fixture/out/router-rootfs.tar.gz ./etc/shadow | grep '^root:!:'
tar -xOzf fixture/out/router-rootfs.tar.gz ./etc/config/network | grep 192.168.61.1
! tar -tzf fixture/out/router-rootfs.tar.gz | grep -q /etc/rc.d/S99mtd
printf tampered >> fixture/payload/firmware.itb
if bash "$script" "$PWD/fixture/bad-checksum"; then
    echo 'Tampered FIT accepted' >&2
    exit 1
fi
[[ ! -e fixture/bad-checksum ]]
jq '.commit="wrong"' fixture/payload/firmware-info.json > fixture/new.json
mv fixture/new.json fixture/payload/firmware-info.json
if bash "$script" "$PWD/fixture/bad-release"; then
    echo 'Wrong release accepted' >&2
    exit 1
fi
[[ ! -e fixture/bad-release ]]
echo 'Mocked router extraction and rejection checks passed.'

#!/bin/bash
set -euo pipefail
[[ $# == 1 || $# == 3 ]] || { echo 'Usage: build.sh VERIFIED_AXION_LUCI_DEB [TRUSTED_TEST3_SHA256 SOURCE_COMMIT]' >&2; exit 2; }
package=$(realpath "$1")
shift
cd "$(dirname "$0")/../../.."
here=firmware/r3mini/stack
overlay=userpatches/overlay/axion-stack
[[ ! -e "$overlay" && ! -e userpatches/customize-image.sh ]] || {
    echo 'Existing userpatches found. Use a fresh checkout.' >&2
    exit 1
}
bash "$here/test-native.sh"
mkdir -p "$overlay"
bash "$here/prepare-luci.sh" "$package" "$overlay/luci" "$@"
bash "$here/install-casaos.sh" --prepare "$overlay/casaos"
bash "$here/prepare-fan.sh" "$overlay/fan"
for file in install-casaos.sh install-fan.sh axion-setup axion-status; do
    install -m 0755 "$here/$file" "$overlay/$file"
done
install -m 0644 "$here/gateway-local.conf" "$overlay/gateway-local.conf"
install -m 0644 "$here/network-plan.conf" "$overlay/network-plan.conf"
install -m 0755 "$here/customize-image.sh" userpatches/customize-image.sh
./compile.sh build BOARD=bananapir3mini BRANCH=current RELEASE=noble \
    BUILD_MINIMAL=no BUILD_DESKTOP=no KERNEL_CONFIGURE=no EXPERT=yes \
    ENABLE_EXTENSIONS=docker-ce COMPRESS_OUTPUTIMAGE=sha,img,xz

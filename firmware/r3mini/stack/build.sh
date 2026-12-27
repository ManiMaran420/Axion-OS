#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../../.."
here=firmware/r3mini/stack
overlay=userpatches/overlay/axion-stack
[[ ! -e "$overlay" && ! -e userpatches/customize-image.sh ]] || {
    echo 'Existing userpatches found. Use a fresh checkout for this build.' >&2
    exit 1
}
python3 "$here/test-production.py"
mkdir -p "$overlay"
bash "$here/install-casaos.sh" --prepare "$overlay/casaos"
bash "$here/prepare-router.sh" "$overlay/router"
install -m 0755 "$here/install-casaos.sh" "$overlay/install-casaos.sh"
install -m 0755 "$here/r3-stack" "$overlay/r3-stack"
install -m 0644 "$here/network-plan.conf" "$overlay/network-plan.conf"
install -m 0644 "$here/axion-router.service" "$overlay/axion-router.service"
install -m 0755 "$here/r3-production" "$overlay/r3-production"
install -m 0644 "$here/axion-production.service" "$overlay/axion-production.service"
install -m 0644 "$here/axion-production.timer" "$overlay/axion-production.timer"
install -m 0755 "$here/customize-image.sh" userpatches/customize-image.sh
./compile.sh build BOARD=bananapir3mini BRANCH=current RELEASE=noble \
    BUILD_MINIMAL=no BUILD_DESKTOP=no KERNEL_CONFIGURE=no EXPERT=yes \
    ENABLE_EXTENSIONS=docker-ce COMPRESS_OUTPUTIMAGE=sha,img,xz

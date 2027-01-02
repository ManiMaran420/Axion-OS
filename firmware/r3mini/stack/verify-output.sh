#!/bin/bash
# Verify the actual compressed disk image. Never mount or write a physical disk.
set -euo pipefail
shopt -s nullglob
here=$(cd "$(dirname "$0")" && pwd)
images=()
for image in "${1:?image directory}"/*.img.xz; do
    [[ $image == *.bl2.img.xz ]] || images+=("$image")
done
[[ ${#images[@]} == 1 ]] || { echo 'Expected exactly one OS image'; exit 1; }
image=$(realpath "${images[0]}")
work=$(mktemp -d)
loop=
cleanup() {
    if mountpoint -q "$work/root"; then umount "$work/root" || return 1; fi
    if [[ -n $loop ]]; then losetup -d "$loop" || return 1; fi
    rm -rf "$work"
}
trap cleanup EXIT
mkdir "$work/root"
xz -dc -- "$image" > "$work/os.img"
loop=$(losetup --find --show --read-only --partscan "$work/os.img")
udevadm settle
mapfile -t roots < <(lsblk -lnpo NAME,FSTYPE "$loop" | awk '$2=="ext4"{print $1}')
[[ ${#roots[@]} == 1 ]] || { echo 'Expected one ext4 root partition'; exit 1; }
mount -o ro,noload "${roots[0]}" "$work/root"
python3 "$here/check-image.py" "$work/root"
python3 "$here/verify-clock.py" "$work/root"
echo 'Verified compressed Axion OS image'

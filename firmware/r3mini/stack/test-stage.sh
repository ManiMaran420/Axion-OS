#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'chmod u+w "$work/output"; rm -rf "$work"' EXIT
mkdir "$work/output"
printf 'fixture OS' > "$work/output/Axion.img.xz"
printf 'fixture BL2' > "$work/output/Axion.bl2.img.xz"
printf 'fixture FIP' > "$work/output/Axion.fip.bin.xz"
commit=0123456789abcdef0123456789abcdef01234567
chmod 0555 "$work/output"
stage() {
    bash stage-output.sh "$work/output" "$1" "$(id -u)" "$(id -g)" "$commit"
}
stage "$work/release"
(
    cd "$work/release"
    sha256sum --strict -c SHA256SUMS
    [[ $(cat source-commit.txt) == "$commit" ]]
    [[ $(find . -maxdepth 1 -type f | wc -l) == 3 ]]
    [[ $(stat -c '%u:%g' Axion.img.xz) == "$(id -u):$(id -g)" ]]
    [[ -w . && -r Axion.img.xz ]]
)
[[ ! -e "$work/output/SHA256SUMS" ]]
if stage "$work/release"; then
    echo 'Existing release directory accepted' >&2; exit 1
fi
chmod 0755 "$work/output"
cp "$work/output/Axion.img.xz" "$work/output/duplicate.img.xz"
if stage "$work/duplicate"; then
    echo 'Duplicate OS image accepted' >&2; exit 1
fi
rm "$work/output/duplicate.img.xz" "$work/output/Axion.img.xz"
if stage "$work/missing"; then
    echo 'Missing OS image accepted' >&2; exit 1
fi
ln -s Axion.bl2.img.xz "$work/output/Axion.img.xz"
if stage "$work/symlink"; then
    echo 'Symlink OS image accepted' >&2; exit 1
fi
echo 'Firmware artifact staging tests passed'

#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 1 ]] || { echo 'Usage: prepare-fan.sh DEST' >&2; exit 2; }
dest=$(realpath -m "$1")
[[ ! -e "$dest" ]]
commit=26ff0c81e71abc2a1712f25bd12e247908fba7ba
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch --quiet --depth=1 https://github.com/ManiMaran420/Axion-OS.git "$commit"
[[ $(git -C "$work" rev-parse FETCH_HEAD) == "$commit" ]]
base=firmware/r3mini/casaos-controls
git -C "$work" archive "$commit" "$base/fan" "$base/Apache-2.0.txt" | tar -xf - -C "$work"
mkdir -p "$dest"
for file in agent.py setup-key.py index.html web.py r3-control@fan.service r3-fan-web.service; do
    install -m 0644 "$work/$base/fan/$file" "$dest/$file"
done
install -m 0644 "$work/$base/Apache-2.0.txt" "$dest/LICENSE"
printf '%s\n' "ManiMaran420/Axion-OS $commit $base/fan" > "$dest/source.txt"
(cd "$dest" && sha256sum agent.py setup-key.py index.html web.py r3-control@fan.service r3-fan-web.service LICENSE > SHA256SUMS)

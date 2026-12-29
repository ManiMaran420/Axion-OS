#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 2 || $# == 4 ]] || { echo 'Usage: prepare-luci.sh PACKAGE DEST [TRUSTED_TEST3_SHA256 SOURCE_COMMIT]' >&2; exit 2; }
package=$(realpath "$1")
dest=$(realpath -m "$2")
[[ -f "$package" && ! -e "$dest" ]]
version='0.1.0~test2'
digest=304ca500c16b6f55c47aab67350c00237f997206ebbc4f2f619aa66788b394b5
source=36b4fc050878b590cd20db543a29363b3f01c80f
if [[ $# == 4 ]]; then
    version='0.1.0~test3'
    digest=$3
    source=$4
    [[ "$digest" =~ ^[0-9a-f]{64}$ && "$source" =~ ^[0-9a-f]{40}$ ]]
fi
printf '%s  %s\n' "$digest" "$package" | sha256sum --strict -c -
[[ $(dpkg-deb -f "$package" Package) == axion-luci ]]
[[ $(dpkg-deb -f "$package" Version) == "$version" ]]
[[ $(dpkg-deb -f "$package" Architecture) == arm64 ]]
mkdir -p "$dest"
install -m 0644 "$package" "$dest/axion-luci.deb"
printf '%s  axion-luci.deb\n' "$digest" > "$dest/SHA256SUMS"
printf '%s\n' "$version" > "$dest/version.txt"
printf '%s\n' "ManiMaran420/Axion-LuCI $version $source" > "$dest/source.txt"

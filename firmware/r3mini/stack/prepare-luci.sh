#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 2 || $# == 4 ]] || { echo 'Usage: prepare-luci.sh PACKAGE DEST [PINNED_TEST3_SHA256 SOURCE_COMMIT]' >&2; exit 2; }
package=$(realpath "$1")
dest=$(realpath -m "$2")
[[ -f "$package" && ! -e "$dest" ]]
# Accept only published, tested packages from the two pinned releases.
version=$(dpkg-deb -f "$package" Version)
case "$version" in
    '0.1.0~test3')
        digest=d19c8947518e443911af539c9f846e11dad34d8ae23916c3d66dbfe0671cb2f0
        source=4d25419a41a14d71a21d9cdbf66c94964b72c1f7
        ;;
    '0.1.0~test2')
        digest=304ca500c16b6f55c47aab67350c00237f997206ebbc4f2f619aa66788b394b5
        source=36b4fc050878b590cd20db543a29363b3f01c80f
        ;;
    *) echo 'Unrecognized Axion-LuCI version' >&2; exit 1 ;;
esac
# Optional explicit metadata is accepted only if it matches these pins.
if [[ $# == 4 ]]; then
    [[ "$version" == '0.1.0~test3' && "$3" == "$digest" && "$4" == "$source" ]] || {
        echo 'LuCI input metadata does not match the verified test3 release' >&2; exit 1
    }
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

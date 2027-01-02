#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
[[ $# == 5 ]] || { echo 'Usage: stage-output.sh IMAGE_DIR STAGE_DIR UID GID COMMIT' >&2; exit 2; }
source_dir=$(realpath -e -- "$1")
stage=$2
owner=$3
group=$4
commit=$5
[[ $owner =~ ^[0-9]+$ && $group =~ ^[0-9]+$ && $commit =~ ^[0-9a-f]{40}$ ]]
shopt -s nullglob
images=()
for image in "$source_dir"/*.img.xz; do
    [[ $image == *.bl2.img.xz ]] || images+=("$image")
done
[[ ${#images[@]} == 1 ]] || { echo 'Expected exactly one OS image' >&2; exit 1; }
image=${images[0]}
[[ -f $image && ! -L $image && -s $image ]]
name=${image##*/}
[[ $name =~ ^[a-zA-Z0-9._-]+\.img\.xz$ ]]
# Create a fresh staging directory independent of the root-owned build output.
mkdir -m 0700 -- "$stage"
install -m 0644 -o "$owner" -g "$group" -- "$image" "$stage/$name"
printf '%s\n' "$commit" > "$stage/source-commit.txt"
(
    cd "$stage"
    sha256sum -- "$name" > SHA256SUMS
    sha256sum --strict -c SHA256SUMS
)
chmod 0644 "$stage/source-commit.txt" "$stage/SHA256SUMS"
chown "$owner:$group" "$stage/source-commit.txt" "$stage/SHA256SUMS"
chmod 0755 "$stage"
chown "$owner:$group" "$stage"

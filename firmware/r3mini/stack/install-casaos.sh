#!/bin/bash
# Prepare verified ARM64 release payloads on the host; install in the chroot.
set -euo pipefail
[[ $# -eq 2 ]] || { echo "Usage: $0 --prepare DEST | --validate SOURCE | --smoke-test SOURCE | --install SOURCE" >&2; exit 2; }
mode=$1
payload=$(realpath -m "$2")
services=(casaos-gateway casaos-message-bus casaos-user-service casaos-local-storage casaos-app-management casaos)
configs=(gateway.ini message-bus.conf user-service.conf local-storage.conf app-management.conf casaos.conf)
fail() { printf 'CasaOS: %s\n' "$*" >&2; exit 1; }
require_file() { [[ -s "$1" ]] || fail "missing or empty file: $1"; }
require_executable() { [[ -s "$1" && -x "$1" ]] || fail "missing or non-executable binary: $1"; }

validate_payload() {
    local source="$1" sysroot="$1/sysroot" svc config metadata
    for svc in "${services[@]}"; do
        require_executable "$sysroot/usr/bin/$svc"
    done
    for svc in "${services[@]}" rclone; do
        require_file "$sysroot/usr/lib/systemd/system/$svc.service"
    done
    require_executable "$sysroot/usr/bin/casaos-cli"
    require_file "$sysroot/var/lib/casaos/www/index.html"
    for config in "${configs[@]}"; do
        [[ -s "$sysroot/etc/casaos/$config" || -s "$sysroot/etc/casaos/$config.sample" ]] \
            || fail "missing config: $config (or .sample)"
    done
    [[ -d "$source/catalog/Apps" ]] || fail "missing catalog/Apps"
    for metadata in category-list.json featured-apps.json recommend-list.json; do
        require_file "$source/catalog/$metadata"
    done
    [[ -n "$(find "$source/catalog/Apps" -name docker-compose.yml -type f -print -quit)" ]] \
        || fail "catalog contains no app docker-compose.yml files"
    require_file "$source/releases.sha256"
    require_file "$source/catalog-source.txt"
}
prepare() (
    [[ ! -e "$payload" ]] || { echo "Payload must not already exist: $payload" >&2; exit 1; }
    mkdir -p "$(dirname "$payload")"
    work=$(mktemp -d "$(dirname "$payload")/.casaos-preflight.XXXXXXXX")
    trap 'rm -rf "$work"' EXIT
    cd "$work"
    fetch() {
        curl --fail --location --proto '=https' --proto-redir '=https' \
            --retry 3 --max-time 300 "$1" -o "$2"
    }
    record() { sha256sum "$1" >> releases.sha256; }
    extract() {
        python3 - "$1" <<'PY'
import sys, tarfile
with tarfile.open(sys.argv[1], "r:gz") as archive:
    archive.extractall(".", filter="data")
PY
    }
    component() {
        local repo="$1" tag="$2" module="$3"
        local base="https://github.com/IceWhaleTech/$repo/releases/download/$tag"
        local file="linux-arm64-$module-$tag.tar.gz"
        fetch "$base/$file" "$file"
        fetch "$base/checksums.txt" "$repo-checksums.txt"
        awk -v file="$file" '$2 == file || $2 == "*"file {print}' "$repo-checksums.txt" > verify.sha256
        [[ $(wc -l < verify.sha256) -eq 1 ]]
        sha256sum -c verify.sha256
        record "$file"
        extract "$file"
    }
    component CasaOS-Gateway v0.4.4-1 casaos-gateway
    component CasaOS-MessageBus v0.4.5 casaos-message-bus
    component CasaOS-UserService v0.4.8 casaos-user-service
    # v0.4.4 ARM64 failed the published checksum; use the upstream
    # v0.4.5 prerelease and still require its published SHA256 to match.
    component CasaOS-LocalStorage v0.4.5 casaos-local-storage
    component CasaOS-AppManagement v0.4.8 casaos-app-management
    component CasaOS v0.4.15 casaos
    component CasaOS-CLI v0.4.4 casaos-cli
    ui=linux-all-casaos-v0.4.25.tar.gz
    fetch "https://github.com/IceWhaleTech/CasaOS-UI/releases/download/v0.4.25/$ui" "$ui"
    echo "390d399ba89aeba9ce2747ea58348acb0c86740fb55a6e617eb42a1d3f715bf5  $ui" | sha256sum -c -
    record "$ui"
    extract "$ui"

    # Seed the pinned Nexus Hub catalog. Containers still download on demand.
    nexus_commit=4f58d27b82d36f725bfbe4c91f8dd6802e3a87a9
    git init -q nexus
    git -C nexus fetch --quiet --depth=1 https://github.com/ManiMaran420/Nexus-Hub.git "$nexus_commit"
    [[ $(git -C nexus rev-parse FETCH_HEAD) == "$nexus_commit" ]]
    mkdir -p stage/catalog
    mv build/sysroot stage/sysroot
    git -C nexus archive "$nexus_commit" Apps category-list.json featured-apps.json recommend-list.json supported-languages.json store-config.json LICENSE NOTICE.md UPSTREAM.md \
        | tar -xf - -C stage/catalog
    [[ -z "$(find stage/catalog -type l -print -quit)" ]] || fail 'Catalog contains symlinks'
    printf '%s\n' "ManiMaran420/Nexus-Hub $nexus_commit" > stage/catalog-source.txt
    cp releases.sha256 stage/
    validate_payload "$work/stage"
    # Run the same offline install into an empty disposable root before kernel
    # compilation. Do not execute ARM64 binaries or start any host services.
    mkdir smoke-root
    install_payload "$work/stage" "$work/smoke-root"
    mv stage "$payload"
    echo 'Verified all CasaOS ARM64 archives, UI, catalog and service layout.'
)
install_payload() {
    local source="$1" root="${2%/}" svc config sample target
    validate_payload "$source"
    # Use the release sysroot, not the live installer (which starts Docker and services).
    mkdir -p "$root/"
    cp -a --no-preserve=ownership "$source/sysroot/." "$root/"
    find "$source/sysroot" -type f -printf '/%P\n' > "$root/var/lib/casaos/manifest"
    echo /var/lib/casaos/manifest >> "$root/var/lib/casaos/manifest"
    install -d "$root/var/lib/casaos"/{db,apps,appstore,conf} "$root/var/log/casaos" "$root/DATA"

    for config in "${configs[@]}"; do
        target="$root/etc/casaos/$config"
        sample="$target.sample"
        [[ -s "$target" ]] || cp -a "$sample" "$target"
        require_file "$target"
    done
    # Also install any additional upstream sample configs.
    shopt -s nullglob
    for sample in "$root"/etc/casaos/*.sample; do
        target=${sample%.sample}
        [[ -e "$target" ]] || cp -a "$sample" "$target"
    done
    sed -i 's/^port=.*/port=80/' "$root/etc/casaos/gateway.ini"
    grep -q '^port=80$' "$root/etc/casaos/gateway.ini" || fail "gateway port configuration failed"

    install -d "$root/var/lib/casaos/appstore/default"
    cp -a --no-preserve=ownership "$source/catalog/." "$root/var/lib/casaos/appstore/default/"
    # The pinned PsiTransfer template has a string port target and a shared
    # administrator password. Keep the original in the source payload only.
    local psi="$root/var/lib/casaos/appstore/default/Apps/PsiTransfer"
    if [[ -f "$psi/docker-compose.yml" ]] && grep -Eq 'PSITRANSFER_ADMIN_PASS:[[:space:]]+secret[[:space:]]*$' "$psi/docker-compose.yml"; then
        install -d "$root/usr/share/axion/quarantine"
        mv "$psi" "$root/usr/share/axion/quarantine/PsiTransfer"
        echo 'Excluded unsafe PsiTransfer template from Nexus Hub'
    fi
    install -m 0644 "$source/releases.sha256" "$root/var/lib/casaos/r3mini-release-checksums.txt"
    install -m 0644 "$source/catalog-source.txt" "$root/var/lib/casaos/nexus-catalog-source.txt"
    require_file "$root/var/lib/casaos/www/index.html"
    require_file "$root/var/lib/casaos/appstore/default/category-list.json"

    install -d "$root/usr/local/libexec"
    cat > "$root/usr/local/libexec/axion-wait-gateway" <<'GATE'
#!/usr/bin/python3
import pathlib
import socket
import time
import urllib.parse

def ready():
    path = pathlib.Path('/run/casaos/management.url')
    try:
        with socket.create_connection(('127.0.0.1', 80), timeout=1):
            pass
        raw = path.read_text().strip()
        url = urllib.parse.urlsplit(raw if '://' in raw else '//' + raw)
        if url.hostname not in ('localhost', '127.0.0.1', '::1', '::', '0.0.0.0') or not url.port:
            return False
        host = '::1' if url.hostname == '::1' else '127.0.0.1'
        with socket.create_connection((host, url.port), timeout=1):
            return True
    except (OSError, ValueError):
        return False

if __name__ == '__main__':
    deadline = time.monotonic() + 40
    consecutive = 0
    while time.monotonic() < deadline:
        consecutive = consecutive + 1 if ready() else 0
        if consecutive >= 3:
            break
        time.sleep(1)
    else:
        raise SystemExit('CasaOS gateway did not stabilize')
GATE
    chmod 0755 "$root/usr/local/libexec/axion-wait-gateway"
    for svc in "${services[@]}" rclone; do
        case "$svc" in
            casaos|casaos-user-service|casaos-local-storage)
                # Space retries across a gateway restart, with a bounded burst.
                local drop="$root/etc/systemd/system/$svc.service.d"
                install -d "$drop"
                printf '%s\n' '[Unit]' 'Wants=casaos-gateway.service' 'After=casaos-gateway.service' \
                    'StartLimitIntervalSec=90' 'StartLimitBurst=8' '[Service]' \
                    'ExecStartPre=/usr/local/libexec/axion-wait-gateway' \
                    'Restart=on-failure' 'RestartSec=5s' > "$drop/50-axion-retry.conf"
                ;;
        esac
        systemctl --root="${root:-/}" enable "$svc.service"
        systemctl --root="${root:-/}" is-enabled --quiet "$svc.service" || fail "could not enable $svc"
    done
    # Avoid enabling USB auto-mount or formatting any user drives.
    echo 'CasaOS binaries, UI, default catalog, configuration and services installed (offline).'
}

case "$mode" in
    --prepare) prepare ;;
    --validate) validate_payload "$payload" ;;
    --smoke-test)
        smoke_root=$(mktemp -d)
        trap 'rm -rf "$smoke_root"' EXIT
        install_payload "$payload" "$smoke_root"
        helper="$smoke_root/usr/local/libexec/axion-wait-gateway"
        test -x "$helper"
        for unit in casaos casaos-local-storage casaos-user-service; do
            grep -Fxq 'ExecStartPre=/usr/local/libexec/axion-wait-gateway' "$smoke_root/etc/systemd/system/$unit.service.d/50-axion-retry.conf"
        done
        python3 - "$helper" <<'CHECK'
import runpy, sys
from unittest.mock import patch
ready = runpy.run_path(sys.argv[1])['ready']
with patch('pathlib.Path.read_text') as read, patch('socket.create_connection') as connect:
    read.return_value = 'http://127.0.0.1:33977'
    assert ready()
    assert connect.call_args.args[0] == ('127.0.0.1', 33977)
    read.return_value = '[::]:34703'
    assert ready()
    assert connect.call_args.args[0] == ('127.0.0.1', 34703)
    read.return_value = '127.0.0.1:33977'
    connect.side_effect = [connect.return_value, ConnectionRefusedError()]
    assert not ready()
    connect.side_effect = None
    read.side_effect = FileNotFoundError()
    assert not ready()
    read.side_effect = None
    read.return_value = 'http://example.org:80'
    assert not ready()
CHECK
        grep -qx "RestartSec=5s" "$smoke_root/etc/systemd/system/casaos.service.d/50-axion-retry.conf"
        test ! -f "$smoke_root/usr/share/axion/quarantine/PsiTransfer/docker-compose.yml" || test ! -d "$smoke_root/var/lib/casaos/appstore/default/Apps/PsiTransfer"
        ;;
    --install)
        [[ "$(dpkg --print-architecture)" == arm64 ]] || fail "target must be arm64"
        require_executable /usr/bin/rclone
        install_payload "$payload" /
        ;;
    *) exit 2 ;;
esac

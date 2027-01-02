#!/bin/bash
# SPDX-License-Identifier: GPL-2.0-only
set -euo pipefail
cd "$(dirname "$0")"
for f in install-appstore.sh make-offline-repo.sh build.sh customize-image.sh prepare-luci.sh prepare-fan.sh install-fan.sh install-casaos.sh axion-setup axion-status; do
    bash -n "$f"
done
# Reject accidental use of the former embedded WRT system.
if grep -Eq 'prepare-router|r3-production|docker import|axion-router.service' build.sh ||
   grep -Eq 'prepare-router|r3-production|docker import|enable.*axion-router' customize-image.sh; then
    echo 'Legacy router integration found' >&2; exit 1
fi
grep -q 'prepare-luci.sh' build.sh
grep -q 'apt-get install -y "$root/luci/axion-luci.deb"' customize-image.sh
grep -q 'IPAddressDeny=any' gateway-local.conf
grep -q 'IPAddressAllow=localhost' gateway-local.conf
bash -n ../../../extensions/axion-r3-check.sh
grep -q "ENABLE_EXTENSIONS=docker-ce,axion-r3-check" build.sh
python3 test-image.py
bash -n stage-output.sh
bash test-stage.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
python3 -m py_compile prepare-appstore.py
grep -q 'prepare-appstore.py' build.sh
grep -q 'install-appstore.sh' customize-image.sh
grep -q 'kmod irqbalance' customize-image.sh
grep -q 'for unit in irqbalance.service' customize-image.sh
grep -q 'control-test.json' prepare-appstore.py
grep -q 'signing-test.json' prepare-appstore.py
printf 'not a bundle\n' > "$work/bad.tar.gz"
if python3 prepare-appstore.py "$work/bad.tar.gz" "$work/staged-appstore" appstore-lock.json; then
    echo 'Unverified App Store bundle accepted' >&2; exit 1
fi
test ! -e "$work/staged-appstore"
printf 'not a package\n' > "$work/bad.deb"
if bash prepare-luci.sh "$work/bad.deb" "$work/staged"; then
    echo 'Invalid LuCI package accepted' >&2; exit 1
fi
test ! -e "$work/staged"
# A well-formed ARM64 package with matching version fields is not enough:
# the release digest and source commitment must also match.
mkdir -p "$work/deb/DEBIAN"
printf '%s\n' 'Package: axion-luci' 'Version: 0.1.0~test3' 'Architecture: arm64' 'Maintainer: Test Fixture <test@example.invalid>' 'Description: Untrusted test fixture' > "$work/deb/DEBIAN/control"
dpkg-deb --build "$work/deb" "$work/tampered.deb"
if bash prepare-luci.sh "$work/tampered.deb" "$work/staged"; then
    echo 'Unverified package accepted' >&2; exit 1
fi
test ! -e "$work/staged"
if bash prepare-luci.sh "$work/tampered.deb" "$work/staged" "$(sha256sum "$work/tampered.deb" | cut -d' ' -f1)" 0000000000000000000000000000000000000000; then
    echo 'Caller-supplied digest bypassed release pin' >&2; exit 1
fi
test ! -e "$work/staged"
p="$work/payload"
mkdir -p "$p/sysroot/usr/bin" "$p/sysroot/usr/lib/systemd/system" "$p/sysroot/var/lib/casaos/www" "$p/sysroot/etc/casaos" "$p/catalog/Apps/sample"
for s in casaos-gateway casaos-message-bus casaos-user-service casaos-local-storage casaos-app-management casaos casaos-cli; do
    printf '#!/bin/sh\nexit 0\n' > "$p/sysroot/usr/bin/$s"
    chmod +x "$p/sysroot/usr/bin/$s"
done
for s in casaos-gateway casaos-message-bus casaos-user-service casaos-local-storage casaos-app-management casaos rclone; do
    printf '[Unit]\nDescription=Test fixture\n[Service]\nExecStart=/bin/true\n[Install]\nWantedBy=multi-user.target\n' > "$p/sysroot/usr/lib/systemd/system/$s.service"
done
for s in gateway.ini message-bus.conf user-service.conf local-storage.conf app-management.conf casaos.conf; do
    printf 'port=\n' > "$p/sysroot/etc/casaos/$s.sample"
done
printf '<html></html>\n' > "$p/sysroot/var/lib/casaos/www/index.html"
for s in category-list.json featured-apps.json recommend-list.json; do printf '{}\n' > "$p/catalog/$s"; done
printf 'services: {}\n' > "$p/catalog/Apps/sample/docker-compose.yml"
printf 'test source\n' > "$p/catalog-source.txt"
printf 'test checksums\n' > "$p/releases.sha256"
bash install-casaos.sh --validate "$p"
bash install-casaos.sh --smoke-test "$p"
rm "$p/catalog-source.txt"
if bash install-casaos.sh --validate "$p"; then
    echo 'Missing catalog provenance accepted' >&2; exit 1
fi
echo 'Native profile static checks and offline install fixture passed.'

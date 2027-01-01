#!/bin/bash
set -euo pipefail
cd "$1"
# Trust is anchored by the image build's exact pinned bundle digest. This key is
# generated for the immutable offline snapshot only; it is never used for remote updates.
export GNUPGHOME
GNUPGHOME=$(mktemp -d)
chmod 0700 "$GNUPGHOME"
trap 'gpgconf --kill gpg-agent; rm -rf "$GNUPGHOME"' EXIT
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key 'Axion immutable image snapshot <offline@example.invalid>' rsa2048 sign 0
dir=dists/test/main/binary-arm64
mkdir -p "$dir"
dpkg-scanpackages pool /dev/null > "$dir/Packages"
gzip -n -c "$dir/Packages" > "$dir/Packages.gz"
apt-ftparchive -o APT::FTPArchive::Release::Origin=Axion-Offline -o APT::FTPArchive::Release::Suite=test -o APT::FTPArchive::Release::Codename=test -o APT::FTPArchive::Release::Architectures=arm64 -o APT::FTPArchive::Release::Components=main release dists/test > Release.tmp
mv Release.tmp dists/test/Release
gpg --batch --export > offline.gpg
gpg --batch --yes --clearsign -o dists/test/InRelease dists/test/Release
gpgv --keyring "$PWD/offline.gpg" dists/test/InRelease

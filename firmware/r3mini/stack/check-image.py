"""Check the mounted R3 Mini image without executing target binaries."""
from pathlib import Path
import sys

BOOT = 'boot/extlinux/extlinux.conf'
DTB = 'dtb/mediatek/mt7986a-bananapi-bpi-r3-mini.dtb'
POLICY = 'etc/systemd/system/casaos-gateway.service.d/axion-local.conf'
EXEC = ('usr/local/sbin/axion-setup', 'usr/local/sbin/axion-status',
        'usr/local/libexec/axion-wait-gateway')
FILES = [BOOT, 'boot/' + DTB, POLICY, *EXEC] + """
boot/Image
boot/uInitrd
usr/share/doc/axion-stack/luci-source.txt
opt/r3-fan/agent.py
etc/axion/network-plan.conf
etc/apt/keyrings/axion-offline.gpg
etc/apt/sources.list.d/axion-offline.sources
usr/share/axion/prebuilt/dists/test/InRelease
var/lib/casaos/www/index.html
""".split()
CLIENTS = ('casaos', 'casaos-local-storage', 'casaos-user-service')
DROP = 'etc/systemd/system/{}.service.d/50-axion-retry.conf'
FORBIDDEN = ('etc/axion-luci/native-write-enabled', 'etc/axion-luci/config/rpcd',
             'etc/axion-luci/tls/key.pem', 'var/lib/r3-fan/key',
             'usr/share/axion/router/router-rootfs.tar.gz',
             'etc/systemd/system/axion-router.service')


def verify(root):
    for name in FILES:
        path = root / name
        if not path.resolve().is_relative_to(root) or not path.is_file() or not path.stat().st_size:
            raise ValueError(f'Missing or invalid image file {name}')
    for name in FORBIDDEN:
        if (root / name).exists() or (root / name).is_symlink():
            raise ValueError(f'Unexpected image file {name}')
    for name in EXEC:
        if not (root / name).stat().st_mode & 0o100:
            raise ValueError(f'Not executable {name}')
    boot = (root / BOOT).read_text().splitlines()
    if not any(line.strip().lower() in ('fdt /boot/' + DTB, 'fdt /' + DTB) for line in boot):
        raise ValueError('Missing R3 Mini boot DTB reference')
    policy = (root / POLICY).read_text().splitlines()
    if not {'IPAddressDeny=any', 'IPAddressAllow=localhost'} <= set(policy):
        raise ValueError('Missing CasaOS local access policy')
    for client in CLIENTS:
        lines = (root / DROP.format(client)).read_text().splitlines()
        if 'ExecStartPre=/usr/local/libexec/axion-wait-gateway' not in lines:
            raise ValueError(f'Missing gateway check for {client}')
    installed = set()
    for block in (root / 'var/lib/dpkg/status').read_text().split('\n\n'):
        fields = dict(line.split(': ', 1) for line in block.splitlines()
                      if not line.startswith(' ') and ': ' in line)
        if fields.get('Status') == 'install ok installed':
            installed.add(fields.get('Package'))
    missing = {'axion-luci', 'axion-compat', 'axion-actf', 'axion-appstore',
               'network-manager', 'modemmanager', 'nftables', 'nvme-cli'} - installed
    if missing:
        raise ValueError(f'Missing installed packages {sorted(missing)}')


if __name__ == '__main__':
    verify(Path(sys.argv[1]).resolve())
    print('Axion final image checks passed')

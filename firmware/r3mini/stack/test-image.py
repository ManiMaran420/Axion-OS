"""Exercise the image gate on a synthetic root."""
from pathlib import Path
import runpy
import tempfile

gate = runpy.run_path(str(Path(__file__).with_name('check-image.py')))
with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp).resolve()

    def put(name, data):
        path = root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data)
        return path

    for item in gate['FILES']:
        put(item, 'fixture')
    for item in gate['EXEC']:
        (root / item).chmod(0o755)
    put(gate['BOOT'], '  fdt /boot/' + gate['DTB'])
    put(gate['POLICY'], '[Service]\nIPAddressAllow=localhost\nIPAddressDeny=any\n')
    for unit in gate['CLIENTS']:
        put(gate['DROP'].format(unit), 'ExecStartPre=/usr/local/libexec/axion-wait-gateway')
    packages = 'axion-luci axion-compat axion-actf axion-appstore network-manager modemmanager nftables nvme-cli'
    put('var/lib/dpkg/status', ''.join(f'Package: {p}\nStatus: install ok installed\n\n'
                                      for p in packages.split()))
    gate['verify'](root)
    for name in [*gate['FILES'], 'var/lib/dpkg/status',
                 *(gate['DROP'].format(u) for u in gate['CLIENTS'])]:
        path = root / name
        data = path.read_text()
        path.write_text('')
        try:
            gate['verify'](root)
        except ValueError:
            pass
        else:
            raise RuntimeError(f'Accepted missing content in {name}')
        path.write_text(data)
    for name in gate['FORBIDDEN']:
        path = put(name, '')
        try:
            gate['verify'](root)
        except ValueError:
            pass
        else:
            raise RuntimeError(f'Accepted {name}')
        path.unlink()
    gate['verify'](root)
print('Image fixture and negative tests passed')

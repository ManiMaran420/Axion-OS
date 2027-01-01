"""Validate the boot menu and MMC properties in the built DTBs."""
from pathlib import Path
import runpy
import subprocess
import sys

clock = runpy.run_path(str(Path(__file__).with_name('clock-menu.py')))


def verify_menu(text):
    marker = '\nlabel ' + clock['LABEL'] + '\n'
    if text.count(marker) != 1:
        raise ValueError('Missing or duplicate 208 MHz menu entry')
    normal, _ = text.split(marker)
    if clock['menu'](normal.rstrip() + '\n') != text:
        raise ValueError('Unexpected default or experimental boot arguments')


def read(dtb, prop, kind='u'):
    return subprocess.check_output(['fdtget', '-t', kind, str(dtb),
                                    '/soc/mmc@11230000', prop], text=True).strip()


def verify(root):
    boot = root / 'boot'
    verify_menu((boot / 'extlinux/extlinux.conf').read_text())
    for suffix, hz in (('.dtb', 200000000), ('-208.dtb', 208000000)):
        dtb = boot / (clock['DT'] + suffix)
        assert int(read(dtb, 'max-frequency')) == hz
        assert int(read(dtb, 'bus-width')) == 8
        read(dtb, 'mmc-hs400-1_8v', 's')
        props = subprocess.check_output(['fdtget', '-p', str(dtb),
                                         '/soc/mmc@11230000'], text=True).splitlines()
        assert ('axion,hs400-208-test' in props) == (hz == 208000000)
    print('Verified actual DTBs and default/208 MHz boot entries')


if __name__ == '__main__':
    verify(Path(sys.argv[1]).resolve())

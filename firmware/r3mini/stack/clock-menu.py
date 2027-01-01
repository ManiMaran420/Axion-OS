"""Install a non-default, board-specific eMMC overclock entry."""
from pathlib import Path
import re
import sys

DT = 'dtb/mediatek/mt7986a-bananapi-bpi-r3-mini'
LABEL = 'Axion-HS400-208-TEST'


def menu(original):
    labels = list(re.finditer(r'(?im)^[ \t]*label[ \t]+(\S+)[ \t]*$', original))
    if len(labels) != 1 or labels[0][1] == LABEL:
        raise ValueError('Expected one normal R3 Mini boot entry')
    normal = labels[0][1]
    defaults = re.findall(r'(?im)^\s*default[ \t]+(\S+)', original)
    if defaults and defaults != [normal]:
        raise ValueError('Unexpected default')
    header = original[:labels[0].start()]
    if not defaults:
        header = f'default {normal}\n' + header
    if not re.search(r'(?im)^\s*timeout\s+', original):
        header += 'timeout 50\n'
    entry = original[labels[0].end():].rstrip()
    if not re.search(r'(?im)^\s*append\s+.*root=', entry):
        raise ValueError('Missing root argument')
    test, count = re.subn(r'(?im)^([ \t]*fdt[ \t]+/(?:boot/)?' + re.escape(DT) +
                          r')\.dtb[ \t]*$', r'\1-208.dtb', entry)
    if count != 1:
        raise ValueError('Expected the R3 Mini device tree')
    return header + original[labels[0].start():].rstrip() + '\n\nlabel ' + LABEL + test + '\n'


if __name__ == '__main__':
    boot = Path(sys.argv[1]).resolve() / 'boot'
    dtb = boot / (DT + '-208.dtb')
    if not dtb.resolve().is_relative_to(boot.resolve()) or b'axion,hs400-208-test\0' not in dtb.read_bytes():
        raise ValueError('Missing experimental 208 MHz DTB or stale kernel package')
    config = boot / 'extlinux/extlinux.conf'
    config.write_text(menu(config.read_text()))

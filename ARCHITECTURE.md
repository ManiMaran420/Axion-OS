# Architecture

**Small hardware. Serious computing.**

Primary target: Banana Pi R3 Mini / MediaTek MT7986A.

```text
Armbian build framework
  -> board and family configuration
  -> ATF / U-Boot / Linux / device tree
  -> Debian or Ubuntu root filesystem
  -> OS image and build artifacts
```

| Layer | Location |
| --- | --- |
| Build entry | [compile.sh](compile.sh), `lib/` |
| Board target | [bananapir3mini.csc](config/boards/bananapir3mini.csc) |
| Platform patches | `patch/` |
| Packages and extensions | `packages/`, `extensions/` |
| Python dependencies | [requirements.txt](requirements.txt) |
| CI and build action | `.github/workflows/`, [action.yml](action.yml) |

The target is community supported. It uses the Filogic family, current kernel branch and eMMC boot configuration.

Keep existing bootloader and recovery procedures. Test modified storage configurations on recoverable hardware before release.

See the [original build guide](UPSTREAM.md).

## Native R3 router and NAS stack (TEST)

See the [R3 stack](firmware/r3mini/stack/README.md).

- Axion OS: Armbian, drivers, systemd and hardware services.
- Axion-LuCI: native system and router console, currently read-only.
- Nexus Hub: CasaOS, storage and Docker applications.

No embedded WRT system. Use native Linux network services. No live network cutover at installation.

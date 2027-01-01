<div align="center">
  <img src="assets/axion/banner.svg" alt="Axion OS — Power in Every Core." width="720">
</div>

# Axion OS — R3 Mini

**Unlock hardware. Maximize efficiency. Empower users.**

An independent fork of [armbian/build](https://github.com/armbian/build), focused on embedded computing for the Banana Pi R3 Mini.

## Purpose

Lean. Powerful. Stable. Open.

- ARM64 embedded computing.
- Expanded eMMC and NVMe validation.
- 5G connectivity and hardware monitoring.
- Docker and home-server integration.
- Reliable boot and recovery.

Hardware compatibility still requires board validation. The native TEST profile is an experimental image build.

## Build and contribute

- [Original Armbian build guide](UPSTREAM.md) — build requirements, commands and documentation.
- [Board configuration](config/boards/bananapir3mini.csc) — community-supported `bananapir3mini` target.
- [Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [Fork contributions](CONTRIBUTING-AXION.md).
- [Fork Actions](https://github.com/ManiMaran420/Axion-OS/actions) — build status and available artifacts.

The [native R3 TEST profile](firmware/r3mini/stack/README.md) builds Axion OS with Axion-LuCI, CasaOS and Nexus Hub preinstalled. It replaces the former embedded WRT profile. The stable channel and upstream Armbian toolchain remain unchanged.

## Special thanks

**Our sincere gratitude to the Armbian team, its maintainers and every upstream contributor. Their dedication and extraordinary work made Axion OS possible.**

Special thanks to Igor Pecovnik and SuperKali, the R3 Mini board maintainer. Full respect to Linux, Debian, Ubuntu and the open-source community.

## Licensing

The original [GPL v2 license](LICENSE), [credits](CREDITS.md) and component licenses remain intact.

See [NOTICE](NOTICE.md) for attribution. This fork is not an official Armbian product or affiliated with unrelated AxionOS projects.

**Built on open foundations. Engineered for more.**

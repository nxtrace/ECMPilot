# Download ECMPilot

Choose the signed kit for OpenWrt or ImmortalWrt 24.10, 25.12 or experimental SNAPSHOT. **x86_64** is supported. **ARM64** kits are experimental and tested in QEMU only. Check `DISTRIB_ARCH` in `/etc/openwrt_release`.

The router must control the source port of new IPv4 TCP connections. Verify the mapping behind another NAT. Use a stable TCP service that allows probes. [Memory guide](compatibility.md#memory-tiers) · 256 MiB for light use, 384 MiB for a few targets, 512 MiB recommended, 1 GiB for more headroom.

[Check fit](guide/fit.md) · [Pre-installation checklist](start/preflight.md) · [Tested versions](compatibility.md)

## Router installation

<!-- install-paths -->[One-click install](install.md#quick-install) · [AI agent](install.md#ai-install) · [Manual / offline](install.md#manual-install)

The full kit contains the core and both LuCI views. Use it for a core-only installation too. [Installation guide](install.md) · [Upgrade or roll back](start/upgrade.md)

<!-- interactive -->

<a id="anchor"></a>

## Linux anchor server

Run ECMPilot Anchor on an authorized Linux host. Check the client’s actual public egress before using the authenticated pair. The router uses the kit above.

[Installer](guide/anchor-server.md#install-anchor) · [Standalone files and signatures](guide/anchor-server.md#server-files) · [Docker Compose](guide/anchor-server.md#docker-compose) · [TCP check](guide/cgnat.md#tcp-check)

<!-- anchor-downloads -->[See published server files](https://ecmpilot.nxtrace.org/en/download#anchor)

<a id="panel-update"></a>

## LuCI only for v1.0.0 · x86_64

**1.0.0-r2** adds English and Chinese help to both dashboards. The core and LuCI must **both** be installed at `1.0.0-r1` before updating. The installer updates only LuCI. Save drafts and keep a separate management connection open because reloading rpcd may sign you out. [Update and rollback](start/upgrade.md)

<!-- panel -->

## Verify the publisher

Keep each release in its own directory. Download the archive, `SHA256SUMS`, `SHA256SUMS.sig` and `ecmpilot.pub` together. Authenticate the publisher independently. Compare `sha256sum ecmpilot.pub` with the matching release notes or the table below.

| Release and verification files | Public key SHA-256 |
| --- | --- |
<!-- release-key -->
| [Full kit v1.5.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.1) | `6a62a62327a8384f1c4c680f7c4e2eba7721e297a12da1be413db44fdccea47b` |
| [Full kit v1.5.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.0) | `e18adb7c3069a77032a32a1c9435b1135a6270f8faee8350926c8130bc9f0111` |
| [Full kit v1.4.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.4.0) | `625c1ce12d4be71e5b59bbbbba5af6855f2115a273e63f487c00539f7f0671b6` |
| [Full kit v1.3.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.3.0) | `b24c53bd1a4d279653ccd4dc6ad680aa3e58f8dbba598c79b83e30f83a1fb68a` |
| [Full kit v1.2.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.1) | `0f4ad38b2f57db7e29e0b93e274f41a2ffe4b4dfb59c40c09f51dd1b1d077159` |
| [Full kit v1.2.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.0) | `8b3b8bc834f507a9972a4ec310e6577e73afd85d2ce654f38b7e874cf2c9b9e6` |
| [Full kit v1.1.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.1.0) | `fbf5babe44299d989081eb6d964819ab622346bb5db062f7b71f975c89ba436a` |
| [Full kit v1.0.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) | `23294e9c4ce68b58e33b48c12fed829006b361454f952a358b3da7f253ec9570` |
| [Full kit v1.0.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) | `a3424eb46d8b6726abeee7c79cf1158807729b2d09e1dcab9bc6f26b0336700e` |
| [LuCI update 1.0.0-r2](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) | `cb749f79d16a702925dc2a7f47d1ea576309d4c8c80638bf44d3b386bb873937` |

The kits use different keys. Follow the matching guide to verify the signature and archive before unpacking. Stop if any check fails.

## Other downloads

- [Bilingual offline manual](https://ecmpilot.nxtrace.org/ECMPilot-handbook.zip) · [SHA-256](https://ecmpilot.nxtrace.org/ECMPilot-handbook.zip.sha256). Unpack and open `index.html`.
- [Disabled configuration examples](configuration.md) · [JSON schemas](reference/versions.md)
- [AI reference packs](development/ai.md) · [Field measurements](results.md) · [Source and release history](development/changes.md)

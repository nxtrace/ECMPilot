<p align="center"><img src="docs/assets/logo.png" width="116" height="116" alt=""></p>

<h1 align="center">ECMPilot</h1>
<p align="center">Select TCP source ports with lower measured latency on the WAN you already use.</p>
<p align="center">
  <a href="https://github.com/nxtrace/ECMPilot/actions/workflows/ci.yml"><img src="https://github.com/nxtrace/ECMPilot/actions/workflows/ci.yml/badge.svg" alt="Build and verify"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0--only-2160cd" alt="GPL-3.0-only"></a>
  <a href="docs/compatibility.md"><img src="https://img.shields.io/badge/OpenWrt%20%2B%20ImmortalWrt-24.10%20%7C%2025.12-008674" alt="OpenWrt and ImmortalWrt 24.10 and 25.12"></a>
</p>

[简体中文](README.zh-CN.md) · [Handbook](https://ecmpilot.nxtrace.org/en/) · [Configuration](docs/configuration.md) · [Field results](docs/results.md)

A TCP tunnel can spend hours on a slow path. Where equal-cost multipath routing (ECMP) uses the source port to choose a path, a different port may lower handshake latency. ECMPilot tests ports on your current WAN and reserves faster ones for new proxy, tunnel and cross-region connections. Existing connections keep their NAT bindings.

## Check your setup

| Requirement | What to check |
| --- | --- |
| System | OpenWrt or ImmortalWrt 24.10, 25.12 or experimental SNAPSHOT with Linux 6.6+, fw4, nftables NAT and Conntrack |
| Architecture | x86_64 and four experimental ARM64 variants (QEMU only). 256 MiB for light use, 384 MiB for a few targets, 512 MiB recommended, 1 GiB for more headroom. |
| Network | **Public IPv4 and some CGNAT networks are supported.** OpenWrt must be able to assign the outgoing source port for new IPv4 TCP connections it opens or forwards. |
| Service | Use a public IPv4 address or a hostname whose public IPv4 you can verify, a stable TCP port and permission for periodic short connections. |

Your WAN doesn’t need a dedicated public IPv4 address. One WAN is enough, and a dynamic address works. PPPoE and server administration rights are optional. Behind CGNAT, a routed modem or multiple NAT layers, [check the mapping](docs/start/preflight.md). Try standard selection first when the service sees the same public IP and port on reconnect.

**[Check fit](https://ecmpilot.nxtrace.org/en/guide/fit)** · **[CGNAT options](docs/guide/cgnat.md)** · [Pre-installation checklist](docs/start/preflight.md) · [Tested firmware](docs/compatibility.md) · [Downloads and signatures](https://ecmpilot.nxtrace.org/en/download)

When the same TCP source port gets a different public mapping after reconnecting, consider **experimental anchoring** in v1.1.0 or later. It is off by default and enabled per target. Start in observation mode. Service traffic stays direct. Kits through v1.0.1 lack this feature.

Host [ECMPilot Anchor](docs/guide/anchor-server.md) on an authorized Linux server. Choose the [installer](https://ecmpilot.nxtrace.org/en/guide/anchor-server#install-anchor), a [standalone download](https://ecmpilot.nxtrace.org/en/download#anchor) or [Docker Compose](docs/guide/anchor-server.md#docker-compose). Both default TCP listeners, 34125 and 34126, share a dedicated key. Allow only the client’s actual public egress. [Check the mapping](docs/guide/cgnat.md#tcp-check) · [Agent pack](https://ecmpilot.nxtrace.org/en/ai/cgnat.txt)

## When it helps

A Beijing–Frankfurt tunnel showed RTT bands near 129 and 140 ms. The [original experiment](docs/guide/origin.md) kept the fastest open socket. ECMPilot selects source ports for future connections.

- **Test first.** Start in observation mode and compare random controls with port retests. In this mode matched new flows use ordinary-range NAT.
- **Enable per target.** Live mode assigns recently verified ports. No available port means immediate ordinary-range fallback. A shortage never queues an application connection.
- **Check the result.** Compare real TCP handshake RTT, retransmissions and P95 with random probes from the same period. Upstream remapping, a different return path or a change in the ECMP hash can erase the benefit.

## What we measured

An earlier deployment of this selection algorithm covered 24 targets on three uplinks. Of 3,636 new connections, 3,626 received a preferred port and ten used ordinary fallback. All received a handshake response. The connection-weighted improvement in mean handshake RTT was **4.15%** in the matched capture windows. One target had a worse P95.

The field observation was short and used random TCP probes as a reference. Results depend on the network. [Read the sample counts and limitations](docs/results.md).

[![Dashboard with two latency and connection charts](docs/assets/guide/en/overview.png)](docs/assets/guide/en/overview.png)

*LuCI 1.0.0-r2 · Sample data.* [Mobile](docs/assets/screen/next-phone.png) · [Dark](docs/assets/guide/en/overview-dark.png) · [Port details](docs/assets/guide/en/ports.png) · [Classic](docs/assets/guide/en/classic.png)

## Deploy

[Check your setup](docs/start/preflight.md) → [Choose a service](docs/start/prepare.md) → [Install](docs/install.md) → [Add one target](docs/start/first-target.md) → [Verify a new connection](docs/start/verify.md) → [Diagnose a miss](docs/troubleshooting/hits.md)

| Component | Purpose |
| --- | --- |
| `ecmp-optimizer` | Standalone Go service, UCI, procd and ubus |
| `luci-app-ecmp-optimizer` | Optional LuCI package with the Vue / Naive UI dashboard and classic fallback |
| `ECMPilot-v1.5.0-<arch>.tar.gz` | Both APK and IPK packages, signed checksums and an installer |

- **Auto-update** is off by default. The header shows the running version. Enable stable updates in [Settings → Maintenance](docs/start/upgrade.md#auto-update).
- **Install v1.5.0** · [One-click](https://ecmpilot.nxtrace.org/en/install#quick-install) · [AI assistance](https://ecmpilot.nxtrace.org/en/install#ai-install) · [Manual and offline](https://ecmpilot.nxtrace.org/en/install#manual-install). The core and optional LuCI are `1.5.0-r1`. New installations start disabled.
- **First setup.** Open **Services → ECMPilot** and [check the WAN](https://ecmpilot.nxtrace.org/en/start/first-target#guided-setup). Confirm observation and selection separately. Open a fresh TCP connection to verify assignment.
- **v1.0.0 LuCI only · x86_64.** The [1.0.0-r2 update](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) adds bilingual help. Both packages must already be at `1.0.0-r1`. Use the [update's own key and rollback instructions](docs/start/upgrade.md).

## Reference

- [Algorithm, NAT boundaries and safety](docs/design.md)
- [All UCI options](docs/configuration.md) · [Single WAN](examples/single-wan.uci) · [Multiple WANs](examples/multi-wan.uci)
- [Troubleshooting](docs/install.md#troubleshooting) · [Rollback](docs/start/upgrade.md) · [Uninstall](docs/start/uninstall.md)
- [Build from source](docs/build.md) · [Changes](CHANGELOG.md) · [Contribute](CONTRIBUTING.md) · [Report a vulnerability](SECURITY.md)

Copyright © 2026 ECMPilot contributors. Project code is licensed under [GPL-3.0-only](LICENSE), without warranty. [Third-party licenses and corresponding source](NOTICE.md).

# System requirements and support

[简体中文](zh/compatibility.md) · [Installation](install.md) · [Resource protection](design.md#load-protection)

For OpenWrt and ImmortalWrt, match both `DISTRIB_RELEASE` and `DISTRIB_ARCH` in `/etc/openwrt_release`. **x86_64** is fully supported. **ARM64** support is experimental.

**Public IPv4 and some CGNAT networks are supported.** A private IPv4 on the WAN is fine when OpenWrt controls the outgoing TCP source port. The remote service needs a public IPv4 address, a stable TCP port and permission for periodic probes. [Check fit](guide/fit.md)

<!-- interactive -->

## Supported x86_64 families

| System | Verified release | Kernel | Package |
| --- | --- | --- | --- |
| OpenWrt 25.12 | 25.12.7 | 6.12.122 | APK |
| ImmortalWrt 25.12 | 25.12.2 | 6.12.103 | APK |
| OpenWrt 24.10 | 24.10.8 | 6.6.144 | IPK |
| ImmortalWrt 24.10 | 24.10.7 | 6.6.159 | IPK |

Use Linux 6.6 or later with fw4, nftables NAT and Conntrack. Check kernel modules and package feeds on other patch releases. The installer checks architecture and release family. Verify the firmware and network stack separately.

Use the [v1.5.1 kit](download.md) for a new installation or a full upgrade. Both packages are `1.5.1-r1`. The [standalone LuCI update](download.md#panel-update) only applies to the original `1.0.0-r1` pair.

## Experimental ARM64

`aarch64_generic`, `aarch64_cortex-a53`, `aarch64_cortex-a72`, `aarch64_cortex-a76` are separate package targets. Use the exact name from the firmware. The four versions above were tested with QEMU in GitHub Actions. Board drivers, forwarding performance and hardware offload on physical devices remain unverified.

## Memory and storage

<a id="memory-tiers"></a>

Nominal RAM helps size the router. The service selects a reserve from kernel-visible `MemTotal` and reacts to `MemAvailable`. Kernel reservations can make the visible total smaller. Check both fields in `/proc/meminfo` under the usual workload.

| Nominal RAM | Visible total in MiB | Slow below | Pause below | Suggested use |
| --- | ---: | ---: | ---: | --- |
| 256 MiB | (192, 256] | 64 MiB | 32 MiB | Light use. Start with one target and a pool of 32. |
| 384 MiB | (256, 384] | 96 MiB | 48 MiB | A few targets with little background load. |
| 512 MiB | (384, 512] | 128 MiB | 64 MiB | Recommended starting point for regular use. |
| 768 MiB | (512, 768] | 192 MiB | 96 MiB | Intermediate rule, no separate guest run. |
| ≥ 1 GiB | > 768 | 256 MiB | 128 MiB | More room for multiple services. |

The 256, 384, 512 and 1024 MiB checks used virtual x86_64 routers running OpenWrt 25.12.7. Allow extra memory for LuCI, history and other services. These thresholds apply to available system memory. The service has separate RSS limits of 24 and 32 MiB. Totals below 256 MiB are outside the tested device range. Missing totals or visible totals of 192 MiB or less keep the conservative 256/128 MiB limits. [Load protection](design.md#load-protection)

- With dependencies installed, both packages use about 10 MiB. Leave room for dependencies, upgrades and unpacking in `/tmp`.
- Service and traffic history and port history can each use up to 64 MiB. Writes must leave 16 MiB free. To allow both stores to fill, keep at least 144 MiB free after installation, plus headroom for the system and upgrades. Consider write endurance on small flash devices.

[Check memory, storage and the actual WAN](start/preflight.md) · [Compatibility test report](development/compatibility-report.md)

## Separate Linux server

[ECMPilot Anchor](guide/anchor-server.md) targets Linux `amd64` and `arm64`. Choose the systemd installer, Docker Compose or the standalone program. Select the server architecture independently of the router’s `DISTRIB_ARCH`. [Server downloads](download.md#anchor)

## Experimental SNAPSHOT support

The installers accept `SNAPSHOT`, `24.10-SNAPSHOT` and `25.12-SNAPSHOT` with the same architecture and kernel requirements. They check for apk or opkg and a populated package database. Installation stops when both or neither qualify. Snapshot feeds change frequently. Check the kernel version before installing modules.

## Other platforms

Other prereleases, architectures and release families are outside support. Avoid cross-architecture installs. Selection applies to IPv4 TCP only. IPv6 and UDP traffic is outside its scope.

## Frequently asked questions

**Can I use one WAN or a dynamic public address?** Yes. The pool rebuilds on address changes. Keep your current routing policy.

**What about CGNAT, a routed modem or multiple NAT layers?** [Check the mapping](start/preflight.md). If it stays stable across reconnects, try standard selection first. When it changes, see [CGNAT options](guide/cgnat.md). Experimental TCP anchoring requires v1.1.0 or later. It is off by default and enabled per target. Check actual TCP handshakes for any improvement.

**Does the existing firewall still apply?** Forwarding policy remains in force. Matching source NAT runs before normal fw4 masquerading. Observe mode also isolates ports. [Check for conflicts](advanced/isolation.md) or [restore ordinary NAT](start/uninstall.md).

**Why are my charts empty?** Look for matching new connections, a complete reporting interval and free space. [Check hits](troubleshooting/hits.md) · [Check history](luci/history.md)

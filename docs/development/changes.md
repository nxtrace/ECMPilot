# Release history

## v1.6.0 · Automatic update safeguards

- Before stopping the service, the updater checks the installed files and verifies both the new kit and the kit needed to roll back. It skips the update if either kit cannot be verified or the installed program files have local changes.
- The core hands off eligible preferred ports and keeps established connections on their existing mappings. The installer checks the running version, advancing heartbeats, configuration, NAT chain and LuCI compatibility when the panel is installed.
- If installation or a health check fails, the installer restores the previous packages offline, checks them again and disables automatic updates. Check `logread -e ecmpilot-update` before re-enabling updates.

## v1.5.1 · Port allocation and automatic recovery

- Correct the slot keys used to allocate preferred ports on affected nft 1.1.7 builds. This prevents missed lookups with ports still available and a service exit when refreshing a slot.
- An enabled core keeps retrying after an unexpected exit. The wait starts at 10 seconds, doubles up to 5 minutes and resets after 120 seconds of continuous operation. Stopping the service cancels the retry.
- Keep the latest core and startup errors separately in RAM. Each root-only file holds up to 2 KiB and is cleared on reboot.

## v1.5.0 · Running version, automatic updates and SNAPSHOT

- Both LuCI headers show the version reported by the running core. The version disappears when status expires. Maintenance lists the installed package separately.
- Enable automatic updates in Settings → Maintenance to install newer stable releases during the 04:00 hour. Updates are off by default. The router checks the release key and installer against the official site, verifies signatures and preserves the installed component set.
- Online and offline installers now accept SNAPSHOT builds experimentally. They select apk or opkg by checking the command and its package database.

## v1.4.0 · Open connections and slot recovery

- Open a target’s **Status** or **Port pool** to match each established connection’s original address and port to its WAN port. Both LuCI interfaces separate preferred and ordinary ports. Search either port or follow a preferred port to its history.
- Read the handshake RTT and time for the current connection. Retransmitted or unobserved handshakes stay unmeasured. A previous handshake on the same port is labeled separately. Live client addresses stay out of status snapshots and history.
- A new connection can skip up to eight vacant positions on the same allocation cursor. See how many assignments recovered after a gap and how many ports are ready before the next gap.
- Check the next 16 positions up to ten minutes ahead. An early round can use a partial retest batch and start a small discovery batch. Probe rate limits and the 125-second reuse guard are unchanged.

## v1.3.0 · High performance

- Turn on [High performance](../reference/global.md#high-performance) to raise the shared routine limits from 4 to 8 probe starts per second and from 4 to 8 in flight. Existing installations keep their current limits.
- In this mode, service CPU or per-core soft IRQ must reach the pause threshold for three consecutive samples. Each recovery step needs 30 healthy seconds. [System, memory and Conntrack limits](../advanced/resources.md) still apply immediately.
- Distinguish soft IRQ pressure from overall CPU load. A limit equal to the current schedule no longer appears as a slowdown.
- Match [TCP Fast Open replies](https://github.com/nxtrace/ECMPilot/pull/3) that acknowledge data in the SYN. A reset in response counts as a refusal.

## v1.2.1 · Median gain and handshake anomalies

- Compare [median gain](../luci/benefits.md) and mean gain over matched intervals. Use matched traffic counts or give each target equal weight.
- Inspect [live handshake anomalies](../luci/details.md) by target. Compare a [source port](../luci/ports.md) with its last retest and distinguish observed retransmissions from timing clues.
- Check the running core version before accepting panel changes. Update the core and LuCI together. Selection and forwarding rules are unchanged.

## v1.2.0 · Installation and first setup

- The [router installer](../install.md) supports preflight, core-only or full installation, in-place upgrades and removal with settings retained.
- [Downloads](../download.md) offers one-click, AI-assisted and manual installation. The [AI install pack](https://ecmpilot.nxtrace.org/en/ai/install.txt) covers signature checks, rollback and the first connection.
- [Guided setup](../start/first-target.md#guided-setup) confirms observation and selection separately. It rechecks the WAN before applying changes and separates probe gain from traffic gain.

## v1.1.0 · Experimental anchoring

[CGNAT anchoring](../guide/cgnat.md) is off by default and enabled per target. A [separate Linux server](../guide/anchor-server.md) supports manual two-endpoint checks. [Planned pool handoff](../reference/cli.md#pool-handoff) requires compatible cores and unanchored targets. An upgrade from v1.0.1 still warms up from scratch. Check [Downloads](../download.md) for published files.

## v1.0.1 · x86_64 and experimental ARM64

The core and LuCI are both `1.0.1-r1`. Frequently used targets start first. Warm-up allows up to 8 probes per second, then drops to 4. Qualified spares cover gaps near the front of the queue. The service can start a planned retest early when several ports approach expiry. Ordinary fallback and the 125-second cooldown remain in force.

The service chooses memory thresholds from `MemTotal` and checks `MemAvailable` under load. The 256, 384, 512 and 1024 MiB runs used virtual x86_64 routers. The four ARM64 targets were tested under QEMU only. The two dashboards include bilingual help and separate warm-up and maintenance limits.

[Download](../download.md) · [Changes and signatures](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) · [Compatibility](../compatibility.md) · [Upgrade and rollback](../start/upgrade.md#full-upgrade)

## LuCI 1.0.0-r2 · x86_64

This standalone update requires both the core and LuCI at `1.0.0-r1`. It adds English and Chinese help, setup guidance and field descriptions to both dashboards. It leaves the core, routing and targets unchanged. Save drafts and keep a separate management connection open during the rpcd reload.

[Downloads and signatures](../download.md#panel-update) · [Update and rollback](../start/upgrade.md) · [Release notes](https://github.com/nxtrace/ECMPilot/releases/tag/luci-v1.0.0-r2) · [Corresponding source](https://github.com/nxtrace/ECMPilot/releases/download/luci-v1.0.0-r2/ECMPilot-LuCI-v1.0.0-r2-source.tar.gz)

## v1.0.0 · x86_64

The first public kit includes the TCP selection service and both LuCI views for OpenWrt and ImmortalWrt. It adds a verified installation path, ordinary fallback and per-target history. The original package pair is `1.0.0-r1`.

[Release and signatures](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) · [Source archive](https://github.com/nxtrace/ECMPilot/releases/download/v1.0.0/ECMPilot-v1.0.0-source.tar.gz) · [Compatibility](../compatibility.md) · [Rollback](../start/upgrade.md)

## Handbook and dashboard

The bilingual handbook has its own release cycle. [Offline manual](../download.md#other-downloads) · [Repository changelog](../../CHANGELOG.md)

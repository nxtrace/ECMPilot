# Compatibility test report

[System requirements](../compatibility.md) · [Pre-installation checklist](../start/preflight.md) · [v1.1.0 router and server checks](https://github.com/nxtrace/ECMPilot/actions/runs/50854042244) · [ARM64 retry](https://github.com/nxtrace/ECMPilot/actions/runs/50859432834) · [v1.0.1 builds and verification jobs](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1)

## v1.6.0 · Automatic update safeguards

[Router checks · 路由器验收](https://github.com/nxtrace/ECMPilot/actions/runs/52091153190) · [OpenWrt 25.12.7 ARM64](https://github.com/nxtrace/ECMPilot/actions/runs/52091756112)

All 28 router checks passed on OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. The OpenWrt 25.12.7 generic ARM64 guest dropped part of its serial command before the test started. That case passed separately on the same commit. The x86_64 tests covered upgrades and rollbacks. ARM64 checks used QEMU. Physical ARM boards and hardware offload remain unverified.

In an isolated OpenWrt 25.12.5 x86_64 guest, the v1.5.1 scheduler used a local download mirror and signed candidate packages. An incompatible LuCI response triggered offline rollback, a second health check and automatic suspension of updates. In high-performance mode, the old core recovered 157 ports on rollback. Re-enabling updates transferred the 154 remaining ports to v1.6.0. Both open TCP connections and the configuration survived the two changes. With default limits, one rollback started with no restored ports. In another run, CPU protection temporarily sent new traffic to ordinary ports despite restored stock. A healthy core may still need to rebuild its inventory.

## v1.5.1 · Port allocation and automatic recovery

[Router checks · 路由器验收](https://github.com/nxtrace/ECMPilot/actions/runs/51991651448) · [Targeted checks · 单项复测 1](https://github.com/nxtrace/ECMPilot/actions/runs/51998243992)

All 28 router checks passed on OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. On ImmortalWrt 24.10.7 generic ARM64, three real-time hosted QEMU runs timed out during CPU protection. The original signed IPKs passed on a local single-core real-time guest. The hosted check passed using the other generic guests’ instruction clock with unchanged CPU limits and package inputs. The x86_64 guests covered upgrades and rollbacks. ARM64 checks used QEMU. Physical ARM boards and hardware offload remain unverified.

In a separate ImmortalWrt SNAPSHOT guest on Cortex-A53 with nft 1.1.7, a nonzero slot lookup failed under the older rules. A natural refresh at 2,728 seconds stopped the core. After the change, the same process ran for at least 3,750 seconds and all six new connections after refresh used preferred ports. These durations use the accelerated guest clock. In a [separate check](https://github.com/nxtrace/ECMPilot/issues/4#issuecomment-8100992320), specifying the old port made the transaction succeed but left slot 279 byte-swapped. With the new key type, the TCP server observed the requested port 65311. The tests cannot establish the cause of every reported exit.

On ImmortalWrt 25.12.2 the core started on its twelfth attempt after eleven lock failures. A stable run reset the retry interval to ten seconds. In an additional OpenWrt 25.12.7 x86_64 guest, both an ordinary connection and a preferred connection remained established through the upgrade from v1.4.0 and rollback. Each direction also assigned the expected ports to five new connections.

## v1.5.0 · Running version, automatic updates and SNAPSHOT

[Router checks · 路由器验收](https://github.com/nxtrace/ECMPilot/actions/runs/51978715617) · [OpenWrt 25.12 · Cortex-A72](https://github.com/nxtrace/ECMPilot/actions/runs/51980065406) · [OpenWrt 24.10 · Cortex-A53](https://github.com/nxtrace/ECMPilot/actions/runs/51981229017)

All 28 router checks passed across four stable firmware versions, including upgrade and rollback on x86_64. Two ARM64 guests timed out and passed on individual reruns of the same commit. Two additional OpenWrt x86_64 guests installed the signed packages on SNAPSHOT (apk) and 24.10-SNAPSHOT (opkg). ARM64 tests used QEMU. Physical boards and hardware offload remain unverified.

The two snapshot revisions were r39764-b1a5dd519a and r29327-7591ac6284. Both LuCI views hid the running version on stale or offline status. In a separate OpenWrt 25.12.5 guest with the new scheduler preinstalled, a simulated download service delivered the scheduled upgrade from 1.4.0-r1 to the candidate. Disabling updates and rolling back preserved the configuration and system trust store. ImmortalWrt snapshots and 25.12-SNAPSHOT remain untested.

## v1.4.0 · Open connections and slot recovery

[All 28 router checks](https://github.com/nxtrace/ECMPilot/actions/runs/51915445554) passed. Four x86_64 images retained settings across upgrades and rollbacks on OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. All 288 connections in the upgrade bursts succeeded. Of these, 122 used preferred ports and 166 used ordinary ports after exhausting the lookup limit.

In a separate isolated NAT check with six concurrent connections, v1.3.0 assigned five preferred ports. With the same gaps, v1.4.0 assigned six. Nine unsuccessful lookups counted as one fallback. The open connection list matched the six established flows on the selected WAN, excluded the probe and the other WAN, and fell to five and then zero as the connections closed. Five entries had a measured handshake RTT. A connection already open when observation began had none.

On OpenWrt 25.12.7 with 256, 384, 512 and 1024 MiB, no probes started during a memory pause. With default settings the peak sampled service CPU was 0.892% of one core and the peak service RSS was 12.79 MiB. On 16 ARM64 guests, 1,536 initial probes connected. Each guest used a preferred port with no conflicts. QEMU checks do not cover physical ARM64 boards or hardware offload.

## v1.3.0 · High performance

[Router checks](https://github.com/nxtrace/ECMPilot/actions/runs/51864070128) covered OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. All four x86_64 guests preserved their settings through upgrades and rollbacks with High performance off by default. All 288 burst connections succeeded after upgrade. Of these, 116 used preferred ports and 172 used ordinary ports when the pools ran out.

On OpenWrt 25.12.7 with 256, 384, 512 and 1024 MiB, no probes started during the memory pause. Each guest recovered in two steps. With default settings the peak sampled service CPU was 0.756% of one core and peak sampled service RSS was 12.95 MiB. Separate checks for High performance covered brief spikes, consecutive overload samples, immediate stops and staged recovery.

Across 16 ARM64 guests, 1,536 initial probes connected. All guests used a preferred port and reported zero conflicts. The first OpenWrt 24.10.8 Cortex-A72 guest timed out before returning a result. A [targeted retry](https://github.com/nxtrace/ECMPilot/actions/runs/51867595362) passed at the same commit with the same QEMU clock and limits. These functional checks leave physical ARM64 boards, hardware offload and hardware throughput unverified.

## v1.2.1 · Live handshakes and version checks

[Router checks](https://github.com/nxtrace/ECMPilot/actions/runs/50886704244) covered OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. All four x86_64 images retained settings across upgrades and rollbacks. After upgrade, all 288 connections in two-target bursts succeeded. Of these, 120 received preferred ports and 168 received ordinary ports after the pools emptied.

Four OpenWrt 25.12.7 KVM guests used 256, 384, 512 and 1024 MiB of memory. No new probes started during the protective pause. Probing resumed in two stages after pressure eased. Peak sampled service CPU was 1.001% of one core and peak sampled service RSS was 12.85 MiB across these four tests. The synthetic workload did not measure hardware forwarding latency.

Across 16 ARM64 guests, 1,536 initial probes connected. Every guest received a preferred port and no conflicts were recorded. On the first run the ImmortalWrt 24.10.7 `aarch64_cortex-a53` guest logged an emulated storage interrupt timeout and returned no result. The [targeted retry](https://github.com/nxtrace/ECMPilot/actions/runs/50890770605) passed with the same commit, clock and protection thresholds. ARM64 remains experimental. Physical boards and hardware offload are unverified.

## v1.2.0 · Installation and upgrades

[Router checks](https://github.com/nxtrace/ECMPilot/actions/runs/50874449596) covered OpenWrt 24.10.8 and 25.12.7 and ImmortalWrt 24.10.7 and 25.12.2. All four x86_64 guests retained settings through upgrades and rollbacks. After upgrade, 288 TCP connections succeeded in bursts across two targets per guest. Of these, 112 received preferred ports and 176 used ordinary ports after the pools emptied.

Under memory pressure on OpenWrt 25.12.7 at 256, 384, 512 and 1024 MiB, no probes started during the protective pause. Each guest resumed probing in two stages. Peak sampled service CPU was 0.732% of one core and peak sampled service RSS was 13.16 MiB. The KVM workload used synthetic traffic and did not measure hardware forwarding latency.

Across 16 ARM64 guests, 1,536 initial probes connected. Every guest received a preferred port and no conflicts were recorded. CPU protection paused the first ImmortalWrt 24.10.7 `aarch64_generic` run. The [targeted retry](https://github.com/nxtrace/ECMPilot/actions/runs/50878533099) passed with the same real-time clock and protection thresholds. The original signed IPKs also passed on a local, single-vCPU hardware-accelerated guest. These are virtual machine functional checks.

## v1.0.1 · x86_64 upgrades

Four GitHub Actions guests ran under KVM with 1024 MiB of RAM and two synthetic TCP targets. The 24.10 guests upgraded the original `1.0.0-r1` pair. The 25.12 guests started with that core and the `1.0.0-r2` dashboard. Both packages ended at `1.0.1-r1`. Settings and system trust stores stayed intact.

| Firmware | First / both targets ready, s | Connected | Preferred | Ordinary | Heartbeats, ordinary / preferred |
| --- | ---: | ---: | ---: | ---: | ---: |
| OpenWrt 25.12.7 | 260 / 276 | 72 | 32 | 40 | 418 / 285 |
| OpenWrt 24.10.8 | 260 / 272 | 72 | 27 | 45 | 404 / 281 |
| ImmortalWrt 25.12.2 | 260 / 272 | 72 | 26 | 46 | 414 / 280 |
| ImmortalWrt 24.10.7 | 260 / 272 | 72 | 29 | 43 | 403 / 281 |

The 72-connection burst followed warm-up. All 288 connections succeeded. The 114 preferred allocations used the faster simulated class. The other 174 used ordinary ports as the queue ran out. The burst deliberately exceeded the available stock. One additional connection per guest used an ordinary port during restart. Two existing streams per guest continued exchanging data through the upgrade. The unrelated uplink kept its original mapping.

In separate checks on these four firmware versions, both signed `1.0.1-r1` packages were rolled back to the original `1.0.0-r1` pair. The older core and LuCI still read the original settings. Removing the older pair after withdrawal left fw4 and the trust store intact. The plugin's firewall table, executables and RPC registrations were gone.

### Memory pressure

Each guest ran OpenWrt 25.12.7 on x86_64 with two targets. Capacities, thresholds and resident memory below are in MiB. The observed pair records `MemAvailable` when the sampler first saw throttling and a pause. A recorded value can be lower than its threshold.

| Assigned | MemTotal | Slow / pause thresholds | Observed slow / pause | Recovery to 2 + to 4, s | Peak sampled service RSS | History archive, bytes |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 256 | 231.0 | 64 / 32 | 62.3 / 29.4 | 300 + 304 | 12.3 | 8964 |
| 384 | 356.6 | 96 / 48 | 94.0 / 45.7 | 304 + 300 | 12.5 | 8872 |
| 512 | 482.6 | 128 / 64 | 126.2 / 62.1 | 300 + 304 | 12.5 | 8889 |
| 1024 | 985.9 | 256 / 128 | 254.4 / 127.4 | 300 + 304 | 12.6 | 8974 |

After warm-up, the probe limit went from 4 to 2, then 0. No probes started during the pause. A new connection used an ordinary port. With pressure removed, the limit returned to 2 and then 4, and a new connection received a preferred port. Both open connections stayed active. LuCI returned the same thresholds as the core and could read the resource history. Service RSS includes the status helper and excludes separate LuCI requests. Each run returned 13 history rows. Archive sizes are the sum of file lengths after stopping the core. These short runs do not measure browser memory, long-term storage growth or the capacity of a busy physical router.

### Experimental ARM64

Each of the four firmware versions above ran with `aarch64_generic`, `aarch64_cortex-a53`, `aarch64_cortex-a72` and `aarch64_cortex-a76` in QEMU. The 16 checks covered signed installation, matching CPU and package architecture, LuCI, initial exploration, selection and existing connections. All 1,536 initial TCP handshakes succeeded with zero port conflicts. The first preferred connection in each guest used the faster class. The original and preferred streams kept exchanging data. Six guests ran with the default TCG clock. Ten guests needed instruction-based virtual time to keep host emulation overhead from triggering the service CPU guard. The same package and protection thresholds were used. These results cover functionality only. No physical board, throughput or hardware offload results are available.

<a id="v100"></a>

## v1.0.0 · Historical checks

The following measurements used the original packages and fixed memory thresholds. The v1.0.1 results above used dynamic thresholds.

### Firmware and packages

Each stock image ran in a separate x86_64 virtual machine with 512 MiB of RAM. The public release shipped the core and LuCI at `1.0.0-r1`.

| Firmware | Kernel | Format | Installation |
| --- | --- | --- | --- |
| OpenWrt 25.12.7 | 6.12.122 | APK | Signed kit. Stock LuCI rejected the unfamiliar key. |
| ImmortalWrt 25.12.2 | 6.12.103 | APK | Signed kit |
| OpenWrt 24.10.8 | 6.6.144 | IPK | Signed kit and stock LuCI package upload |
| ImmortalWrt 24.10.7 | 6.6.159 | IPK | Signed kit |

All four systems covered standalone core operation, paired installation, API and version detection, TCP handshake measurement, port allocation, restart, upgrade, downgrade and removal. Network checks covered router-originated and forwarded connections, ordinary fallback and traffic outside the configured targets.

### Methods and data

An isolated network assigned a fast or slow delay class according to source port parity. Real TCP connections tested how the allocator handled distinct classes. The results cannot predict gains on an ISP path.

| Check | Result |
| --- | --- |
| Initial exploration | 96 valid samples on each system |
| Matching new connections after warm-up | 196 across all four systems |
| Preferred allocations | 130, all in the faster class |
| Ordinary fallbacks | 66 after the small pool ran out |
| Stream continuity | 8 long-lived connections kept exchanging data through service restart, paired upgrade, downgrade and removal |

The hit rate includes ordinary fallbacks in the denominator. The preferred-port retest pass rate requires separate counts of repeat measurements on the same ports.

### Upgrades and rollback

A lower internal revision exercised package downgrades and the write guard for mismatched versions. Both 25.12 systems also ran an in-place upgrade and rollback using the original signed core `0.2.0-r1` and LuCI `0.2.0-r7` packages under the same package names. These checks used synthetic targets and site files.

- UCI settings, resolver configuration, port exclusions, history, saved configuration versions and system trust stores survived.
- Editing the port of an inherited domain target preserved its fixed-address policy.
- Another 4 long-lived connections kept exchanging data throughout. A restarted core rebuilds its pool, so new connections during warm-up may use ordinary ports.

Both OpenWrt releases also covered native LuCI navigation, switching between views, existing preference and draft keys, applying changes and read-only access. The original dashboard uses Simplified Chinese. The separate [bilingual dashboard update](../download.md#panel-update) keeps the original core. See [upgrade and rollback](../start/upgrade.md) for versions and procedures.

### Failure cases and operating conditions

- **Signature checks.** Stock LuCI on OpenWrt 25.12.7 rejected the project's APK key. The signed kit uses a temporary key directory for each invocation and preserves the system trust store.
- **Memory pressure.** On a 256 MiB OpenWrt guest, probes slowed down. Added memory pressure triggered a hard pause. Available memory still fell short of the recovery threshold after the extra load ended. Below 256 MiB available triggers a warning, and below 128 MiB triggers a hard pause. Three consecutive warnings reduce the rate. Each recovery step takes 5 healthy minutes.
- **Address changes and protection.** On OpenWrt 25.12.7, an earlier candidate with the same routing and protection logic also covered a static gateway, DHCP address changes, PPPoE against a test concentrator and load protection.
- **Storage.** With dependencies present, the two packages added about 10 MiB to the root filesystem. Service and traffic history and port history are each capped at 64 MiB. Writes pause when they would leave less than 16 MiB free.

Retention targets are 7 days for resource and individual port records, 30 days for interval data and port summaries, and 90 days for daily totals and events. The service removes older files first when a store fills up. A restart can lose unflushed records from the current hour in runtime storage.

### Scope of the evidence

The v1.0.0 ARM64 candidates ran in QEMU on the four firmware versions above. v1.0.0 shipped x86_64 kits only.

“Verified” applies only to the combinations and checks listed here. “Build only” confirms package creation. “Community report” records a user observation. “Unverified” means there is no matching evidence. Other patches, vendor forks, hardware offload and specific physical devices need separate checks.

# Selecting a port for the next connection

[简体中文](zh/design.md) · [Configuration](configuration.md) · [Measurements](results.md)

Some networks use the TCP five-tuple to choose a path. ECMPilot compares source ports while keeping the WAN address, server address and TCP destination port fixed. New connections get priority access to ports that recently performed well. RTT alone cannot identify a physical route.

## The packet path

1. Existing routing and policy rules choose the egress. In the IPv4 `ip ecmp_optimizer` table, a postrouting NAT chain at priority 98 matches the final device, destination address and TCP port. Replies, DNAT and established traffic bypass selection.
2. During the ten-second lease, a matching initial SYN can take one slot. The kernel assigns the source port immediately, without waiting for a probe. Conntrack keeps the mapping for the connection.
3. After an empty lookup the kernel tries up to eight more positions before using ordinary NAT. During observation, startup, a pause or lease expiry, new matches also use ordinary ports. Disabling the service leaves this isolation until [withdrawal](install.md#troubleshooting).
4. Every four seconds the service checks the WAN, Conntrack, allocation counters and available ports. It can remove or replace an unused slot atomically, leaving other slots in place.

Preferred ports occupy 61000–65535. Ordinary allocation and random controls use 1024–60999. Both respect configured exclusions. Reserve ports needed by other mappings. Avoid competing source NAT for the same traffic and avoid reusing the probe mark `0x45434d50` in policy rules.

## Measuring and qualifying

Probes bind to the current source IPv4 address and device, connect with a 2.5-second timeout, then close without application data. A marked local probe retains its chosen source port. The packet observer measures SYN to SYN-ACK. Retransmitted or missing handshakes are counted separately and excluded from the clean RTT distribution. There is no TLS handshake or application health check.

- Cold start samples 96 new ports, then up to 32 more per batch, with an initial ceiling of 512. The global warm-up limit is 8 starts per second and 8 in flight. Routine probes share 4 starts per second and 4 in flight by default. High performance raises both limits to 8. Each target is capped at 4 starts per second and 2 in flight.
- Auto checks up to 96 recent valid discovery and control samples for two distinct latency bands. When the split is clear, ports in the faster band can qualify immediately. [Band detection](development/algorithm.md)
- With a continuous distribution, the fastest fifth are candidates. An independent retest must be at least as fast as both the rolling median and the current control median. A suspected baseline shift from a small control batch triggers more sampling before invalidation.
- The ordinary cycle is 15 minutes after a batch. Low inventory can accelerate replenishment. Rounds normally use up to eight controls and eight retests. Below one quarter of the target this rises to 16 each. Discovery is capped at 96 per maintenance batch. Three consecutive unsuccessful or retransmitted probes defer that target for 15 minutes.

## Lifetime and reuse

The configured floor is 32, 64 or 128. Repeated demand pressure or a confirmed miss can double the goal up to 128. A full day of surplus can halve it down to the floor. The goal is a scheduling target, never a guaranteed stock level.

Each pool belongs to a target, WAN, outbound address and server endpoint. A new WAN address invalidates the old pool. Busy, excluded, pending, reserved and cooling ports are ineligible. A released port must clear Conntrack and the 125-second hold. A qualifying handshake without retransmission can renew its rating.

With suitable spares, rotation starts after 45 minutes. Ratings expire at 60 minutes. A slot can be retired a little earlier to cover the allocation lease. The next 16 positions are checked for gaps and upcoming expirations. [Replenishment](development/algorithm.md) can start up to ten minutes early.

<a id="anchor"></a>

## Experimental TCP anchor

Only a target explicitly configured with `anchor_enabled=1` opens an anchor. A marked idle TCP socket uses the same WAN IP, device and source port as the first probe but a separate remote endpoint. Reuse depends on the upstream NAT. The service connection remains direct. No probe or mapping check is triggered by detecting CGNAT.

An anchor is shared across matching groups. The scheduler retains the original socket through queued and pending probes, grading, retests and unissued stock. Loss invalidates dependent records. The kernel withdraws unspent keys and normal cooldown applies. A replacement socket requires new measurements. A group can hold at most 256 connections and also shares per-device and global budgets.

[Mapping demo and failure behavior](guide/cgnat.md) · [Server deployment](guide/anchor-server.md)

## Counters

| Field | Meaning |
| --- | --- |
| `issued` | Successful preferred lookups. Confirm end-to-end preservation on your server when upstream NAT may rewrite ports. |
| `fallback_empty` | No port found within the lookup limit. |
| `recovered` | Connections assigned after a miss. Already included in `issued`. |
| `contiguous` | Current ready entries before the first gap. |
| `fallback_inactive` | Selection was bypassed, including observation, pilot bypass and lease expiry. |
| `non_initial`, `probe_nat` | Loose tracking of non-initial traffic and marked probes. Neither belongs in the business hit rate. |
| `stock`, `available`, `spare`, `cooling` | Goal, unspent slots, eligible reserves and held inventory. |
| `checked`, `kept` | Graded port retests and those meeting the quality cutoff. |
| `anchor` | Only for opted-in targets. Group and system usage, opening, failures, losses, limits, manual check and before/after samples. |

Compare counter differences for one uninterrupted run. Keep Observe, Pilot and Live periods separate. See [hit rate, latency and retests](evaluation/metrics.md) for the calculations.

## Load protection

| Metric | Warning | Hard pause |
| --- | ---: | ---: |
| Service CPU, one core · default | ≥5% | ≥10% |
| Service CPU, one core · High performance | ≥ 20% | ≥ 40% |
| Mean system CPU | ≥75% | ≥90% |
| Busiest core softirq · default | ≥60% | ≥80% |
| Busiest core softirq · High performance | ≥ 80% | ≥ 95% |
| Service memory | ≥24 MiB | ≥32 MiB |
| Available memory, [by RAM tier](compatibility.md#memory-tiers) | Below 64–256 MiB | Below 32–128 MiB |
| Conntrack usage | ≥60% | ≥80% |

Every 3 consecutive warnings lower the shared rate and concurrency by one step. The limits of 8, 4 and 2 correspond to gaps of 126, 252 and 505 ms. A pause stops probes and preferred assignments. New connections use ordinary ports and existing mappings stay in place.

By default, any hard limit pauses work immediately. In High performance mode, service CPU or per-core soft IRQ must reach a hard limit for 3 consecutive samples, taken 4 seconds apart. System CPU, memory, Conntrack usage and an unreadable Conntrack limit still trigger immediate protection.

Each recovery step requires 5 healthy minutes by default or 30 healthy seconds in High performance mode. After a pause, the cap rises to 2, then 4. High performance or unfinished warm-up allows the next step to 8. A new warning restarts the timer.

## Limits

ECMP can ignore ports, change its hash, or rebalance flows. Upstream NAT can change the publicly visible five-tuple. Return-path variation and short-lived queueing can dominate RTT. Hardware acceleration and unusual policy routing need local verification. ECMPilot cannot move an established TCP connection, select an ISP, speed up a server or guarantee lower application latency.

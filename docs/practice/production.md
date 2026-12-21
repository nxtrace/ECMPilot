# Fallbacks and slow handshakes on three uplinks

[简体中文](../zh/practice/production.md) · [All measurements](../results.md) · [Multi-WAN routing](multi-wan.md)

In 24 hours all 430 ordinary fallbacks received a SYN-ACK. The target was inactive for 339 of them and the next slot was empty for 91. Three preferred handshakes timed out. Check the port assignment and the handshake outcome separately.

## Full-day cases

| Metric | T09 · B | T21 · C |
| --- | ---: | ---: |
| Preferred / new | 2,101 / 2,146 | 1,277 / 1,307 |
| Inactive / empty | 16 / 29 | 17 / 13 |
| Ready / goal at close | 0 / 128 | 66 / 128 |
| Matched business / control | 2,032 / 1,023 | 1,232 / 2,307 |
| Control → preferred mean, ms | 54.605 → 52.173 | 61.925 → 64.710 |
| Valid preferred RTT over 1 s | 0 | 5 |
| Preferred retransmits / timeouts | 4 / 0 | 15 / 3 |

**T09 had allocation gaps.** Its mean improved by 4.45% despite 29 empty lookups. Zero ready ports at close cannot establish that the whole pool ran out each time. Look for bursts, ports in cooldown and gaps near the head of the queue before raising the floor. [Check inventory](../troubleshooting/inventory.md)

**T21 had slow handshakes.** Its median fell from 56.123 to 55.504 ms, yet the mean rose by 2.785 ms. All five valid RTTs over one second count toward the mean. Keep those samples and check duplicate SYNs and timeouts separately. Retransmissions and timeouts can overlap. The cause of the timeouts is unknown. [Inspect RTTs](../troubleshooting/benefit.md)

[Target data](../public/data/day-targets.csv) · [Calculator presets](../evaluation/calculators.md#benefit) · [Upgrades and warm-up](../advanced/inventory.md)

## Earlier deployment and its own IDs

The rest of this case uses IDs local to the early run. T19 had seven empty lookups. All 191 connections to T02 received preferred ports, yet P95 rose.

The existing routing policy chose one of three WANs. ECMPilot assigned ports to new connections after routing. Established sessions kept their Conntrack mappings.

```text
Clients → routing policy → OpenWrt postrouting → A → 15 targets
                                             → B →  7 targets
                                             → C →  2 targets
```

The counters span 2 h 41 min 03 s on core 0.2.0-r1.

| Observation | T19 · A | T03 · A | T02 · B |
| --- | ---: | ---: | ---: |
| Preferred / new | 223 / 230 | 46 / 49 | 191 / 191 |
| Empty lookups | 7 | 3 | 0 |
| Ready / goal at the end | 88 / 128 | 84 / 128 | 24 / 32 |
| Valid preferred / random RTTs | 200 / 144 | 38 / 149 | 170 / 72 |
| Control → preferred mean, ms | 54.730 → 53.605 | 158.381 → 151.181 | 56.620 → 55.983 |
| Control → preferred P95, ms | 56.708 → 55.170 | 165.217 → 154.694 | 75.772 → 76.520 |

[Target aggregates](../public/data/targets.csv) use shorter captures for latency than for allocation. T19 had five ordinary handshakes in those captures. Its other two misses fall outside them. All ten fallbacks across the three uplinks received a SYN-ACK.

## Start with one endpoint

Choose a server with a stable IPv4 address and TCP port that accepts short connections without application data. Use the [preflight checks](../start/preflight.md) to verify the WAN. With upstream NAT, compare the assigned port with the one seen at the server. A rewrite may cancel the benefit.

On an existing installation, check for others' staged edits first. Read `l3_device` and the current IPv4 address.

```sh
uci changes ecmp_optimizer
ubus call network.interface.wan status
```

Resolve pending edits before continuing. Add a uniquely named section to the existing `/etc/config/ecmp_optimizer`. This section starts disabled. Replace the reserved address, remote port, logical WAN and device before enabling it. LuCI rejects documentation addresses.

```uci
config target 'sample'
    option enabled '0'
    option wan 'wan'
    option device 'pppoe-wan'
    option address '192.0.2.20'
    option port '443'
    option mode 'observe'
    option strategy 'auto'
    option stock '32'
```

- Start with `auto`. It can recognize a distinct fast band and uses percentile screening when there is no clear gap. A floor of 32 limits the initial replenishment work. A goal of 128 still allowed misses at T19.
- Follow [first-target setup](../start/first-target.md) to enable the service and this target in `observe`. Observation sends probes and isolates matching flows in the ordinary NAT range. Existing policy still chooses the uplink.
- Wait for the initial 96-port exploration, cooling and any required retests. Check `stats.explore.Valid` and `spare`. In observation, `available` can stay at zero. Change only this target to `live`, confirm the diff, apply it and wait for usable stock. Bring in additional targets one at a time. Use distinct sections for the same destination on different devices.

## Verify the result

Keep an existing session open. Record status, create a separate TCP connection through the intended route, wait for the counters to refresh and read status again. A request on a pooled connection provides no new handshake.

```sh
ubus call ecmp-optimizer status
ubus call ecmp-optimizer history '{"kind":"target","target":"sample","limit":8}'
```

Compare the changes in `issued`, `fallback_empty` and `fallback_inactive`. Confirm the old session still transfers data. In **Target details → Port pool**, check availability, last verification and recent use.

![Simulated port pool, TCP handshake times and port history](../assets/screen/next-ports.png)

In the early run, **T19** warrants a check of new connections, cooling ports, spares and load at the time of the fallbacks. An empty slot can cause a miss even with usable ports later in the queue. The final count alone cannot distinguish this from a shortage. Review [inventory and replenishment](../advanced/inventory.md) before raising the floor.

In that run, **T02** improved by 0.637 ms on average while P95 rose by 0.748 ms. Repeat the comparison at different loads and check application response times. Keep timeouts and retransmissions in the [local experiment](../evaluation/experiment.md).

## Restore the previous behavior

To stop preferred allocation while retaining probes and ordinary isolation, change this target to `observe`. To return its new connections to the pre-existing NAT policy, disable only this target. Review the pending diff and apply it in LuCI. For the example above, the equivalent command sequence requires no unrelated pending UCI changes.

```sh
uci set ecmp_optimizer.sample.enabled='0'
uci changes ecmp_optimizer
```

Proceed only when the diff contains the intended change alone.

```sh
uci commit ecmp_optimizer
/etc/init.d/ecmp-optimizer reload
ubus call ecmp-optimizer status
```

Confirm the target is absent from the active list, new sessions use the original NAT behavior and other targets continue. Existing mappings expire naturally. Stopping the whole service leaves ordinary isolation in place. [Full withdrawal](../start/uninstall.md) is a separate operation.

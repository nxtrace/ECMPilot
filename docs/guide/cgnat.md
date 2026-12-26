# TCP port selection behind CGNAT

**Experimental since v1.1.0 and off by default.** Kits through v1.0.1 lack anchoring. Installing, upgrading, adding a target, retaining an endpoint or detecting a shared address never turns it on.

Use ordinary selection when the public mapping is already stable. Consider an anchor when reconnecting from the same local port changes the public port, and a live connection to another endpoint can preserve the mapping. Only test services and listeners you have permission to use.

[Install an anchor](anchor-server.md#install-anchor) · [Standalone downloads](../download.md#anchor) · [Docker Compose](anchor-server.md#docker-compose) · [Agent pack](../development/ai.md#cgnat)

## Choosing a mode by NAT type {#nat-types}

NAT1–4 labels usually come from UDP tests and may describe only inbound filtering. Anchoring is worth testing on NAT1–3, but the label cannot establish TCP mapping reuse or predict latency gains.

| Network | Ordinary selection | Anchoring |
| --- | --- | --- |
| Dedicated public IPv4 | Start here | Usually unnecessary |
| NAT1 · Full-cone | Check whether the public port survives reconnects | Try reuse across hosts if the port changes after an idle gap |
| NAT2 · Address-restricted cone | Test reconnects to the same service | Try different hosts and compare the public IP and port |
| NAT3 · Port-restricted cone | Test reconnects to the same service | Try different endpoints. Inbound restrictions do not determine outbound mappings |
| NAT4 · Symmetric | Try it if the same service sees a stable mapping | Usually difficult. Try another port on the service host if only the remote IP affects the mapping |
| Multiple NAT layers | Use the final mapping the service sees | Every layer must permit reuse. Test end to end |

[Check TCP mappings](#tcp-check) first, then compare service handshake RTTs.

## What the server sees

OpenWrt first opens an idle TCP connection to an anchor on the same WAN device, local IPv4 and source port as the intended probe. It then measures the handshake directly with the service. The destination endpoints must differ. A narrow nftables rule preserves the source port for marked local connections. Only the service receives business traffic. The anchor never relays it.

<!-- interactive -->

In this example, local port 61234 may appear as port 30233 on the public side. The anchor stays open after the first probe closes. Reusing 30233 on the retest and a new service connection makes the measurement relevant to that connection. The illustration uses simulated values and never accesses your network.

### Identify the mapping behavior

| Observed TCP behavior | What to try |
| --- | --- |
| The same public IP and port survive long idle gaps | Start with ordinary selection |
| A live mapping is reused across remote IPs | One anchor can serve several targets |
| Reuse only occurs on the same remote IP | Try a separate TCP port on the service host |
| A separate mapping for each remote IP and port, or a new mapping on every connection | An independent anchor is unlikely to help. Leave it off |

A WAN address in `100.64.0.0/10` or a private range suggests upstream NAT. Any layer in a chain of NATs can change the final tuple. See [RFC 6598](https://www.rfc-editor.org/rfc/rfc6598.html#section-7), [RFC 5382 section 4.1](https://www.rfc-editor.org/rfc/rfc5382.html#section-4.1) and [RFC 7857 section 5](https://www.rfc-editor.org/rfc/rfc7857.html#section-5).

<a id="tcp-check"></a>

## Check TCP mapping manually

1. **Keep a baseline with anchoring off.** Pick one fixed service on one WAN. Compare the public address and port logged by the service on the initial probe, after cooldown and after longer gaps. Record missing remote evidence as unknown.
2. **Prepare two echo endpoints.** [Deploy ECMPilot Anchor](anchor-server.md). Use different IPs to test across hosts or two ports on one IP to test that host. Neither endpoint may overlap an enabled service. The check endpoint must differ from every active anchor.
3. **Opt in for one target.** Open Services → ECMPilot → Targets in LuCI and edit the target. Start in Observe. Turn on Upstream NAT anchor, choose ECMPilot Anchor, enter both endpoints and the key file ID for authenticated listeners, then apply. Observe opens real probes and leaves service traffic on ordinary ports.
4. **Wait for an open anchor.** Run the check in target details. The router holds one existing socket and uses its local source port to contact the second endpoint immediately, after about 130 seconds and again about 170 seconds later. Only one check runs per WAN device at a time. Queueing, resource guards and failures can delay or interrupt the check.
5. **Read the result.** Consistent means all three public IPv4 and port pairs matched. A mismatch yields Changed once all samples are in. Missing evidence, a private reply, a lost socket or a timeout yields Unknown. Idle TCP sends no echo requests. The check never switches the target to Live.

No echo packet goes to the service port. A positive result covers only the two echo endpoints and the observed interval. Address-dependent NAT can still assign another port to a service on a different IP.

## Configure OpenWrt

Both dashboards expose the global and per-WAN limits in settings. Targets with the same device, local address and anchor endpoint share sockets and must agree on mode and key ID. Aliases of the same device share its budget.

The following is a fragment of `/etc/config/ecmp_optimizer`. Back up your current file and merge options into the existing named sections. Replace the documentation addresses and check the uplink. Only set `anchor_enabled '1'` when the listeners are ready and you intend to test.

```uci
config service 'main'
    option enabled '1'
    option stock '32'
    option anchor_limit '256'
    option anchor_wan_limit '128'

config target 'tunnel'
    option enabled '1'
    option mode 'observe'
    option wan 'wan'
    option device 'pppoe-wan'
    option address '192.0.2.20'
    option port '443'
    option anchor_enabled '1'
    option anchor '192.0.2.30:34125'
    option anchor_mode 'echo'
    option anchor_check '192.0.2.31:34126'
    option anchor_key 'site_a'
```

`site_a` refers to `/etc/ecmp-optimizer/anchor-keys/site_a.key`. Omit `anchor_key` when both echo endpoints run without authentication. For an authorized third-party idle listener, use `anchor_mode 'idle'` and remove both `anchor_check` and `anchor_key`. An endpoint alone does not activate anchoring.

Apply and inspect the target. Replace `tunnel` with its actual section name.

```sh
/etc/init.d/ecmp-optimizer reload
jsonfilter -i /var/run/ecmp-optimizer/status.json -e '@.targets.tunnel.anchor'
```

An administrator can submit the same manual check from the command line. Success acknowledges the request. Read `check` in the next status updates for the result.

```sh
printf '%s\n' '{"kind":"command","action":"anchor_check","target":"tunnel"}' | /usr/sbin/ecmp-optimizer panel
```

## Verify the effect on service traffic

| Question | Evidence |
| --- | --- |
| Is the anchor alive? | Connections, failed opens, losses, capacity limits and retry time. A measurement requires a surviving socket |
| Did the mapping hold? | `check.matched` and `check.completed` cover the two echo endpoints |
| Did actual traffic reuse it? | Correlate initial probes, retests and new connections using timestamps, ports and handshake sequence numbers at the router and a controlled service. Compare observed public IPs and ports. Local handshakes alone leave `business_reuse` at `unknown` |
| Did RTT improve? | Switch one target to Live when ready. Compare ordinary random controls with actual handshakes for that service, WAN and period. Include median, P95, retransmissions, failures and fallback |

Only use Live when new service connections should participate. The before and after figures use the latest valid samples for the same process, endpoint and WAN, up to 256 per series. Changing modes, restarting or having no previous optimized traffic can leave the baseline unavailable. Observe has no optimized traffic samples. Keep time-bucketed data and apply the [measurement method](../evaluation/metrics.md) for a stronger comparison. Report reconnects separately from long-lived sessions.

In the [contributor’s single-ISP report](https://github.com/nxtrace/ECMPilot/pull/1), 10/15 unanchored retests changed ports. With anchoring, 24/24 retests and 12/12 service connections reused the port. Those observations concern mapping reuse on that ISP. Identical public ports cannot establish an unchanged physical path or predict an RTT gain.

## Capacity and troubleshooting

- **Start small.** Defaults are 256 sockets overall, 128 per WAN device and a maximum of 256 per group. Shared sockets count once. The core includes pending opens, adjusts for resource headroom and reserves room to learn. It may split or postpone work. Discovering 96 entirely new ports may take 192 connection starts. The common ceilings are 8 starts/s during warm-up and 4 starts/s during maintenance (8 in High performance mode), subject to throttling and pauses.
- **Leave headroom.** Check file descriptors, kernel TCP memory, Conntrack and available memory. The router cannot derive the ISP’s public port allowance. Lower budgets to fit both upstream limits and the server. Allow space for other users and checks.
- **Read kernel counters separately.** The anchor socket estimate (`socket_base_bytes`) multiplies the number of connected sockets on the router by the sum of the kernel’s `TCP` and `sock_inode_cache` object sizes. Shared sockets count once. This excludes buffers, allocator overhead and conntrack. System TCP buffers (`socket_kib`) use the TCP page counter in `/proc/net/sockstat` and include other services. A zero page count can coexist with live socket objects. Missing counters show a dash.
- **Healthy but inconsistent.** Rule out a reverse proxy, load balancer or different egress. Try a second port on the service host. Leave anchoring off if mappings still differ.
- **Open failures.** Check listeners, allowlists, authentication on both ends and capacity. Local bind conflicts cool only the affected port. Repeated failures or a shared endpoint outage can trigger 15 minutes of backoff. Learning resumes under the normal rate limits.
- **Silent loss.** Router TCP keepalive starts after 30 idle seconds and allows 3 unanswered probes 10 seconds apart. Detection typically takes about a minute plus scheduling and polling delays. A stale mapping may still be used before detection. Once detected, dependent measurements are voided, unissued slots are withdrawn and the affected port cools down. A retest cannot replace the anchor and keep its old result.

## Disable or restore

Turn off Upstream NAT anchor for the target and apply, or change just that target’s switch. The target can still run ordinary selection. Its pool rebuilds while established traffic retains its Conntrack bindings. New connections use ordinary ports while stock is unavailable.

```sh
uci set ecmp_optimizer.tunnel.anchor_enabled='0'
uci commit ecmp_optimizer
/etc/init.d/ecmp-optimizer reload
```

Check that the target status no longer contains `anchor`. Shared sockets and rules disappear after their last dependent target stops using them. Check other targets before stopping a shared server. To resume, verify the endpoints and budgets, opt in again and repeat the manual check.

[Target fields](../reference/target.md#anchor) · [Router budgets](../reference/global.md#anchor-limits) · [Server deployment](anchor-server.md)

# Pre-installation checklist

**Public IPv4 and some CGNAT networks are supported.** Your WAN doesn’t need a dedicated public IP. OpenWrt must open or forward the IPv4 TCP connection and control its outgoing source port. One WAN is enough. PPPoE and server administration rights are optional.

[Check fit](../guide/fit.md) · [CGNAT options](../guide/cgnat.md)

## Trace the connection

The diagrams run from the ISP to the client. Trace the connection in reverse from the client to find the device that opens or forwards the public TCP connection.

| Network layout | What to check |
| --- | --- |
| Bridged modem → OpenWrt with PPPoE → client | Check the dialed interface. If the ISP shares an address, check the upstream mapping too. |
| ISP DHCP or static public IPv4 → OpenWrt → client | Both work. Check the gateway and the WAN carrying this service. |
| OpenWrt → iKuai policy routing → devices | Leave routing to iKuai. Select the WAN the traffic actually uses on OpenWrt. [Multi-WAN and iKuai](../practice/multi-wan.md) |
| Routed modem, CGNAT or several NAT layers → OpenWrt → client | Compare the public source IP and port seen by the service on successive connections. |
| Main router → client, with OpenWrt providing DNS only | Application traffic bypasses OpenWrt. It cannot assign a source port. |

An OpenWrt side router can run ECMPilot when it originates or forwards the actual TCP connection and controls the outgoing source port. DNS service or traffic visibility alone is insufficient.

## Compare WAN IPv4 addresses

1. In LuCI, open **Network → Interfaces** and note the IPv4 address on the WAN carrying the service. For PPPoE, inspect the dialed interface. Check each WAN separately.
2. Check the public IPv4 address from a client on **the same WAN** using a server connection log or a trusted IPv4 lookup service. Watch for a proxy, VPN or routing rule that sends the lookup elsewhere.
3. A mismatch often means upstream translation or a different route. **Matching addresses cannot prove that source ports are preserved.**

The RFC 1918 private ranges are `10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16`. Providers often use `100.64.0.0/10` for shared space. An address outside these blocks may still belong to an [IANA special-purpose range](https://www.iana.org/assignments/iana-ipv4-special-registry/iana-ipv4-special-registry.xhtml) and lack public reachability.

The core uses the first IPv4 address on the outgoing device. When the device has several addresses, check which one the connection uses. If that WAN address changes, affected targets learn a new port pool.

## Check an upstream NAT

Use a service that can report incoming connections or ask its provider to compare the records.

1. Open several independent TCP connections over the same WAN to the same remote address and port. Match them by time and compare the WAN-side source addresses and ports on OpenWrt with those seen by the server.
2. Close the test connections. Once the port is reusable, reconnect from the same WAN-side source port after different intervals. Record whether the mapping is stable and whether the handshake RTT advantage persists.

| What the service sees | Next step |
| --- | --- |
| Reconnecting from the same WAN port yields the same public IP and port | Try standard selection first. The public port can differ from the local port. |
| The mapping expires after disconnect | Keep a separate, authorized TCP connection open from the same source port. Retest with a second port on the same host and with a different IP. [TCP mapping checks](../guide/cgnat.md#tcp-check) |
| No access to server logs | [Observe and retest one target](first-target.md), then [compare real TCP handshakes](verify.md). A preferred allocation alone cannot prove mapping reuse. |

Experimental TCP port anchoring may help when the extra connection preserves the mapping. It requires v1.1.0 or later and is off by default. Enable it only for the target under test. Judge the result from actual service connections.

## Pick a service

- Choose a service that allows repeated short connections over **IPv4 TCP**. Even connections closed immediately after the handshake can generate logs or trigger rate limits.
- Use a public remote IPv4 address and a stable TCP port, or a hostname whose resolved address you can verify. For several answers, select the one the client actually uses. For a proxy, use its remote listener. [Choose a service](prepare.md)
- Review existing source NAT rules and port reservations. Even Observe mode separates the ordinary range `1024–60999` from preferred ports `61000–65535`. [Check conflicts](../advanced/isolation.md)

## Check firmware and space

Run these read-only commands on the router. Replace `wan` in the last line with your logical interface name.

```sh
cat /etc/openwrt_release
uname -r
grep -E '^(MemTotal|MemAvailable):' /proc/meminfo
df -h / /tmp
ubus call network.interface.wan status
```

| Item | What to look for |
| --- | --- |
| Firmware and architecture | Match `DISTRIB_ARCH` to the kit. OpenWrt 25.12.7 and 24.10.8, ImmortalWrt 25.12.2 and 24.10.7. SNAPSHOT installs are experimental. [x86_64 and experimental ARM64](../compatibility.md) |
| Network stack | Linux 6.6 or later, fw4, nftables NAT and Conntrack. Use kernel modules built for your firmware. The dashboard also needs LuCI. |
| Memory | 256 MiB for light use, 384 MiB for a few targets, 512 MiB recommended and 1 GiB for more headroom. Check `MemTotal` and `MemAvailable` against the [memory tiers](../compatibility.md#memory-tiers). |
| Installation | Both packages use about 10 MiB with dependencies in place. Allow extra space for dependencies, upgrades and unpacking in `/tmp`. |
| History | Service and traffic history and individual port records can each use up to 64 MiB. To keep both stores full, allow at least 144 MiB free after installation plus room for normal system activity. |
| WAN | Look for `up` set to true, an IPv4 address and the expected `l3_device`. |

Keep an independent management connection. Back up any existing settings, then [download the kit](../download.md) and [verify and install it](../install.md).

# Is my network a good fit?

Pick one service and follow its **actual internet connection**. Answers stay on this page. No probes are sent and no settings are changed.

<a id="six-checks"></a>

<!-- interactive -->

## Step 1. Check the router and system

Open **Status → Overview** in LuCI to check the firmware, version and RAM. For the processor architecture, check `DISTRIB_ARCH` in `/etc/openwrt_release`.

- Stable OpenWrt and ImmortalWrt 24.10 and 25.12 support `x86_64`. Only the four listed ARM64 package targets have experimental kits. Snapshot builds are outside the release scope.
- 256 MiB for light use, 384 MiB for a few targets, 512 MiB recommended and 1 GiB for more headroom. Check available memory against the [memory tiers](../compatibility.md#memory-tiers).

## Step 2. Check the internet connection

Continue if the computer or phone uses this router, or the proxy or VPN client runs on it. Traffic that bypasses the router cannot benefit. A bridge or network monitor alone cannot assign ports. A side router can work when it controls the source port for this connection.

In **Network → Interfaces**, compare the IPv4 address of the WAN carrying the service with the public address seen on the same connection.

- A **dedicated public IPv4 address**, static or dynamic, supports standard selection. An address change triggers fresh measurements. Confirm source port control before installing.
- **Private or shared addresses** may involve upstream translation. Private ranges include `10.0.0.0/8`, `172.16.0.0/12` and `192.168.0.0/16`. The shared range is `100.64.0.0/10`. Unsure? [Compare the addresses](../start/preflight.md#compare-wan-ipv4-addresses).
- **IPv6 only or no IPv4** rules out this connection.

[NAT types](./cgnat.md#nat-types) · [Anchor guide](./cgnat.md)

With permission, reconnect to the same server IP and port after different idle intervals. Reuse the same local source port and WAN. Compare the public IP and port seen by the service on the first probe, retests and real connections. This [TCP mapping check](./cgnat.md#tcp-check) also works for shared and nested NAT.

| What the service sees | When the other requirements are met |
| --- | --- |
| A stable mapping after idle gaps without an anchor, even with a rewritten port | Standard selection supported |
| A changing mapping without an anchor. Anchoring is unverified or only the two echo endpoints match | Try TCP anchoring and verify reuse at the service |
| Probes and real connections reuse the mapping while an anchor stays open | TCP anchoring supported |
| The mapping changes both with and without an anchor | Not suitable in this setup |
| No evidence from reconnecting without an anchor | Further checks needed |

Anchoring is experimental and off by default on the development branch. The published v1.0.1 kits do not include it. Matching replies from two echo endpoints cannot establish reuse by the service. Even confirmed reuse does not guarantee lower latency.

## Step 3. Check the service and permission

Confirm that the client uses **IPv4 TCP** to reach the server. TCP inside a UDP or QUIC tunnel is outside scope. Identify the public IPv4 address, TCP port and outgoing WAN. For a hostname, [verify the address the client uses](../practice/dynamic-ip.md). A single WAN works. With [multiple WANs](../practice/multi-wan.md), pin the service to one.

Each test opens a TCP connection and closes it immediately after the handshake. Observe mode also runs tests. Keep the target disabled until the service provider grants permission. [Choose a service](../start/prepare.md)

## Step 4. Estimate potential gains

Each new outer TCP connection is a chance to choose a port. A long-lived tunnel can carry many requests with few chances to improve latency. Existing connections stay in place.

Change only the source port and repeat the test with the same WAN and server. Occasional spikes alone cannot establish a gain. No measurements yet? [Test for a gain](../evaluation/experiment.md).

## Read the result

| Finding | Next step |
| --- | --- |
| System compatibility | Check the system, architecture and resources, then complete the [preflight checks](../start/preflight.md). |
| Network readiness | Confirm source port control, a fixed endpoint and WAN, and permission to test. [Check the mapping](./cgnat.md#tcp-check) if upstream translation is uncertain. |
| Expected benefit | With frequent new connections and repeatable latency differences, observe one target and [compare real handshakes with concurrent controls](../evaluation/metrics.md). For small differences, [review limited gains](../troubleshooting/benefit.md). |

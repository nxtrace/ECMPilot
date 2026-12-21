# Frequently asked questions

## Does the same source port prove that the route stayed the same?

No. Similar handshake RTT can recur with different forward and reverse paths. A changing WAN address, upstream NAT or a hash update can change the outcome. [See the measurements](../results.md).

## Do I need a fixed public address, PPPoE or server access?

No. A dynamic public IP works, and the router rebuilds the pool when the address changes. One WAN is enough. DHCP and static addresses work too. The router must control outgoing source ports, and the service must allow periodic short connections.

## What about a routed modem, CGNAT or a secondary router?

CGNAT can work. Start with ordinary selection if reconnecting to the same service from the same source port preserves the public mapping. If it changes, see the [NAT type comparison](cgnat.md#nat-types) before trying an anchor.

With a routed modem, [check public port mappings](../start/preflight.md) first. A secondary router can qualify when it handles the traffic and controls its source ports. A DNS-only device cannot optimize traffic that bypasses it.

## Does CGNAT automatically turn on an anchor?

No. Anchoring is available on the main development branch and absent from v1.0.1. It defaults to off on new installs and upgrades. Enable it manually per target. The [TCP check](cgnat.md#tcp-check) compares two user-operated listeners on request. It cannot prove service mapping reuse or RTT gains. The [anchor server](anchor-server.md) holds idle connections and never forwards traffic.

## Why does observation still send traffic?

The router opens real TCP connections to measure a baseline. Matching applications use ordinary ports. Probes consume bandwidth and may appear in server logs. Keep the target disabled without permission to probe.

## Does one faster probe qualify a port?

Clear bands and continuous distributions have different [selection rules](../advanced/selection.md). A successful TCP handshake alone says nothing about TLS, authentication, bandwidth or application latency.

## Why did my existing tunnel stay slow?

Conntrack preserves its mapping. Start an independent outer TCP connection with the original session still running. A new inner request can reuse a long-lived tunnel.

## Can I select a carrier or speed up UDP?

The router chooses the uplink first. Only matching new IPv4 TCP connections are eligible. UDP, IPv6 and established flows remain outside this mechanism.

## Is 2% a cutoff?

It is a reporting category. Low or negative results deserve [a comparison over the same time periods](../troubleshooting/benefit.md). The plugin does not retire a target for a small gain.

## Does the router upload its history?

No telemetry service is required. Help links are opened by the reader. Files you export can contain private details. Keep them local and [redact reports](../development/security.md).

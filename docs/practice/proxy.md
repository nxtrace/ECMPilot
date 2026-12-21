# TCP proxy tunnel

`Applications → local proxy:1080 → OpenWrt → remote gateway:8443`

## Identify the outer socket

With the tunnel active, identify the remote IPv4 address and TCP port visible to OpenWrt. The application connects to the local proxy, while ECMPilot matches the remote gateway. A CDN, another proxy or a load balancer can change the peer. Check gateway limits and alerts for short connections.

![Example details showing one remote endpoint and the selected WAN](../assets/guide/en/details.png)

## Start with a small pool

Use 32 because many inner requests can share one outer connection. Use `fixed` for one IPv4 and `auto` to handle continuous RTT distributions. Enable observation only for the actual peer, then review the probes and [switch to live](../start/first-target.md).

[Download example](../../examples/proxy.uci) · Service and targets are disabled. Replace reserved addresses and device names before enabling.

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'tunnel'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.31'
	option port '8443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## Test and recover

Keep the original tunnel open and start a separate client process for a new tunnel. Opening a tab or sending WebSocket Ping can reuse the existing socket. Check for a new connection at the server and [confirm the assignment](../start/verify.md). Compare handshake times separately from application round trips.

A rewritten port can remain stable. If it changes across reconnects, [check the TCP mapping](../troubleshooting/nat.md). Disable this target if reuse remains unreliable or the peer is under connection pressure. Close only your temporary client. Keep the existing proxy, routes and sessions.

# ECMPilot

ECMPilot tests source ports on the current WAN for proxy, tunnel and cross-region services. Matching new connections can use ports with lower measured latency. Existing sessions keep their NAT mapping.

| Requirement | Check |
| --- | --- |
| System | OpenWrt or ImmortalWrt 24.10 or 25.12 |
| Architecture | x86_64 · ARM64 experimental |
| Network | **Public IPv4 and some CGNAT networks are supported.** OpenWrt must control the outgoing source port of locally initiated or forwarded IPv4 TCP connections. |
| Service | A stable TCP port, a remote public IPv4 address or a hostname that resolves to one, and permission for periodic short connections. |

Your WAN doesn’t need a dedicated public address. One WAN is enough, and a dynamic IPv4 works. Behind CGNAT, a routed modem or multiple NAT layers, try standard selection first when reconnecting from the same source port preserves the public IP and port seen by the service.

If the mapping expires on disconnect, experimental TCP port anchoring may help. Development builds let you enable it per target. It’s off by default and unavailable in v1.0.1. Check the result on real TCP connections. [Host an anchor](guide/anchor-server.md)

[Check fit](guide/fit.md) · [CGNAT options](guide/cgnat.md) · [Pre-installation checklist](start/preflight.md) · [Download](download.md) · [简体中文](zh/index.md)

## What changes

Routing selects the WAN first. Only matching new IPv4 TCP connections use the pool. An empty slot results in immediate ordinary NAT. Selection may offer no gain if latency differences do not persist. [How it works](design.md)

In an early observation, 3,626 of 3,636 connections received a preferred port. Mean handshake latency fell 4.15% against concurrent random probes, weighted by connection count. One target had a worse P95. [Methods and data](results.md)

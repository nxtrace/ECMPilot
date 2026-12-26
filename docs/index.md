# ECMPilot

ECMPilot tests source ports on the current WAN for proxy, tunnel and cross-region services. Matching new connections can use ports with lower measured latency. Existing sessions keep their NAT mapping.

| Requirement | Check |
| --- | --- |
| System | OpenWrt or ImmortalWrt 24.10, 25.12 or experimental SNAPSHOT |
| Architecture | x86_64 · ARM64 experimental |
| Network | **Public IPv4 and some CGNAT networks are supported.** OpenWrt must control the outgoing source port of locally initiated or forwarded IPv4 TCP connections. |
| Service | A stable TCP port, a remote public IPv4 address or a hostname that resolves to one, and permission for periodic short connections. |

Your WAN doesn’t need a dedicated public address. One WAN is enough, and a dynamic IPv4 works. Behind CGNAT, a routed modem or multiple NAT layers, try standard selection first when reconnecting from the same source port preserves the public IP and port seen by the service.

If the mapping expires on disconnect, experimental TCP port anchoring may help. It requires v1.1.0 or later and is off by default. Enable it per target. Check the result on real TCP connections. [Host an anchor](guide/anchor-server.md)

[Check fit](guide/fit.md) · [CGNAT options](guide/cgnat.md) · [Pre-installation checklist](start/preflight.md) · [Download](download.md) · [简体中文](zh/index.md)
**Router installation** · [One-click install](install.md#quick-install) · [AI agent](install.md#ai-install) · [Manual / offline](install.md#manual-install)


## What changes

Routing selects the WAN first. Only matching new IPv4 TCP connections use the pool. Each connection can skip up to eight empty slots before ordinary NAT takes over. Selection may offer no gain if latency differences do not persist. [How it works](design.md)

## 24 hours in production

Across 24 targets and three uplinks, 28,731 of 29,161 new connections received preferred ports. Including two warm-ups, the **98.53%** hit rate fell short of the 99% goal. All 430 fallbacks received a handshake reply. Three preferred attempts timed out.

Against concurrent random probes, 27,766 matched business handshakes showed a **4.00% reduction (2.46 ms)** in connection-weighted mean RTT. The mean fell at 23 targets and rose at one. Weighted jitter increased by 1.10 ms. [Full-day and early results](results.md)

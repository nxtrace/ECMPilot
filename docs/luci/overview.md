# Overview

[简体中文](../zh/luci/overview.md) · [First target](../start/first-target.md) · [Gains](benefits.md)

Open **Services → ECMPilot → Overview** in LuCI. Choose the WAN that carries your traffic, then follow a new connection through port assignment and the TCP handshake. With an empty list, open [Guided setup](../start/first-target.md#guided-setup).

![New dashboard with eight fictional targets on two WANs and 230 available ports](../assets/guide/en/overview.png)

## Three time ranges on one screen

| Cards | Time range | What to check |
| --- | --- | --- |
| Live targets, Connections, Available ports | Latest snapshot. Only targets currently Live count toward available stock | All eight targets are live in the example. The pool holds 230 ready ports against a current target of 256 |
| Traffic gain, Probe gain, Hit rate | Settled data for the selected 1 h, 6 h, 24 h or 7 d | Check the reporting cutoff and sample counts. The latest few minutes may still be pending |
| Issued today, Probe traffic | Since midnight on the router. Traffic includes both directions | Changing the time range leaves the daily starting point unchanged. Incomplete coverage means some probes were unmetered |

In this simulation, the 24-hour hit rate of 97.85% includes 75 fallbacks. The 2,452 assignments for **today** start at midnight. Combining those periods would give the wrong hit rate. The 3,411 traffic samples have matching controls.

## Follow one fresh connection

1. Expand the WAN and search by name, IP or tag. Check for **Live**. See [Target details](details.md) for Learning, Observe, Pilot, Disabled and Offline.
2. Open another IPv4 TCP connection from a client on this path. Keep the existing session open. Check **New in 1 min**, then inspect assignments and fallbacks in the target details. An application pool may have reused a socket.
3. Choose **Connections** and **Port pool** for the two charts. In the new UI, select a time bucket to compare fallbacks with available stock. Use the arrow keys to move and `Esc` to release. The chart toolbar opens a data table or larger view and can collapse a chart.
4. After the first assignments, review [Gains](benefits.md). A hit can still be slower. A dash or missing control calls for checking successful selected handshakes and random controls in the same window.

## Refresh and switch views

The default interval is 5 seconds. Other options are 10, 30 or 60 seconds, or pause. Pausing affects the page only. A stale snapshot blocks writes. Refresh to read current status. For an incompatible version, pending configuration or limited access, see [Settings](settings.md).

**Classic** and **New UI** share the same service. Classic may list domains or addresses in place of display names. Match entries by WAN and remote IP and port. If the new assets fail to load, open `/cgi-bin/luci/admin/services/ecmp_optimizer?ecmp_ui=classic` on your signed-in router.

![Classic dashboard showing the same synthetic services grouped by WAN and domain](../assets/guide/en/classic.png)

## Offline help and online docs

Open **Help** in either dashboard to select a topic. Both views follow the LuCI language. v1.0.1 includes bilingual help. The [standalone update](../download.md#panel-update) is only for x86_64 installations with both packages at **1.0.0-r1**.

![Offline first-target instructions with related topics and an online documentation link](../assets/guide/en/help.png)

<!-- interactive -->

The panel includes offline help. Select **Open docs** to open the topic in a new tab. See [Security and privacy](../development/security.md).

For the next check, choose [No hits](../troubleshooting/hits.md), [Empty pool](../troubleshooting/inventory.md) or [Latency is unchanged](../troubleshooting/benefit.md).

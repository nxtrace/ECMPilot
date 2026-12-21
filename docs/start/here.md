# Start here

Choose a remote service that allows periodic TCP probes. Check the **remote public IPv4 address, TCP port and outgoing device**. For a proxy, use the server’s port, even when the client listens on a different local port.

Your WAN can have a private IPv4 address. OpenWrt needs to control the outgoing TCP source port. If the service sees a stable public IP and port on reconnect, start with standard selection.

<!-- interactive -->

## The first connection

Use [one WAN](../practice/single-wan.md) and a single target. Start in observation mode. It sends probes and isolates two source port ranges, so plan for a NAT change even before you enable preferred allocation. Do this only on a service that allows connection probes.

1. [Check the network and router](preflight.md), then [choose the service and WAN](prepare.md).
2. [Install the signed kit](../install.md). New installations start disabled.
3. Use [Guided setup](first-target.md#guided-setup) to add the first target. Confirm observation, check the probes, then confirm selection separately.
4. Wait for ready ports and [open a fresh TCP connection](verify.md). Confirm the assignment, then compare actual handshake times with random probes from the same periods.

## Choose a different starting point

| Task | Read |
| --- | --- |
| Determine whether selection can help | [Check fit](../guide/fit.md) · [Simulation](../design.md) |
| The mapping changes behind a routed modem, CGNAT or multiple NAT layers | [CGNAT options](../guide/cgnat.md) · Experimental TCP anchoring requires v1.1.0 or later. It is off by default and enabled per target. |
| Keep an existing routing policy | [Multi-WAN and iKuai](../practice/multi-wan.md) |
| Investigate missing ports | [Inventory](../troubleshooting/inventory.md) · [Missed allocations](../troubleshooting/hits.md) |
| Estimate the cost of more targets | [Calculators](../evaluation/calculators.md) |
| Understand measurements | [Study data](../results.md) · [Methods and data](../evaluation/metrics.md) |
| Already using the original pair | [Update LuCI only](upgrade.md#panel-update) |
| Restore the previous setup | [Roll back](upgrade.md) · [Withdraw NAT and uninstall](uninstall.md) |
| Work from source | [Architecture](../development/architecture.md) · [Build](../build.md) · [AI packs](../development/ai.md) |

A single long-lived tunnel only gets one chance to receive a preferred port when it connects. ECMPilot never moves an established connection.

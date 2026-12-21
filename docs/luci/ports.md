# Port pool and records

[简体中文](../zh/luci/ports.md) · [Target details](details.md) · [Pool sizing](../advanced/inventory.md)

Open **Target details → Port pool** to inspect WAN source ports. The remote service keeps its listening port. Search by source port or filter by state. Select a row to check RTT, last verification and last use.

![Example pool with 34 tracked ports including 31 ready, two spare and one cooling](../assets/guide/en/ports.png)

## Why the list is larger than the ready count

In the simulation, **31 / 32** means 31 ports are ready against a goal of 32. The **34** rows include two spares and one cooling port.

| State | Available now? | What happens next |
| --- | --- | --- |
| Ready | Yes, in the assignment sequence | Matching new connections take slots in order. Sorting the view leaves that order unchanged |
| Spare | Waiting for a slot | Can fill a gap when eligible |
| Cooling | No | Check the deadline and connection tracking |
| Pending | No | Waiting for an independent retest, queued or in progress |
| Busy | Already in use | Wait for release and cooldown |

The list covers tracked states for this target. Excluded ports are omitted. A notice that only ready ports are shown means the other states and timeline need a matching core version.

## Inspect one port

1. Choose source port `61100` in the example. Verify the **WAN, outbound IPv4 address, remote IPv4 address and TCP port**. Select the port again after an address change. The same number in a different scope has separate measurements.
2. Review the last verification, retest pass rate and last use. The rate divides retained ports by graded retests. Last use comes from an observed selected connection. Aggregate assignments cannot establish when a specific port was used.
3. Select 24 h, 7 d or 30 d. In **Retests and traffic**, separate discovery, independent retests and traffic. Classic labels traffic **Selected traffic**. Check the result column for failures and retransmissions. A missing RTT has no numeric value. Older observations may have only a [daily summary](history.md).

## Retest and live handshake

The difference is live RTT minus the latest earlier valid retest on that source port in the same exploration cycle. The gap must be under 60 minutes. Without that reference, the difference is unavailable.

In the example, port `61100` recorded a 90.57 ms live handshake after a 90.00 ms retest. The difference is **+0.57 ms**.

- **Observed retransmission** means the monitor saw a repeated SYN. That handshake contributes no RTT.
- **Possible retransmission** is a timing clue. A valid handshake took over one second, exceeded the retest by 900–1200 ms and took at least four times as long. The measured RTT still counts toward gain. Timing alone cannot establish packet loss.

## Cooldown and expiry

![Learning target with measured RTTs and no ready ports during cooldown](../assets/guide/en/cooldown.png)

A port can have a measured RTT while cooling. The core enforces a 125-second cooldown and checks Conntrack, probe use and reservations. The quality check still applies when the timer ends. A qualifying live handshake without retransmission can refresh port quality. Staggered replacement starts after 45 minutes when suitable reserves exist. Quality expires 60 minutes after the qualifying measurement.

When fallbacks occur despite available stock, compare assignment and fallback counts for the same period. The next slot may be empty even though later ones still hold ports. A refill may also have occurred since the fallback.

For recurring gaps, [check inventory](../troubleshooting/inventory.md), bursts of new connections, cooldowns, retest pass rates and protection status. Leave Conntrack intact. An upstream NAT may rewrite the source port. [Verify it at the server](../troubleshooting/nat.md).

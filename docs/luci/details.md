# Target details

[简体中文](../zh/luci/details.md) · [Manage targets](manage.md) · [Port pool](ports.md)

Select a name in **Overview** or open **Details** from the row menu. Check the remote IP and TCP port, the selected WAN and its current address. A service name can stay the same while a new address or route invalidates past port choices.

![Fictional Gateway on WAN A with separate values for the selected period and recent handshakes](../assets/guide/en/details.png)

See [Open connections](ports.md) at the top of **Status**. The RTT is measured at setup. A connection can keep carrying traffic without adding a new point to the gain chart.

## Read the state

| State | Meaning and next check |
| --- | --- |
| Learning | The pool is warming up. Check [cooldowns and retests](ports.md) and wait for the first ready ports |
| Observe | Probes and ordinary port isolation continue. No preferred assignments are made. Traffic gain may be blank |
| Pilot | Only designated sources and source ports qualify. Start a new target in Observe. See [pilot conditions](../reference/target.md) |
| Live | Matching new flows can request preferred ports. Check actual assignments and fallback counts |
| Paused, Offline | Check the core switch, outbound address and [load protection](monitoring.md) before retrying |
| Disabled, Unknown | Disabled retains the saved target. For Unknown, check snapshot age, API compatibility and [events](history.md) |

**Auto** is a configured policy. **Bands** or **Top 20%** shows the method currently in use. Auto can accept a distinct fast band directly. Without a clear split it shortlists the fastest fifth for independent retesting.

## Compare the two sample sets

**Status → RTT comparison** shows random probes, retests and live handshakes over the selected period. Traffic gain uses only samples with a control in the same period, so it can differ from the gap between overall means.

**TCP handshakes** shows up to 256 recent valid RTTs per group in the current run. A connection that succeeds after a retransmission counts toward success but contributes no RTT. Timing runs from SYN to SYN-ACK and excludes TLS and application processing.

**Counters** shows live assignments, empty and inactive fallbacks, and conflicts. Use differences from the same run to check a single assignment. Take a new baseline after a restart or WAN change. Open **Trends** for changes over time, [Port pool](ports.md) to inspect a source port or [Events](history.md) for context.

## Live handshake anomalies

For the selected period, anomalies = attempts − valid RTTs + valid handshakes over one second. Failures, timeouts and observed retransmissions have no valid RTT. A failed attempt with a retransmission counts once. Incomplete counts or latency coverage produce a dash.

![Three anomalies in seven simulated attempts with retest and live times by source port](../assets/guide/en/handshakes.png)

**View anomalies** shows up to 50 of the latest archived anomalies in the last 24 hours for the current WAN, egress address and destination. This list has its own time range. Recent handshakes may still be pending. An individual failure record cannot distinguish a timeout from another cause. See [source port history](ports.md) to compare the retest and the live handshake.

## Retest or relearn

- **Retest** queues up to eight eligible ports and a set of random controls. Check the port records after the batch finishes.
- **Relearn** addresses a confirmed change in the RTT distribution. It clears this target's learned state, withdraws unused stock and starts discovery again. Matching new flows fall back during warm-up. Existing sessions and cooldowns stay in place.
- Manual maintenance on the same target requires at least 125 seconds between accepted requests. Check for protection, an active batch, a retry delay or a lack of eligible ports before trying again.

Both actions take effect on confirmation. Resetting a draft cannot undo them. To pause assignments, edit the mode to Observe and apply. To stop probing and remove isolation, [disable the target](manage.md).

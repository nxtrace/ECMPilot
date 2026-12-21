# High hit rate but little improvement

A high hit rate can coincide with a worse P95. Check assignments, probe results and application timing separately.

## Check locally

```sh
ubus call ecmp-optimizer history '{"kind":"target","limit":8}'
```

1. Select one target, one WAN and a completed period. Look for new application handshakes and random controls in that period. Missing samples leave the gain unknown.
2. Compare mean, median and P95 alongside sample sizes, retransmissions and failed attempts. A few fast reconnects can dominate a short interval. See [metric definitions](../evaluation/metrics.md).
3. Check [upstream NAT](nat.md), address churn and whether the network distributes traffic by port. Strong probe results and weak business results can also reflect ageing or traffic that reuses existing connections.

## A lower median with a higher mean

In the [full-day case](../practice/production.md), T21 had 1,232 matched business handshakes. Five valid RTTs exceeded one second. The mean was 4.50% above the control. For the same target and uplink, check the slow count, total samples and difference from the previous valid retest. Without a reference, that difference is unknown.

A handshake over one second is slow. Record a retransmission only with evidence of a repeated SYN. A timeout requires checking that no reply arrived before the deadline. Avoid adding these counts together. Keep the original mean alongside the median and P95.

## Recover and verify

For repeated slowdowns, switch to Observe and compare periods with similar load. Disable the target to stop probes. A gain below 2% does not turn it off automatically.

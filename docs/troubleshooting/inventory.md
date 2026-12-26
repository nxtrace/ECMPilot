# Available stock stays at zero

Check the mode. Observe can have candidates and spares while the ready count stays at zero. Since v1.4.0 each connection in Live can skip up to eight empty slots. A ninth miss sends the connection through ordinary NAT.

## Check locally

```sh
ubus call ecmp-optimizer status
```

1. Compare `available`, `spare`, `cooling`, `candidates` and `stock` for one target. For missing measurements, [check probes](probe.md).
2. A recent start, uplink change or reuse needs Conntrack release and a 125-second cooldown. Continuous distributions require independent retesting and another cooldown. A retry timer can extend both.
3. Check for bursts as the pool runs low. Compare excluded ranges and busy ports with the increase in `fallback_empty`. A later snapshot cannot show which slot was available at the time.

## Empty pool or empty slot?

In the [full-day case](../practice/production.md), T09 had 29 empty lookups and zero ports ready at close. T21 had 13 empty lookups and 66 ports ready at close. Check inventory around the actual miss. When only a closing snapshot is available, either an exhausted pool or a gap at the front remains possible.

## Recover and verify

Use the [sizing guide](../advanced/inventory.md) before raising one floor. Confirm new assignments resume and fallbacks subside under comparable demand. Never force reuse by clearing connection tracking.

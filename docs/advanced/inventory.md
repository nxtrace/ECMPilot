# Plan ready inventory

Size the pool for bursts of **new TCP connections**. The floor is the number of source ports you want ready for each target. Count active, cooling, pending and spare ports separately.

## Refill budget

A new batch normally starts 15 minutes after the previous one finishes. Demand can trigger an earlier refill. Warm-up starts with 96 ports and can add batches of up to 32, for a total of 512. The table shows the limits for routine batches.

| Ready relative to target | Controls | Retests | Fresh |
| --- | ---: | ---: | ---: |
| Less than one quarter | 16 | 16 | 96 |
| At least one quarter, below target | 8 | 8 | 16 |
| At or above target | 8 | 8 | 0 |

## Recovery after an upgrade

The [full-day run](../results.md) included two core upgrades. Revision r2 introduced earlier retesting and spares. Its 26 min 04 s warm-up saw 176 inactive fallbacks. Revision r3 raised the initial cap to eight starts per second and eight in flight. Its 14 min 36 s warm-up saw 163 inactive fallbacks and one empty slot. Targets became ready at different times, so some connections used preferred ports during warm-up.

Since v1.0.1, the core can prioritize startup using the day's new connections to the same target on the same uplink and address. A process restart rebuilds stock from the configured floor. Historical entries cannot be issued directly. Until a target activates, new connections use ordinary ports and existing mappings stay in place. A later shortage cannot reactivate the higher startup rate.

Version v1.1.0 introduces [pool handoff for planned upgrades](../reference/cli.md#pool-handoff). The first upgrade from v1.0.1 still requires warm-up. The field day did not include a handoff.

Routine probes share 4 starts per second and 4 in flight by default. High performance raises both limits to 8. When entries are about to expire and spares are scarce, the scheduler can [retest earlier](../development/algorithm.md). Quality, cooldown and occupancy checks still apply.

## Scale up and down

A qualifying miss or sustained pressure can double the target through 32, 64 and 128. Sustained surplus for a day can halve it, down to the configured floor. A floor of 128 removes this room to shrink.

Enter the measured time between refills in the [calculator](../evaluation/calculators.md#inventory). Check both `available` and `spare`. A connection can skip up to eight empty slots. Check `contiguous` for the length of the ready prefix. [Investigate a stock gap](../troubleshooting/inventory.md).

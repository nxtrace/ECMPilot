# Load protection

The global warm-up limit is 8 starts per second and 8 in flight. Routine probes share 4 starts per second and 4 in flight by default. High performance raises both limits to 8. Each target is capped at 4 starts per second and 2 in flight. A shortage after activation stays within the regular budget.

## Read the guard state

Every 3 consecutive warnings lower the shared rate and concurrency by one step. The limits of 8, 4 and 2 correspond to gaps of 126, 252 and 505 ms. A pause stops probes and preferred assignments. New connections use ordinary ports and existing mappings stay in place.

By default, any hard limit pauses work immediately. In High performance mode, service CPU or per-core soft IRQ must reach a hard limit for 3 consecutive samples, taken 4 seconds apart. System CPU, memory, Conntrack usage and an unreadable Conntrack limit still trigger immediate protection.

Each recovery step requires 5 healthy minutes by default or 30 healthy seconds in High performance mode. After a pause, the cap rises to 2, then 4. High performance or unfinished warm-up allows the next step to 8. A new warning restarts the timer.

[All thresholds](../design.md#load-protection) · [Memory tiers](../compatibility.md#memory-tiers)

Three consecutive failures or retransmissions for a target can defer that target by 15 minutes. Check `retry_after` before interpreting a quiet target as global load protection.

## Reduce work safely

In [Monitoring](../luci/monitoring.md), check service CPU, peak per-core soft IRQ load, available memory and Conntrack usage against [measured overhead](../evaluation/overhead.md). For sustained load, stagger activation, remove unnecessary targets and size each pool for demand. Keep protection thresholds in place.

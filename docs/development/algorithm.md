# Selection algorithm

The core uses fresh exploration and random controls to estimate the baseline. Already selected ports would bias that distribution toward shorter handshakes.

## Finding a boundary

In [quality.go](../../packages/ecmp-optimizer/quality.go), sort the `n` valid observations. Require `n ≥ 16`. Consider only splits leaving at least `max(4, floor(n / 6))` samples on each side. Let `g` be the largest adjacent gap and `d` the difference between the two middle observations selected within the resulting groups.

- Require `g ≥ max(1 ms, 0.30 × IQR)`. The quartiles use indices `floor(n / 4)` and `floor(3n / 4)` from zero.
- Require `d ≥ 1 ms` and `g ≥ 0.28 × d`.
- Use the midpoint of the gap as the boundary. Otherwise use [percentile qualification](../../packages/ecmp-optimizer/percentile.go). The explicit `percentile` setting bypasses band detection for qualification.

## Reuse and failure

A successful measurement is only one condition for [adding a port to the pool](../../packages/ecmp-optimizer/pool.go). The pool also checks the WAN and destination, existing mappings, cooldown, reservations and time to expiry. Check existing connections separately to verify their NAT bindings.

The counters distinguish an empty slot at the cursor from an inactive pool. A slot can be assigned only once. The [business hit denominator](../evaluation/metrics.md#hit-rate) includes both forms of fallback. A control timeout supplies no RTT. Retain it in the failure count.

## Replenishment and startup

The following scheduling changes apply from v1.0.1.

The kernel consumes map entries in order. A free port farther down the queue cannot cover an empty entry at the cursor. The publisher fills gaps in place and keeps up to 8 qualified replacements when at least 16 entries are available. It never moves an unspent port to another live entry. A new SYN may have consumed the old entry while the update was being prepared.

The scheduler checks the next 16 positions for expiry within 180 seconds. During the second half of a normal 15-minute interval, it can bring the next retest forward when at least 3 entries are about to expire and the gaps plus expiring entries outnumber the replacements. This requires a full batch of 8 eligible candidates. The batch uses the next scheduled round, adds no exploration and leaves the 125-second cooldown in place. A burst or a change in the RTT distribution can still cause ordinary fallback.

Eligible targets start in descending order of today’s new connections for the same WAN, source address and destination. At 8, 4 or 2 starts per second, the next target waits at least 15, 30 or 58 seconds after the last actual admission. A pause does not accumulate launch credits. The 125-second reuse guard still applies.

The global warm-up limit is 8 starts per second and 8 in flight. Routine probes share 4 starts per second and 4 in flight by default. High performance raises both limits to 8. Each target is capped at 4 starts per second and 2 in flight. A pending initial pool enables the faster schedule. Observation-only targets do not trigger it. In default mode the cap returns to 4 on the update that activates the last waiting target. The preceding 60-second average can remain above 4 briefly.

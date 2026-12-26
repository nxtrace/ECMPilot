# Selection algorithm

The core uses fresh exploration and random controls to estimate the baseline. Already selected ports would bias that distribution toward shorter handshakes.

## Finding a boundary

In [quality.go](../../packages/ecmp-optimizer/quality.go), sort the `n` valid observations. Require `n ≥ 16`. Consider only splits leaving at least `max(4, floor(n / 6))` samples on each side. Let `g` be the largest adjacent gap and `d` the difference between the two middle observations selected within the resulting groups.

- Require `g ≥ max(1 ms, 0.30 × IQR)`. The quartiles use indices `floor(n / 4)` and `floor(3n / 4)` from zero.
- Require `d ≥ 1 ms` and `g ≥ 0.28 × d`.
- Use the midpoint of the gap as the boundary. Otherwise use [percentile qualification](../../packages/ecmp-optimizer/percentile.go). The explicit `percentile` setting bypasses band detection for qualification.

## Reuse and failure

A successful measurement is only one condition for [adding a port to the pool](../../packages/ecmp-optimizer/pool.go). The pool also checks the WAN and destination, existing mappings, cooldown, reservations and time to expiry. Check existing connections separately to verify their NAT bindings.

The counters distinguish exhausting the lookup limit from an inactive pool. A slot can be assigned only once. The [business hit denominator](../evaluation/metrics.md#hit-rate) includes both forms of fallback. A control timeout supplies no RTT. Retain it in the failure count.

## Replenishment and startup

Since v1.4.0 each matching initial SYN can make up to nine lookups. All attempts share a single atomic cursor. A successful assignment ends the search. A connection that skips one or more gaps counts once in both `issued` and `recovered`. Nine misses count once in `fallback_empty`. The cursor counts positions, including holes. Concurrent connections can interleave their lookups.

With at least 16 ready entries, the publisher fills gaps in place and can hold up to eight spares for the next 180 seconds. It never moves an unspent port to another live entry. A concurrent SYN may have consumed that entry before the update commits.

Within ten minutes of a regular round, the scheduler looks ten minutes ahead across the next 16 positions. When at least half the goal remains, it can advance the round if there is a gap or at least three expiring entries and reserves cannot cover them. A full batch of eight candidates can finish cooling first. With fewer candidates it retests those ready and can explore 16–40 ports, subject to available ports and existing limits. New percentile candidates need an independent confirmation after cooldown. The 125-second reuse guard and shared rate limits still apply.

Eligible targets start in descending order of today’s new connections for the same WAN, source address and destination. At 8, 4 or 2 starts per second, the next target waits at least 15, 30 or 58 seconds after the last actual admission. A pause does not accumulate launch credits. The 125-second reuse guard still applies.

The global warm-up limit is 8 starts per second and 8 in flight. Routine probes share 4 starts per second and 4 in flight by default. High performance raises both limits to 8. Each target is capped at 4 starts per second and 2 in flight. A pending initial pool enables the faster schedule. Observation-only targets do not trigger it. In default mode the cap returns to 4 on the update that activates the last waiting target. The preceding 60-second average can remain above 4 briefly.

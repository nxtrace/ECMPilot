# Estimate probe traffic, stock and benefit

Estimate pool size using peak connection rates and the time between refills. Adjust probe traffic and expected handshake savings separately.

<!-- interactive -->

## Full-day presets

- Probe budget uses 24 targets and roughly 270 bytes per probe. Your batch settings remain unchanged. [Measured traffic](overhead.md) includes warm-up and refills.
- Stock presets set only the sampled one-minute peak and median batch interval rounded to seconds. They may occur at different times. Assuming a sustained peak can overstate demand.
- RTT savings uses the matched means and full-day assignment counts in the [target table](../public/data/day-targets.csv). T09 had empty slots. T21 had a slower mean. Counts include both warm-ups.

<a id="budget"></a>

## Probe budget

Estimate regular maintenance only. Initial warm-up can use a shorter 126 ms interval and a different batch size. For `N` similar targets with `E` new probes, `C` controls and `R` retests per round, assume `N × (E + C + R)` attempts. Multiply by 96 nominal quarter-hours and the combined send and receive bytes per attempt. Divide by 1,048,576 for MiB/day.

With 24 targets, 16 new ports, 8 controls, 8 retests and 300 B per connection, expect 768 attempts per round and about 21.09 MiB/day. At the default 252 ms spacing, at least 193.284 seconds separate the first and last starts. High performance reduces the minimum to 96.642 seconds at 126 ms spacing. At the lowest active rate, the interval rises to 505 ms. Timeouts, startup, recovery, refill demand and the wait after each batch can change the number of daily rounds.

<a id="inventory"></a>

## Pool size

Estimate the spare capacity needed during a refill gap as `ceil((new connections per minute × gap in seconds / 60 + extra burst) × (1 + margin / 100))`. Round up to 32, 64 or 128. With 12 per minute, a 125-second gap, 8 extra arrivals and 20% headroom, the estimate is 40. Try a floor of 64.

The refill gap is an assumption. Measure it at the busiest times. A 60-second average lifetime followed by 125 seconds of cooldown ties up about 37 ports at that rate. Occupied ports are separate from ready stock. Above 128, review the workload and fallbacks. Raising the floor cannot fix an empty head slot on its own.

<a id="benefit"></a>

## Weighted benefit

For one endpoint and interval, compute `D = control mean − preferred mean`. Relative reduction is `100 × D / control mean`. Hit rate is `issued / (issued + empty + inactive)`. With 135 ms, 130 ms, 96 hits, 3 empty and 1 inactive, the difference is 5 ms (3.70%). At a 96% hit rate, assuming ordinary connections match the controls, that is 4.8 ms per attempt.

A negative result is possible. Use completed pairs and report failures separately. For multiple targets weight **each target’s own reduction** by its valid preferred sample count. [Read the definitions](metrics.md).

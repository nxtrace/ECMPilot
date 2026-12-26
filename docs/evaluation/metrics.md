# Reading hit rate, latency and retests

[简体中文](../zh/evaluation/metrics.md) · [Field results](../results.md) · [Local measurements](experiment.md)

Check what share of new connections received preferred ports and how their handshakes compared with random probes. Look separately for a rise in P95, failures or retransmissions.

<a id="business"></a>

## Business benefit

Measure from the outbound SYN on the WAN to the first matching inbound SYN-ACK. A valid sample needs a successful response, a measurable interval and no repeated SYN. This excludes DNS, the final ACK, TLS, authentication, the first application byte and transfer throughput.

For one target over the same period, let `C` be the mean of ordinary-range random TCP probes and `P` the mean of valid preferred business handshakes. The comparison is meaningful only with samples on both sides.

- Milliseconds saved = `C − P`.
- Relative reduction = `100 × (C − P) / C`, for `C > 0`.
- A positive result means faster handshakes. A missing control leaves the comparison undefined. Report the sample counts, including any missing coverage.

In the [early snapshot](../public/data/targets.csv), T02 recorded `C = 56.620` and `P = 55.983` ms. The saving was 0.637 ms, or 1.13%. The ordinary connections that fell back under load were counted separately. They are a poor baseline because their timing depends on stock and availability.

**LuCI history** groups samples by target, WAN, outbound address, server address and port. An interval qualifies when both `Control` and `Optimized` have valid samples. For one target, both means receive the same weight, `Optimized.N` for that interval. A chart of all valid handshakes may include other intervals.

**Median gain** requires both medians in the same interval. Within each target, weight each interval's control and live medians by that interval's `Optimized.N`. Call the two weighted averages C and P. The saving is C − P milliseconds and the gain is (C − P) ÷ C. Across targets, average the savings and percentages separately, using either matched live counts or one vote per target. Pooling a day's samples before taking the median measures something different.

**The full-day study** uses complete quarter-hour windows. Each control sample carries weight equal to the valid preferred count divided by the valid control count in its window. Within a target, combine controls with these weights and give each valid business handshake equal weight, including those over one second. Weight target percentages and millisecond differences separately by matched business count. [Full-day results](../results.md)

**The early run** pools both capture periods within each target first. It then averages the per-target millisecond differences and the per-target percentages separately. Business weighting uses that target's valid preferred count. Equal weighting assigns each eligible target a weight of one. A millisecond on a 40 ms path represents a larger percentage than a millisecond on a 160 ms path. Dividing two pooled means or averaging the trend points will give different results.

<a id="probe"></a>

<a id="probe-benefit-and-retention"></a>

## Probe gains and retest pass rate

| Live statistics | Purpose | Historical comparison |
| --- | --- | --- |
| `stats.explore` | Try fresh source ports | Discovery is selection data. Keep it out of the independent result. |
| `stats.control` | Sample random ordinary ports | `Control` provides the contemporary baseline. |
| `stats.recheck` | Measure a candidate again | Compare `Recheck` with `Control`, weighted by `Recheck.N` per interval. |

The target's live `gain_ms` is the difference between the last round's control and retest means when both are available. It can appear before any preferred business traffic. Compare probe evidence with `stats.optimized` and actual business history before judging an application.

**Retest pass rate** = `100 × kept / checked`. The numerator counts retests that met the current cutoff again. The denominator includes only graded retests. The full day had 19,752 passes out of 21,575 (91.55%). The early run had 1,958 out of 2,104 (93.06%). The [scheduled retest experiment](stability.md) used a different comparison and denominator.

<a id="hit-rate"></a>

## Preferred hit rate

Take differences of cumulative counters over one uninterrupted target lifetime. Keep the same WAN, egress IPv4 address, destination, device, mode and strategy. Start a new baseline after a restart, reinitialization or counter reset.

| Counter | Counted event |
| --- | --- |
| `issued` | A successful preferred lookup, including controlled pilot allocations |
| `fallback_empty` | No port found within the lookup limit. |
| `recovered` | Connections assigned after a miss. Already included in `issued`. |
| `contiguous` | Current ready entries before the first gap. |
| `fallback_inactive` | Ordinary NAT because selection was bypassed, including warm-up, observation and lease expiry |
| `non_initial`, `probe_nat` | Non-initial traffic and marked probes, outside the business denominator |

For a business-only `live` interval, preferred hit rate = `100 × issued / (issued + fallback_empty + fallback_inactive)`. No new connections means no rate. The aggregate is a ratio of sums across the same period.

LuCI subtracts `pilot` attempts from `issued` when reporting business counts. Keep `pilot` and `observe` intervals separate from a live comparison. The kernel allocation count, the port seen on a remote server and the application outcome are distinct observations. A later NAT may rewrite a preferred port.

The full day gives `100 × 28,731 / (28,731 + 91 + 339) = 98.53%`, including both warm-ups. Fallback describes the choice of source port. All 430 ordinary fallbacks completed the handshake.

The early run gives `100 × 3,626 / (3,626 + 10 + 0) = 99.72%`. That says nothing about how much faster a particular connection was. Of the preferred handshakes, 396 were outside packet capture coverage and three had retransmissions. That leaves 3,227 valid preferred RTTs.

<a id="p95"></a>

## P95, jitter and failures

Sort the valid RTTs. The median is the middle value or the mean of the middle two. P95 is the value at position `ceil(0.95 × n)`, counting from one. Jitter here is the population standard deviation. With 16 samples, P95 is the maximum. Always keep the sample count next to the percentile.

- In the full-day run, T21 had five valid handshakes over one second. Its median fell while the mean rose. Keep slow RTTs in the sample. Only an observed duplicate SYN establishes a retransmission here.
- In the early run T02's P95 moved from 75.772 to 76.520 ms. The reported reduction is −0.748 ms. A lower mean can coexist with a worse tail.
- A weighted average of target P95 differences describes target-level changes. It cannot reconstruct the P95 of all handshakes. Merging periods requires the underlying samples or frequency bins. LuCI can coarsen bins on large datasets. Historical summaries without complete bins cannot support an exact multi-window percentile.
- `Connected` records a reply for observed business traffic. A matching reset while the SYN is pending counts as `Failed`. An unanswered business attempt is evaluated after 5 s. Background connects have a 2.5 s dial deadline. Local bind errors have their own count.
- `Retransmit` can overlap with a later reply or timeout. Keep it out of the clean RTT distribution and do not add it to failures. Missing observations, dropped samples and traffic crossing a reporting boundary can leave counts unmatched.

## Choosing a window

`ubus call ecmp-optimizer status` gives a current snapshot. Counters are cumulative, but each class keeps only its most recent 256 valid RTTs. Subtracting rolling means or `Valid` values cannot recover an interval.

Target history normally closes every 15 minutes. Each distribution retains up to 4,096 RTTs per interval and reports overflow in `Dropped`. Check for missing intervals, identity changes and differences between paired and total sample counts. Keep a separate application metric when time to first byte, transfer rate or reconnect success matters.

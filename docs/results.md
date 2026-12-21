# What changed in a live network

[简体中文](zh/results.md) · [Production case](practice/production.md) · [Run a local comparison](evaluation/experiment.md)

Across 24 hours, 24 fixed IPv4 TCP targets on three uplinks saw **29,161 new connections**. Mean handshake RTT was **4.00% lower (2.46 ms)** than concurrent random probes to the same targets on the same uplinks, weighted by matched business volume. The mean fell for 23 targets and rose for one. Weighted jitter increased by 1.10 ms.

**The full-day hit rate of 98.53% fell short of the 99% goal.** There were 28,731 preferred assignments and 430 ordinary fallbacks. In total, 29,158 connections received a SYN-ACK, three timed out and no port conflicts were recorded. Every fallback received a reply.

<!-- interactive -->

## Full day by uplink

| Uplink | Targets | Preferred / new | Hit rate | Matched business / control | Mean reduction | Reduction |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 2 | 688 / 703 | 97.87% | 650 / 1,660 | 4.71 ms | 3.65% |
| B | 15 | 21,001 / 21,302 | 98.59% | 20,313 / 12,516 | 2.82 ms | 4.79% |
| C | 7 | 7,042 / 7,156 | 98.41% | 6,803 / 6,883 | 1.17 ms | 1.70% |
| All | 24 | 28,731 / 29,161 | 98.53% | 27,766 / 21,059 | 2.46 ms | 4.00% |

The weighted hourly mean improved in all 24 intervals, with reductions from 2.01% to 4.95%. On uplink C, T21's mean rose by 4.50%. Five valid preferred handshakes took over one second. All five count toward the mean. [Investigate slow handshakes](practice/production.md)

## Two upgrades during the run

The observation covered internal core builds 0.2.0-r1, r2 and r3. Revision r2 changed how the service retests expiring ports and holds spares. Revision r3 raised the initial global warm-up limit from four to eight starts per second, returning to four after warm-up. Stage counts come from snapshots at each transition.

| Stage | Duration | Preferred / new | Hit rate | Inactive | Empty slot |
| --- | ---: | ---: | ---: | ---: | ---: |
| r1 | 5 h 13 min 30 s | 7,009 / 7,040 | 99.56% | 0 | 31 |
| r2 warm-up | 26 min 04 s | 226 / 402 | 56.22% | 176 | 0 |
| r2 steady | 7 h 58 min 53 s | 8,966 / 8,982 | 99.82% | 0 | 16 |
| r3 warm-up | 14 min 36 s | 121 / 285 | 42.46% | 163 | 1 |
| r3 steady | 10 h 07 min 00 s | 12,409 / 12,452 | 99.65% | 0 | 43 |

All 339 inactive fallbacks occurred during warm-up. Of 91 further fallbacks due to empty slots, one also occurred during warm-up. Excluding both warm-ups gives 28,384 / 28,474 hits or **99.68%**. This describes only the remaining intervals. Load and target startup order varied between upgrades, so the change in duration cannot be attributed to the higher rate alone.

## Full-day sampling and matching

- The nominal five-minute schedule produced 289 observations including the start. The first and last counters span 86,403 seconds. At each process change, the previous process's final counts and its successor's cumulative counts were accounted for separately.
- Of 28,731 preferred attempts, 28,686 had valid RTTs. Complete quarter-hour windows covered 28,324. Excluding 558 without concurrent controls left 27,766. Valid RTTs over one second stayed in the sample. Retransmissions and timeouts were counted separately.
- Match each complete window by target, remote endpoint, uplink and source address. Weight the control distribution by the business count in that window. Compute each target's statistics, then weight the millisecond and percentage reductions separately by matched business count. One control can cover several business handshakes.
- The hourly series assigns windows by end time. Stage-specific RTT counts require the entire window to fit within the stage. The daily total includes 543 additional business samples from windows spanning boundaries. Averaging hourly percentages will give a different result.

Only probe source ports were randomized. Business traffic had no random assignment. These handshakes cannot establish a change in throughput or application latency, or predict results on other networks or behind CGNAT.

## Early run · 2 h 41 min 03 s

Each study has its own target and uplink IDs. Keep the two sets of counts separate. An early deployment of core 0.2.0-r1 tracked 24 IPv4 TCP services on three WANs for 2 h 41 min 03 s. **3,626 of 3,636 new connections used preferred ports.** The average handshake took **2.60 ms less (4.15%)** than concurrent random probes, weighting targets by valid preferred handshakes. One target had a lower mean but a higher P95.

All 3,636 connections received a SYN-ACK, including 10 that fell back to ordinary ports. Four involved retransmissions. There were zero recorded failures, timeouts or port conflicts. Of 2,104 graded independent retests, 1,958 qualified again (93.06%).

### Early handshake RTT

| Uplink | Targets | Preferred / new | Hit rate | Valid preferred / control RTTs | Mean reduction | Reduction |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | 15 | 2,550 / 2,560 | 99.61% | 2,269 / 1,301 | 2.83 ms | 4.72% |
| B | 7 | 966 / 966 | 100% | 864 / 528 | 1.78 ms | 2.72% |
| C | 2 | 110 / 110 | 100% | 94 / 176 | 4.50 ms | 3.50% |
| All | 24 | 3,626 / 3,636 | 99.72% | 3,227 / 2,005 | 2.60 ms | 4.15% |

All 24 targets had lower means and medians. P95 fell on 23. For 21 targets the mean or median fell by at least 2%. This threshold describes the size of the change. No significance test was run.

**T02 had a 100% hit rate and a slower tail.** On 170 valid business samples and 72 controls, the mean fell from 56.620 to 55.983 ms. P95 rose from 75.772 to 76.520 ms, an increase of 0.748 ms. A workload sensitive to slow requests needs its own application measurements.

### Early captures and method

The counters span 9,663 seconds. Packet captures cover two shorter periods totaling 8,523 seconds (2 h 22 min 03 s). The clock below starts at the beginning of the counter period. Each end is exclusive.

| Elapsed seconds | Valid preferred / control | Ordinary fallback | Mean reduction |
| --- | ---: | ---: | ---: |
| 0–4,527 | 1,812 / 989 | 0 | 4.02% |
| 5,459–9,455 | 1,415 / 1,016 | 8 | 4.25% |

- Of 3,230 preferred and 2,008 control handshakes in the captures, three in each group had repeated SYNs. The latency comparison excludes those six. Eight ordinary fallbacks were recorded separately. Two more took place outside capture coverage.
- Each target's control consists of ordinary-range TCP probes on random ports during the same periods. We pooled the two periods within each target. Business and control samples need not arrive in pairs. No customer traffic was randomly assigned to a control group.
- Each target contributes its own difference in milliseconds and its own percentage reduction. Weighting each by valid preferred samples gives busier targets more influence. Giving every target equal weight yields **3.49 ms and 3.98%**. [Metric definitions](evaluation/metrics.md) explain why the two reductions move in different directions.

A SYN-ACK cannot identify the physical path or establish application health. Probe timing, upstream NAT, traffic mix and return paths can bias the comparison. The histogram and CDF pool raw counts by latency bucket. Different target mixes can move those curves independently of the per-target gains.

## Which experiments are comparable?

| Experiment | Observation | What it establishes |
| --- | --- | --- |
| Original tunnel, before packaging | 505 WebSocket samples over about 4.5 h | The client could keep its winning connection. |
| Same-port reconnects, before packaging | 240 TCP handshakes over about 61 min | 95 of 96 repeats stayed in the original latency band at one endpoint. |
| Scheduled retests, 0.1.0-r18 and 0.1.0-r23 | 14 targets, six rounds, delays from 150 to 3,210 s | 1,256 of 1,344 retests beat their contemporary control median. |
| Full day, 0.2.0-r1 through r3 | 24 targets and two upgrades | Hourly handshake gains and warm-up fallbacks. |
| Early deployment, 0.2.0-r1 | 24 targets, two captures within one short run | Allocation and latency of new business connections under real demand. |

These are independent observations. [Stability and reuse](evaluation/stability.md) describes their limits and missing long-term evidence. The public v1.0.0 packages have [separate isolated validation](development/compatibility-report.md#v100). [Overhead](evaluation/overhead.md) covers probes, forwarding, storage and LuCI.

## Recalculate the snapshot

From a source checkout with Python 3.9 or newer, run the [offline calculator](../tools/research/recalculate.py). It uses the standard library, verifies the file checksums and checks that the counts agree across tables.

```sh
python3 tools/research/recalculate.py --day
python3 tools/research/recalculate.py --day --target T21
python3 tools/research/recalculate.py
python3 tools/research/recalculate.py --target T02 --measure p95
python3 tools/research/recalculate.py --group A --measure median --weight equal
```

With `--day`, `gain_pct` is about 4.00284 overall and −4.49799 for T21. Without it, the early run gives about 4.1497%. A negative reduction means a slowdown. For a separate download, keep all files in the selected set together and pass the directory with `--data`.

### Full-day downloads

[Targets](public/data/day-targets.csv) · [Hourly series](public/data/day-trend.csv) · [Stages](public/data/day-stages.csv) · [Probe age](public/data/day-age.csv) · [Metadata and overhead](public/data/day.json) · [SHA-256](public/data/day-SHA256SUMS)

### Early run and independent studies

| Download | Coverage |
| --- | --- |
| [Targets](public/data/targets.csv) · [Windows](public/data/windows.csv) · [Trend](public/data/trend.csv) | Anonymous endpoint aggregates and relative intervals |
| [Histogram and CDF](public/data/histogram.csv) | Counts in 25 ms bins |
| [Reconnects](public/data/reconnect.csv) · [Retest age](public/data/age.csv) | Separate studies with no shared endpoint IDs |
| [Resources](public/data/resources.csv) · [Overhead](public/data/overhead.csv) · [LuCI](public/data/panel.csv) | Sampled resource use and separate UI measurements |
| [Metadata](public/data/metadata.json) · [SHA-256](public/data/SHA256SUMS) | Versions, units, inclusion rules and file integrity |

The aggregates allow the weighted comparisons to be recalculated. Exact pooled quantiles and confidence intervals based on individual observations require the underlying samples. [Data and privacy](development/security.md)

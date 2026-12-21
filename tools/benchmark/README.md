# Day replay data dictionary

Schema 1 joins [target-stages.csv](target-stages.csv) to the [public field day](../../docs/public/data/day.json) by target, uplink group and stage. The snapshot covers 24 targets on three uplinks. Two core upgrades split a nominal day into five stages. The counters span 86,403 seconds. The field revisions predate the current source tree.

Run from the repository root with Python 3.9+ and no network. The Go fixture uses the existing Linux test entry point.

~~~sh
python3 -B tools/benchmark/replay.py --check
python3 -B tools/benchmark/replay.py --group B --stage 2
python3 -B tools/benchmark/replay.py --target T02
python3 -B tools/benchmark/replay.py --candidate simulation.csv
go -C packages/ecmp-optimizer test -run '^TestInventoryReplay$' .
~~~

## Observed counts

Each row is one target in one stage. All counters are additive across disjoint rows. Divide sums after grouping. The two checksums in scope are the table digest in SHA256SUMS and the field snapshot manifest in [day-SHA256SUMS](../../docs/public/data/day-SHA256SUMS).

| Fields | Unit and interpretation |
| --- | --- |
| target, group | Study-specific target and uplink aliases. |
| stage | Join [day-stages.csv](../../docs/public/data/day-stages.csv) for relative start, end, revision and warmup flag. Stages 2 and 4 cover warmup. Use counter snapshots to assign the exact cutover second. |
| issued, empty, inactive | New connections assigned a preferred port, falling back at a vacant cursor, or falling back while inactive. Their sum is demand. Excludes probes, controlled trials and non-initial packets. |
| answered, fallback_answered, timeout, retransmitted | Observed SYN-ACKs, the fallback subset, timeouts and handshakes with a repeated SYN. Retransmissions may overlap timeouts. |
| conflicts, checked, kept | Recorded conflicts, valid independent retests and retests passing the active selection rule. |
| probe_attempts, probe_answered, probe_retransmitted, probe_timeout | Background discovery, random controls and retests. Completions can cross a stage boundary. |
| probe_bytes, probe_nat | Accounted traffic in both directions and separate firewall counter increments. The latter exceed probe attempts by 13 at an upgrade boundary. They provide no extra handshake outcomes. |
| snapshots, available_sum, stock_sum, stock_changes | Status observations, sums of usable and target inventory, and changes in target size within a process. Dividing by snapshots gives a sampled average. |
| maps, live_keys, gap_maps, vacancies | Map observations, populated keys, maps with holes, and total holes from cursor to last live key. |
| head_missing, empty_maps, skew | Absent cursor keys including empty maps, maps with no live keys, and map/status differences in cursor or usable count. Reads are asynchronous. A snapshot gap does not imply a business fallback. |
| preferred_valid, control_valid | Matched preferred RTTs and random controls in closed comparison windows wholly contained in one stage. |

The stage totals cover 27,223 preferred RTTs and 19,620 controls. The daily totals add 543 and 1,439 respectively from 48 crossing windows. The replay distinguishes these as within_stage and daily counts. Only the full-day table supports a per-target latency comparison. See [the field calculator](../research/recalculate.py) for matched-volume weighting and the seven intervals since a qualifying discovery or independent retest. Business traffic can renew eligibility without resetting that interval.

## Simulation contract

Supply the following CSV header and the same 120 keys, per-row demand and snapshot counts. Integer counters must be nonnegative. Include all rows even when filtering the output.

~~~csv
target,group,stage,issued,empty,inactive,conflicts,invalid_issues,probe_attempts,snapshots,stock_sum,available_sum
~~~

Count conflicts and invalid assignments in the simulator, including reuse of a busy, reserved, cooling, expired or unqualified port. The comparator rejects either count above zero and checks coverage, demand and inventory bounds. It reports net fallback savings and probe cost separately. The full-day 99% threshold requires at least 28,870 assignments, or 139 net fewer fallbacks. The threshold uses integer counts before rounding.

The Linux fixture exercises discovery, cooldown, a synthetic burst, pressure-driven growth, replenishment and expiry in one daemon. Its timing and two latency bands are artificial. The aggregate ledger cannot reconstruct packet order, individual assignments or alternative handshake outcomes. Actual RTT and connection success under a changed selection remain unknown. The comparator cannot certify a simulator's underlying event trace.

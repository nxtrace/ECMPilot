#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Replay the public day counters by target and stage. Offline, Python 3.9+."""

import argparse
import csv
import hashlib
import json
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "research"))
from recalculate import DEFAULT, load, require, summarize, total

KEY = ("target", "group", "stage")
COUNTS = ("issued", "empty", "inactive", "answered", "retransmitted", "timeout",
          "conflicts", "checked", "kept")
CANDIDATE = ("issued", "empty", "inactive", "conflicts", "invalid_issues",
             "probe_attempts", "snapshots", "stock_sum", "available_sum")


def read_table(path, candidate=False):
    rows = {}
    with path.open(encoding="ascii", newline="") as stream:
        reader = csv.DictReader(stream)
        if candidate:
            require(tuple(reader.fieldnames or ()) == KEY + CANDIDATE, "candidate columns")
        for raw in reader:
            key = (raw.pop("target"), raw.pop("group"), int(raw.pop("stage")))
            require(key not in rows, "duplicate target and stage")
            require(None not in raw and all(v and v.isdecimal() for v in raw.values()),
                    "expected nonnegative integer counters")
            rows[key] = {k: int(v) for k, v in raw.items()}
    return rows


def attempts(r):
    return r["issued"] + r["empty"] + r["inactive"]


def aggregate(rows):
    first = next(iter(rows))
    result = {k: total(rows, k) for k in first}
    n = attempts(result)
    return dict(result, attempts=n, fallback=n - result["issued"],
                hit_pct=round(100 * result["issued"] / n, 5) if n else None,
                ready_per_snapshot=round(result["available_sum"] / result["snapshots"], 3),
                goal_per_snapshot=round(result["stock_sum"] / result["snapshots"], 3))


def verify(rows, day):
    targets, stages = day["targets"], day["stages"]
    require(set(rows) == {(t["target"], t["group"], s["stage"]) for t in targets for s in stages}
            and len(rows) == 120, "target and stage coverage")
    require([(s["stage"], s["revision"], s["warmup"], s["to_s"]) for s in stages] == [
        (1, 1, 0, 18810), (2, 2, 1, 20374), (3, 2, 0, 49107),
        (4, 3, 1, 49983), (5, 3, 0, 86403)], "revision cutovers")
    for r in rows.values():
        require(attempts(r) == r["answered"] + r["timeout"] and
                r["empty"] + r["inactive"] == r["fallback_answered"], "connection ledger")
        require(r["kept"] <= r["checked"] and r["available_sum"] <= r["stock_sum"]
                and r["empty_maps"] <= r["head_missing"] <= r["maps"] <= r["snapshots"]
                and r["gap_maps"] <= min(r["maps"], r["vacancies"]), "inventory ledger")
    for t in targets:
        pieces = [r for (site, _, _), r in rows.items() if site == t["target"]]
        for k in COUNTS + ("probe_bytes",):
            require(total(pieces, k) == t[k], "target mismatch: " + k)
    for s in stages:
        pieces = [r for (_, _, stage), r in rows.items() if stage == s["stage"]]
        for k in COUNTS + ("preferred_valid", "control_valid"):
            require(total(pieces, k) == s[k], "stage mismatch: " + k)
    actual = aggregate(rows.values())
    expected = dict(attempts=29161, issued=28731, empty=91, inactive=339, conflicts=0,
                    answered=29158, timeout=3, fallback_answered=430, retransmitted=45,
                    probe_attempts=129015, probe_answered=129009, probe_bytes=34830336,
                    probe_nat=129028, snapshots=6936, maps=6888, live_keys=244066,
                    head_missing=171, empty_maps=153, vacancies=2133, skew=117)
    for k, value in expected.items():
        require(actual[k] == value, "reference changed: " + k)
    require(total(targets, "preferred_valid") == actual["preferred_valid"] + 543 == 27766 and
            total(targets, "control_valid") == actual["control_valid"] + 1439 == 21059,
            "cross-stage comparison coverage")
    require([r["preferred_valid"] for r in day["age"]] ==
            [387, 908, 982, 4327, 4263, 3267, 13632], "verification age coverage")
    require(abs(summarize(targets, "mean", "business")["gain_pct"] - 4.00284) < 1e-5,
            "observed quality reference")


def check_candidate(rows, candidate):
    require(rows.keys() == candidate.keys(), "candidate coverage")
    for key, r in candidate.items():
        base = rows[key]
        require(attempts(r) == attempts(base), "candidate changed the demand")
        require(r["conflicts"] == r["invalid_issues"] == 0, "unsafe candidate")
        require(r["snapshots"] == base["snapshots"] and r["available_sum"] <= r["stock_sum"],
                "incomparable inventory")


def compare(rows, candidate):
    before, after = aggregate(rows.values()), aggregate(candidate.values())
    return dict(simulated=after, net_fallbacks_saved=after["issued"] - before["issued"],
                probe_delta=after["probe_attempts"] - before["probe_attempts"],
                meets_99_pct=after["issued"] * 100 >= after["attempts"] * 99,
                actual_handshake_outcomes=None, actual_rtt_ms=None)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="verify the complete baseline only")
    parser.add_argument("--target", help="anonymous target, e.g. T02")
    parser.add_argument("--group", choices=("A", "B", "C"))
    parser.add_argument("--stage", type=int, choices=range(1, 6))
    parser.add_argument("--candidate", type=Path, help="complete simulated counter table")
    args = parser.parse_args()
    options = (args.target, args.group, args.stage)
    if args.check and (any(v is not None for v in options) or args.candidate):
        parser.error("--check requires the full baseline")
    try:
        table = HERE / "target-stages.csv"
        checksum = hashlib.sha256(table.read_bytes()).hexdigest()
        require((HERE / "SHA256SUMS").read_text(encoding="ascii").strip() ==
                checksum + "  " + table.name, "target-stage checksum mismatch")
        rows = read_table(table)
        day = load(DEFAULT, day=True)
        verify(rows, day)
        selected = {key: r for key, r in rows.items()
                    if all(v is None or v == k for v, k in zip(options, key))}
        require(selected, "no matching targets")
        observed = aggregate(selected.values())
        for kind in ("preferred_valid", "control_valid"):
            observed["within_stage_" + kind] = observed.pop(kind)
            if not args.stage:
                sites = {key[0] for key in selected}
                observed["daily_" + kind] = total([t for t in day["targets"] if t["target"] in sites], kind)
        required = (observed["attempts"] * 99 + 99) // 100
        result = dict(schema=1, observed=observed, required_issues_99=required,
                      net_savings_needed=max(0, required - observed["issued"]))
        if args.candidate:
            candidate = read_table(args.candidate, candidate=True)
            # Check all rows even if the requested output is a subset.
            check_candidate(rows, candidate)
            result["comparison"] = compare(selected, {k: candidate[k] for k in selected})
        if args.check:
            require(required == 28870 and result["net_savings_needed"] == 139, "99% threshold")
            print("Verified 120 target-stages, 29161 attempts, 430 fallbacks and 27766 matched RTTs.")
        else:
            print(json.dumps(result, indent=2))
    except (OSError, ValueError, KeyError, TypeError, csv.Error) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()

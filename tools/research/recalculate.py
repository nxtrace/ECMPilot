#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Verify and summarize the public ECMPilot field snapshot. Offline, Python 3.9+."""

import argparse
import csv
import hashlib
import json
import math
from collections import Counter
from pathlib import Path

DEFAULT = Path(__file__).resolve().parent.parent.parent / "docs/public/data"
CSV_FILES = ("targets", "windows", "trend", "histogram", "resources", "age",
             "reconnect", "overhead", "panel")
DAY_FILES = ("targets", "trend", "age", "stages")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def load(folder, day=False):
    names = DAY_FILES if day else CSV_FILES
    prefix = "day-" if day else ""
    metadata = "day.json" if day else "metadata.json"
    expected = {metadata} | {prefix + name + ".csv" for name in names}
    lines = (folder / (prefix + "SHA256SUMS")).read_text(encoding="ascii").splitlines()
    entries = [line.split("  ") for line in lines]
    require(len(entries) == len(expected) and all(len(x) == 2 for x in entries)
            and {name for _, name in entries} == expected, "unexpected checksum manifest")
    for digest, name in entries:
        content = (folder / name).read_bytes()
        require(hashlib.sha256(content).hexdigest() == digest, "checksum mismatch: " + name)
    meta = json.loads((folder / metadata).read_text(encoding="utf-8"))
    dataset = "ecmpilot-field-day" if day else "ecmpilot-field-01"
    require(meta["dataset"] == dataset and meta["schema"] == 1,
            "unsupported snapshot")
    data = {}
    for name in names:
        with (folder / (prefix + name + ".csv")).open(encoding="ascii", newline="") as stream:
            data[name] = []
            for row in csv.DictReader(stream):
                item = {}
                for key, value in row.items():
                    if key in ("target", "group", "mode"):
                        item[key] = value
                    else:
                        item[key] = int(value) if value.isdigit() else float(value)
                        require(math.isfinite(item[key]), "invalid value in " + name)
                data[name].append(item)
    if day:
        verify_day(data, meta)
    else:
        verify(data, meta["field"])
    return data


def total(rows, key):
    return sum(row[key] for row in rows)


def verify_day(data, meta):
    rows, stages = data["targets"], data["stages"]
    totals = meta["totals"]
    require(len(rows) == len({r["target"] for r in rows}) == meta["targets"]
            and Counter(r["group"] for r in rows) == meta["groups"], "target coverage")
    require([r["hour"] for r in data["trend"]] == list(range(1, 25)), "hour coverage")
    require([r["from_min"] for r in data["age"]] == [0, 5, 10, 15, 30, 45, 60], "age bins")
    start = 0
    for r in stages:
        require(r["from_s"] == start < r["to_s"], "stage boundary")
        start = r["to_s"]
    require(start == meta["counter_span_s"], "stage coverage")
    for r in rows + stages:
        require(r["issued"] + r["empty"] + r["inactive"] == r["answered"] + r["timeout"],
                "connection accounting")
    for key in ("issued", "empty", "inactive", "answered", "timeout", "retransmitted",
                "conflicts", "checked", "kept"):
        require(total(rows, key) == totals[key] == total(stages, key), "stage totals: " + key)
    for key in ("issued", "empty", "inactive", "preferred_valid"):
        require(total(data["trend"], key) == totals[key], "hour totals: " + key)
    require(total(data["age"], "attempts") == totals["issued"]
            and total(data["age"], "preferred_valid") == totals["preferred_valid"], "age coverage")
    require(total(rows, "probe_bytes") == meta["resources"]["probe_bytes"], "probe bytes")
    result = summarize(rows, "mean", "business")
    require(result["connections"] == totals["attempts"], "new connection totals")
    for key in ("hit_pct", "preferred_valid", "control_valid", "gain_ms", "gain_pct"):
        require(abs(result[key] - totals[key]) < 0.00001, "headline mismatch: " + key)


def verify(data, meta):
    rows = data["targets"]
    require(len(rows) == len({r["target"] for r in rows}) == meta["targets"]
            and Counter(r["group"] for r in rows) == meta["groups"], "target coverage")
    for r in rows:
        require(r["issued"] + r["empty"] + r["inactive"] ==
                r["answered"] + r["failed"] + r["timeout"] + r["lost"],
                "connection accounting")
        require(r["kept"] <= r["checked"] and r["available"] <= r["stock"],
                "inventory or retest count")
    windows = data["windows"]
    require([[w["from_s"], w["to_s"]] for w in windows] == meta["capture_ranges_s"]
            and sum(w["to_s"] - w["from_s"] for w in windows) == meta["capture_span_s"],
            "capture length")
    for w in windows:
        parts = [s for s in data["trend"] if s["window"] == w["window"]]
        cursor = w["from_s"]
        for s in parts:
            require(cursor == s["from_s"] < s["to_s"], "non-contiguous subwindows")
            cursor = s["to_s"]
        require(cursor == w["to_s"], "capture coverage")
        for field in ("preferred_n", "control_n", "preferred_valid", "control_valid",
                      "ordinary_n", "forward_n"):
            require(total(parts, field) == w[field], "subwindow count: " + field)
    for key in ("preferred", "control"):
        n = total(rows, key + "_valid")
        require(n == total(data["histogram"], key) == total(windows, key + "_valid"),
                "clean RTT count: " + key)
        require(n + total(rows, key + "_retry") == total(rows, key + "_n")
                == total(windows, key + "_n"), "captured count: " + key)
    overhead = data["overhead"][0]
    require(total(rows, "ordinary_n") == total(windows, "ordinary_n")
            and total(windows, "forward_n") == overhead["matched_syn"]
            and total(rows, "probes") == overhead["accounted"]
            and total(data["resources"], "samples") == overhead["samples"],
            "cross-table coverage")


def reduction(row, measure):
    control = row["control_" + measure + "_ms"]
    diff = control - row["preferred_" + measure + "_ms"]
    return diff, 100 * diff / control


def summarize(rows, measure, weight):
    pairs = [r for r in rows if r["control_valid"] and r["preferred_valid"]]
    require(pairs, "no matched targets in this selection")
    weights = [r["preferred_valid"] if weight == "business" else 1 for r in pairs]
    gains = [reduction(r, measure) for r in pairs]

    def average(index):
        return math.fsum(w * g[index] for w, g in zip(weights, gains)) / sum(weights)

    counts = {key: total(rows, key) for key in (
        "issued", "empty", "inactive", "conflicts", "checked", "kept", "answered",
        "retransmitted", "failed", "timeout", "lost", "available", "stock", "ordinary_n",
        "preferred_n", "preferred_retry", "preferred_valid", "control_n", "control_retry",
        "control_valid", "preferred_raw", "preferred_slow", "preferred_retransmitted")
        if key in rows[0]}
    n = counts["issued"] + counts["empty"] + counts["inactive"]
    return {
        "targets": len(pairs), "connections": n, **counts,
        "hit_pct": 100 * counts["issued"] / n if n else None,
        "retention_pct": 100 * counts["kept"] / counts["checked"] if counts["checked"] else None,
        "measure": measure, "weight": weight, "gain_ms": average(0), "gain_pct": average(1),
        "mean_or_median_at_least_2pct": sum(
            max(reduction(r, m)[1] for m in ("mean", "median")) >= 2 for r in pairs),
        "p95_worse_ms": {r["target"]: round(-reduction(r, "p95")[0], 3)
                         for r in pairs if reduction(r, "p95")[0] < 0}
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--data", type=Path, default=DEFAULT)
    parser.add_argument("--day", action="store_true", help="use the 24-hour study")
    parser.add_argument("--group", choices=("A", "B", "C"))
    parser.add_argument("--target", help="anonymous ID, e.g. T02")
    parser.add_argument("--measure", choices=("mean", "median", "p95", "jitter"), default="mean")
    parser.add_argument("--weight", choices=("business", "equal"), default="business")
    args = parser.parse_args()
    if args.measure == "jitter" and not args.day:
        parser.error("jitter requires --day")
    try:
        data = load(args.data, args.day)
        selected = [r for r in data["targets"] if
                    (not args.group or args.group == r["group"]) and
                    (not args.target or args.target == r["target"])]
        report = summarize(selected, args.measure, args.weight)
    except (OSError, ValueError, KeyError, IndexError, ZeroDivisionError) as exc:
        parser.error(str(exc))
    if args.day and not (args.group or args.target):
        steady = [r for r in data["stages"] if not r["warmup"]]
        n = sum(total(steady, key) for key in ("issued", "empty", "inactive"))
        report["excluding_warmup_hit_pct"] = 100 * total(steady, "issued") / n
        report["positive_hours"] = sum(r["gain_pct"] > 0 for r in data["trend"])
        report["jitter_change_ms"] = -summarize(selected, "jitter", args.weight)["gain_ms"]
    elif not (args.group or args.target):
        other = data["reconnect"]
        ages = data["age"]
        report["separate_studies"] = {
            "same_band": total(other, "fast_again") + total(other, "slow_again"),
            "repeats": total(other, "fast_n") + total(other, "slow_n"),
            "age_complete_pairs": total(ages, "valid_pairs"),
            "age_graded": total(ages, "graded"),
            "age_kept": total(ages, "kept"),
        }
    report = {k: round(v, 8) if isinstance(v, float) else v for k, v in report.items()}
    print(json.dumps(report, indent=2, allow_nan=False))


if __name__ == "__main__":
    main()

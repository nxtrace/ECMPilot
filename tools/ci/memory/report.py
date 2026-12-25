# SPDX-License-Identifier: GPL-3.0-only
"""Check the guest receipts and distinguish measured values from configured limits."""
import json
from pathlib import Path


def require(ok, what):
    if not ok:
        raise ValueError(what)


def thresholds(total):
    for low, high, warn in [(192, 256, 64), (256, 384, 96), (384, 512, 128), (512, 768, 192)]:
        if low * 1024 < total <= high * 1024:
            return warn * 1024, warn * 512
    return 256 * 1024, 128 * 1024


def connection(line):
    fields = line.split()
    require(len(fields) == 5 and fields[0] == "OK", "Missing TCP echo")
    return fields[1], fields[2], int(fields[3]), int(fields[4])


def port(peer):
    host, number = peer.split(":")
    n = int(number)
    require(host == "198.51.100.1" and 1024 <= n < 65530 and not 6880 <= n <= 6999,
            "Unexpected uplink or excluded translated port")
    return n


def connections(out, report):
    receipts = {}
    for line in (out / "server.log").read_text().splitlines():
        if line.startswith("ACCEPT "):
            _, number, remote, _ = line.split()
            receipts[int(number)] = remote

    def checked(line):
        local, remote, number, counter = connection(line)
        require(receipts.get(number) == remote, "Server and client disagree about NAT mapping")
        return local, port(remote), number, counter

    counts = {}
    for name in ("before", "after", "finish", "stopped"):
        counts[name] = list(map(int, (out / (name + "-counts.txt")).read_text().split()))
        require(len(counts[name]) == 2, "Missing heartbeat sample")
    for i, kind in enumerate(("ordinary", "preferred")):
        rows = [checked(line) for line in (out / (kind + ".log")).read_text().splitlines()]
        require(rows and counts["before"][i] > 0 and counts["after"][i] > counts["before"][i],
                f"No {kind} heartbeat progress")
        require(all(row[:3] == rows[0][:3] and row[3] == n for n, row in enumerate(rows, 1)),
                f"Interrupted {kind} flow")
        require((rows[0][1] >= 61000) == (kind == "preferred"), f"Wrong {kind} port range")
        report[kind + "_flow"] = {"port": rows[0][1], "heartbeats": len(rows),
                                  "server_id": rows[0][2], "before": counts["before"][i],
                                  "after": counts["after"][i]}
    for label in ("before", "after"):
        _, peer, _, _ = connection((out / f"alternate-{label}.txt").read_text())
        require(peer == "198.51.100.5:32503", "Unrelated uplink was modified")
    report["other_uplink_unchanged"] = True
    if report["upgrade"]:
        require(checked((out / "cold.txt").read_text())[1] < 61000, "No ordinary cold-start fallback")
        rows = [checked(line) for line in (out / "burst.log").read_text().splitlines()]
        ports = [r[1] for r in rows]
        picked = [p for p in ports if p >= 61000]
        require(len(set(ports)) == len(ports) == 72 and 0 < len(picked) < len(ports), "Burst not exercised")
        require(report["preferred_flow"]["port"] not in ports, "Existing port reused")
        report["burst"] = {"connected": len(ports), "preferred": len(picked),
                           "empty": len(ports) - len(picked), "slow_band": sum(p % 2 for p in picked)}
    else:
        cold = checked((out / "paused-connection.txt").read_text())[1]
        warm = checked((out / "recovered-connection.txt").read_text())[1]
        require(cold < 61000 <= warm, "Wrong NAT pool during pause or recovery")
        report["during_pause_port"] = cold
        report["after_recovery_port"] = warm


def pressure(read, rows, report):
    slow, stopped, ordinary = (read(label) for label in ("slow", "paused", "ordinary"))
    released, resumed, ready = (read(label) for label in ("released", "resumed", "full_recovery"))
    warn, stop = report["warn_kib"], report["stop_kib"]
    require(slow["system"]["Pressure"] == "memory" and not slow["guard"] and slow["probe_limit"] == 2
            and stop <= slow["system"]["AvailableKiB"] < warn, "Memory warning did not reduce the rate")
    notices = [r for r in rows if r["updated"] <= slow["updated"]][-3:]
    require(len(notices) == 3 and all(r["system"]["Pressure"] == "memory" and not r["guard"]
                                       for r in notices), "Missing three consecutive warnings")
    require(stopped["guard"] == "memory" and stopped["probe_limit"] == 0
            and stopped["system"]["AvailableKiB"] < stop, "Missing hard memory guard")
    require(ordinary["targets"]["first"]["fallback_inactive"] ==
            stopped["targets"]["first"]["fallback_inactive"] + 1, "Missing ordinary fallback counter")
    require(released["guard"] == "memory" and not released["system"]["Pressure"] and
            released["system"]["AvailableKiB"] >= warn, "Load was not released under the guard")
    pause = [r for r in rows if stopped["updated"] <= r["updated"] < resumed["updated"]]
    require(pause and all(r["probe_limit"] == 0 and r["probe_starts"] == stopped["probe_starts"]
                          for r in pause), "Probe started while paused")
    recovery = resumed["updated"] - released["updated"]
    maintenance = ready["updated"] - resumed["updated"]
    # Sample timestamps have whole-second resolution.
    require(recovery >= 299 and resumed["probe_limit"] == 2 and not resumed["guard"], "Early resume")
    require(maintenance >= 299 and ready["probe_limit"] == 4 and not ready["guard"], "Early return to four")
    report["memory_pressure"] = {
        "warning_available_kib": slow["system"]["AvailableKiB"],
        "paused_available_kib": stopped["system"]["AvailableKiB"],
        "released_available_kib": released["system"]["AvailableKiB"],
        "paused_probe_starts": 0, "recovery_to_two_s": recovery, "two_to_four_s": maintenance,
    }


def summarize(out, report):
    def read(name):
        return json.loads((out / (name + ".json")).read_text())

    require((out / "exit.txt").read_text().strip() == "0", "Guest failed, see guest.log and serial.log")
    require(not (out / "oom.log").read_text().strip(), "Kernel OOM in guest")
    report["accelerator"] = next(item.split("=")[1] for item in read("qemu") if "accel=" in item)
    version = (Path(__file__).resolve().parents[3] / "VERSION").read_text().strip() + "-r1"
    board = (out / "system.txt").read_text().split()
    require(board == [report["distribution"], report["version"], "x86/64", report["arch"], report["kernel"]],
            "Wrong firmware identity")
    stages = ["new", "old"] if report["rollback"] else ["new", "final"]
    if report["upgrade"]:
        stages.insert(0, "old")
    for tag in stages:
        versions = dict(line.split() for line in (out / f"{tag}-versions.txt").read_text().splitlines())
        core = "1.0.0-r1" if tag == "old" else version
        old_panel_update = tag == "old" and report["upgrade"] and report["version"].startswith("25.")
        panel = "1.0.0-r2" if old_panel_update else core
        require(versions == {"ecmp-optimizer": core, "luci-app-ecmp-optimizer": panel},
                f"{tag} package versions {versions}")
        snap, state = read(tag + "-snapshot"), read(tag + "-status")
        require(snap.get("compatible") and snap["core"] == core and snap["features"]["manage"]
                and snap["features"]["commands"] and snap["status"]["state"] == "running", "LuCI snapshot failed")
        require(state["state"] == "running" and snap["revision"] == state["config_hash"], "Core API mismatch")
        settings = snap["config"]
        if tag == "old":
            # The old API omits the optional anchor and performance settings.
            # Expect the exact opt-in defaults, preserving every other value.
            settings["main"] = {"anchor_limit": 256, "anchor_wan_limit": 128,
                                "high_performance": False, **settings["main"]}
            defaults = {"anchor_enabled": False, "anchor_mode": "idle", "anchor": "",
                        "anchor_key": "", "anchor_check": ""}
            settings["targets"] = [{**defaults, **t} for t in settings["targets"]]
        require(len(settings["targets"]) == 2 and json.dumps(settings, sort_keys=True) ==
                json.dumps(read("new-snapshot")["config"], sort_keys=True), "Unexpected LuCI settings change")
        require(all("anchor" not in t for t in state["targets"].values()), "Anchor active without opt-in")
        for suffix in ("keys", "config"):
            require((out / f"{tag}-{suffix}.txt").read_bytes() == (out / f"new-{suffix}.txt").read_bytes(),
                    f"{suffix} changed")
        report[tag + "_packages"] = versions

    if report["rollback"]:
        require(not (out / "removed-versions.txt").read_text().strip(), "Packages still installed")
        keys = (out / "base-keys.txt").read_bytes()
        require(keys and all((out / f"{stage}-keys.txt").read_bytes() == keys
                             for stage in ("new", "old", "removed")), "System trust changed")
        require("table ip ecmp_optimizer" in (out / "stopped-nft.txt").read_text(), "Early withdrawal")
        require("table ip ecmp_optimizer" not in (out / "removed-nft.txt").read_text(), "Residual table")
        report.update(settings_preserved=True, luci_rpc=True, system_trust_unchanged=True, removed=True)
        return

    start, active, final = read("new_start"), read("both_ready"), read("final-status")
    samples = [json.loads(line) for line in (out / "samples.jsonl").read_text().splitlines()]
    frames = [s for s in samples if s["status"]["started"] == start["started"]]
    rows = [s["status"] for s in frames]
    require(start["started"] == final["started"] and len({s["pid"] for s in frames}) == 1,
            "Unexpected service restart")
    require(start["probe_limit"] == 8 and start["probe_spacing_ms"] == 126, "Missing warm-up boost")
    require(active["probe_limit"] == 4 and active["probe_spacing_ms"] == 252 and not active["guard"],
            "Did not return to maintenance")
    require(all(t["state"] == "live" and t["available"] and t["stats"]["explore"]["Connected"] >= 96
                for t in active["targets"].values()), "Missing initial inventory")
    require(final["peak_inflight"] <= 8 and not any(t["conflicts"] for t in final["targets"].values()),
            "Concurrency or port conflict")
    require(not any(r["history_error"] for r in rows), "History write error")
    system = start["system"]
    total = system["MemTotalKiB"]
    warn, stop = thresholds(total)
    require(192 * 1024 < total <= report["nominal_mib"] * 1024, "Missing or invalid MemTotal")
    require(all(r["system"]["MemTotalKiB"] == total and r["system"]["MemoryWarnKiB"] == warn
                and r["system"]["MemoryStopKiB"] == stop for r in rows), "Incorrect memory thresholds")
    for label in ("new", "final"):
        policy = read(label + "-snapshot")["policy"]
        rates = dict(policy["probe"])
        require(dict(policy["limits"])["可用内存"] == f"{warn // 1024} / {stop // 1024} MiB",
                "LuCI memory limits differ from the service")
        require(rates["预热每秒"] == "8 次" and rates["常规每秒"] == "4 次",
                "LuCI probe limits differ from the service")
    report["luci_policy"] = {"probe": rates, "memory": dict(policy["limits"])["可用内存"]}
    speeds = [(b["probe_starts"] - a["probe_starts"]) / (b["updated"] - a["updated"])
              for a, b in zip(rows, rows[1:]) if b["updated"] - a["updated"] >= 4 and
              a["probe_limit"] == b["probe_limit"] == 8]
    first = next(r for r in rows if any(t["available"] for t in r["targets"].values()))
    report.update(
        total_kib=total, warn_kib=warn, stop_kib=stop, available_start_kib=system["AvailableKiB"],
        lowest_available_kib=min(s["available_kib"] for s in frames),
        peak_sampled_process_rss_kib=max(s["rss_kib"] for s in frames),
        process_hwm_kib=max(r["system"]["PeakKiB"] for r in rows),
        peak_service_rss_kib=max(r["system"]["ServiceRSSKiB"] for r in rows),
        peak_sampled_service_cpu_pct=max(r["system"]["ServiceCPU"] for r in rows),
        first_observed_probe_s=read("first_probe")["updated"] - start["started"],
        first_available_s=first["updated"] - start["started"],
        all_available_s=active["updated"] - start["started"],
        peak_sampled_starts_per_s=max(speeds, default=0), peak_inflight=final["peak_inflight"],
        observed_limits=sorted({r["probe_limit"] for r in rows}), luci_rpc=True, settings_preserved=True,
    )
    require(report["peak_sampled_process_rss_kib"] > 0, "No process RSS measurement")
    if report["upgrade"]:
        require(start["started"] > read("old_start")["started"] and report["first_observed_probe_s"] >= 125,
                "Missing restart fence")
    else:
        pressure(read, rows, report)
    connections(out, report)
    target = final["targets"]["first"]
    if report["upgrade"]:
        require(target["issued"] == report["burst"]["preferred"] and
                target["fallback_empty"] == report["burst"]["empty"] and target["fallback_inactive"] == 1,
                "Server receipts disagree with allocation counters")
    else:
        require(target["issued"] == 2 and target["fallback_inactive"] == 2, "Incorrect memory test counters")
    history = read("history")
    require(history.get("rows") and not history.get("error"), "Missing LuCI resource history")
    archive_bytes = sum(int(line.split()[0]) for line in (out / "archives.txt").read_text().splitlines())
    require(archive_bytes > 0, "Nothing persisted on stop")
    report["history"] = {
        "resource_rows": len(history["rows"]), "archive_bytes": archive_bytes,
        "volatile_kib": int((out / "volatile.txt").read_text().split()[0]),
        "persisted_kib": int((out / "persisted.txt").read_text().split()[0]),
        "accounted_bytes": {name: part["used"] for name, part in final["storage"].items()},
    }

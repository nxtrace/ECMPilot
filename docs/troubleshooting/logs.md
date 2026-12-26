# Missing history or stale status

Check time and storage first. Process counters and charts may cover different periods.

## Check locally

```sh
date
df -h / /tmp
logread -e ecmp-optimizer
ubus call service list '{"name":"ecmp-optimizer","verbose":true}'
ubus call ecmp-optimizer status
```

1. Check `updated`, `started` and `history_error` locally. A process restart resets cumulative counters. A missing object during startup differs from a stale process snapshot.
2. Check that the selected interval has closed, the target identity is unchanged and the clock is correct. The open hour may still be in RAM. Review [retention](../advanced/storage.md) for each record type.
3. A full overlay can stop new writes. Keep at least 16 MiB free beyond expected history. Avoid deleting evidence or restarting the router to force a refresh.

## Core stays offline

Check `instances.optimizer` in the service list. Starting in v1.5.1, with `respawn 120 10 0`, an enabled core keeps retrying after an unexpected exit. It waits 10 seconds the first time. Consecutive runs shorter than 120 seconds increase the wait to 20, 40, 80, 160 and then 300 seconds. A run of at least 120 seconds resets the next wait to 10 seconds. Stopping the service cancels a pending retry.

During the first 10 seconds procd may show `running: false`. During the extra wait it tracks the launcher and can show `running: true` while the status service still reports `offline`. Confirm recovery with `ubus call ecmp-optimizer status`. Look for `running` and an advancing `updated` timestamp. Preferred ports may need to warm up again.

Check `/var/run/ecmp-optimizer/last_error` for the most recent core error and `last_start_error` in the same directory for earlier startup failures such as lock contention. Each root-only file holds one timestamped message up to 2 KiB. They survive a service restart, disappear on reboot and can contain private details. Compare timestamps and share only the error category.

Versions 1.0.0 through 1.5.0 use `respawn 3600 10 3`. A single run must reach 3600 seconds to reset the counter. A `crash loop` entry for `ecmp-optimizer::optimizer` can outlive a restart. Check that it follows the latest start, `running` is still `false` and `respawn` is absent. Save the preceding error locally. After correcting the cause, run `/etc/init.d/ecmp-optimizer restart` to restart the enabled service.

## Recover and verify

After freeing space, check the next completed period for new records. Mark gaps as missing. Review [security and privacy](../development/security.md) before sharing.

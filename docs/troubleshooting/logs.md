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

Check `instances.optimizer` in the service list. When `running` is `false` and `respawn` is present, the core may be waiting for a retry. The separate `status` process can return `offline` during this wait.

With `respawn 3600 20 10`, procd waits 20 seconds before each retry and allows 10 retries. A run lasting at least 3600 seconds resets the count on exit. Versions 1.2.1 through 1.5.0 use a 10-second delay and 3 retries.

A `crash loop` entry for `ecmp-optimizer::optimizer` records when procd stopped retrying. Older entries can survive a service restart. Confirm that the entry is newer than the last service start, `running` is still `false` and `respawn` is absent.

Save the preceding error from that incident locally. Once the cause is resolved, restart the enabled service with `/etc/init.d/ecmp-optimizer restart`. Confirm that `ubus call ecmp-optimizer status` returns `running` and `updated` advances.

## Recover and verify

After freeing space, check the next completed period for new records. Mark gaps as missing. Review [security and privacy](../development/security.md) before sharing.

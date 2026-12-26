# Disable, withdraw and uninstall

## Disable one target

Leave the service and other targets in place. Turn the target off, review the diff and apply. Observation still probes and isolates ordinary ports. Use the full procedure below only when all targets on this router can be retired.

## Back up and stop

Turn off automatic updates and let any installation finish. Back up the configuration, history and signed packages. Keep an independent management connection and record current and boot-time service states. For a [version rollback](upgrade.md), leave the plugin table in place.

## Restore ordinary NAT and uninstall

In the [verified router installer](../install.md), choose **Uninstall** and review the scope. It stops the service, withdraws the plugin rules and removes the packages, retaining settings and history. Skip the manual removal commands below once it succeeds.

Wait for the service to stop before withdrawing its table.

```sh
(
  set -e
  /etc/init.d/ecmp-optimizer stop
  /etc/init.d/ecmp-optimizer disable
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    pidof ecmp-optimizer >/dev/null || break
    sleep 1
  done
  if pidof ecmp-optimizer >/dev/null; then exit 1; fi
  if nft list table ip ecmp_optimizer >/dev/null 2>&1; then
    /etc/init.d/ecmp-optimizer withdraw
  fi
)
```

Allow about 15 seconds. If the block fails or the process is still running, stop here and check the logs.

Stopping alone retains the ordinary-port isolation for matching destinations. Withdrawal removes the plugin table after the core has stopped. To uninstall, remove the panel first, then the core. Skip the panel command on standalone systems.

| System | Panel | Core |
| --- | --- | --- |
| 25.12 / SNAPSHOT (apk) | `apk del luci-app-ecmp-optimizer` | `apk del ecmp-optimizer` |
| 24.10 / SNAPSHOT (opkg) | `opkg remove luci-app-ecmp-optimizer` | `opkg remove ecmp-optimizer` |

Use `nft list table ip ecmp_optimizer` to confirm the table is gone, then check ordinary connections. Modified configuration and history can remain after removal. No Conntrack flush, WAN redial or router reboot is needed.

## Restore service

[Verify and reinstall](../install.md), then compare the preview with your backup. Confirm each exit and address still applies before enabling it.

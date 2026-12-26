# Settings and recovery

[简体中文](../zh/luci/settings.md) · [Service options](../reference/global.md) · [Upgrade or roll back](../start/upgrade.md)

Open **Settings**. General options and excluded preferred ports go into a draft. Restart and Clear history are immediate maintenance actions. For a change affecting one service, check the target's own settings before changing the entire core.

![Example settings with two pending changes and a default pool floor of 32](../assets/guide/en/settings.png)

## Six sections

| Section | What to check |
| --- | --- |
| General | A new installation starts disabled. The default pool floor is 32, with 64 and 128 available. DNS checks default to 30 minutes, with 15 or 60 minutes available. [High performance](../reference/global.md#high-performance) is off by default. Enabling it allows up to 8 routine starts per second and 8 in flight |
| Probes | Current rate, start interval, concurrency and sampling rules. DNS checks run independently of the TCP refill schedule |
| Ports | Exclude conflicting mappings from 61000–65535. Configure ordinary exclusions [per target](manage.md) |
| Protection | Check pressure and [thresholds](monitoring.md). Protection parameters are read-only |
| Storage | Review space and [retention](history.md) for system and traffic records, and for port history |
| Maintenance | Check the core and API versions, preview a saved configuration or perform service actions |

**Expert** adds details such as probe starts, peak concurrency, the RTT sample window and CPU use by the core and helpers. Changing the display mode leaves probing and forwarding unchanged.

## Apply a change

1. The pool floor applies per target. All targets set to Inherit follow the global floor. If only one service runs low, check its [stock needs](../evaluation/calculators.md#inventory) first.
2. Enter global exclusions as comma-separated ports or ranges, for example `62000-62009,64500`. Keep at least 96 preferred ports and enough to cover the largest configured floor. Ordinary exclusions must be sorted and non-overlapping within 1024–60999. Leave at least one ordinary port and allow enough for concurrent flows.
3. **Reset group** in the new UI restores only that section. The bottom **Reset** in either view discards all unapplied changes. **Save** keeps a draft in the current tab. Choose **Save & apply**, check every affected target and global option, then select **Apply**.
4. In **Monitor → Health**, confirm service state and configuration. Verify with a fresh connection. Resolve stale status, read-only access, a mismatched version or pending changes first. Preserve edits made by other administrators.

## Restore an earlier configuration

Resolve the current draft first. In **Maintenance → Saved versions**, choose a version by time and target count. **Restore** opens a preview. Check the WAN device, server address and port before confirming. After canceling, reset the draft to discard it.

The management interface retains up to ten earlier versions. Back up separately before editing UCI by hand. On an apply failure, distinguish a confirmed return to the previous configuration from a request to verify configuration and service state. In the latter case, check the running core and target connectivity before submitting again. A configuration rollback leaves installed packages unchanged and cannot recover deleted history.

## Pause, disable or maintain

- To pause preferred assignments for one service, switch it to Observe. Probes and ordinary port isolation continue.
- To restore the target's original NAT, disable the target and apply while the core is running. Verify a new connection before stopping the core. Stopping the core alone retains fallback isolation. For a stopped core see [Remove and withdraw](../start/uninstall.md).
- **Restart** affects the entire service. Record the current counters first. Matching new flows use ordinary ports during warm-up.
- **Clear history** permanently deletes system, traffic and port history. Save necessary records first. Restoring configuration cannot undo this action.

Enabling the service and starting it at boot are separate settings. See [Installation](../install.md).

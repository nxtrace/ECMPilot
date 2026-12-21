# Manage targets

[简体中文](../zh/luci/manage.md) · [Overview](overview.md) · [Target options](../reference/target.md)

In **Targets**, match each service by outbound device, server IPv4 address and TCP port. Check which WAN carries the traffic first. ECMPilot follows the existing route.

![Synthetic targets grouped by WAN, showing endpoint, DNS policy, selection and stock floor](../assets/guide/en/manage.png)

## Add one service

For the first target, use [Guided setup](../start/first-target.md#guided-setup). Follow the steps below for **Advanced** or a router that already has targets.

1. Select the WAN and click **Add**. Give the target a recognizable name. Enter the remote TCP listener port, initially 443. A proxy client's local port will not match that remote service.
2. For a numeric endpoint choose **Fixed IP** before entering the address. For a domain, enter only the hostname, select **Resolve** and review the answers. **Notify** is a suitable starting policy.
3. Change the preselected **Live** mode to **Observe**. Keep selection on Auto and inherit the global pool floor. Observe sends probes and confines matching new connections to the ordinary port range.
4. Select **Save**. For a first setup, enable the core in [Settings](settings.md). Choose **Save & apply**, review the IP, port, WAN and mode for each change, then select **Apply**.
5. Check status and probe samples in [Overview](overview.md). After verifying suitability, change this target to Live and apply the same way. Open a new TCP connection to [verify assignments](../start/verify.md).

Replace the example addresses before applying. LuCI rejects documentation ranges, private addresses and Fake IPs. Two logical interfaces sharing an outbound device cannot use the same server address and port twice.

## Handle address changes

**DNS checks** shows the latest results and times. Open **View** to check the current IP before resolving again. For multiple answers, select the IP the client actually uses.

![Example DNS check with a changed address for the first domain and seven matching results](../assets/guide/en/dns.png)

| DNS policy | What happens when the answer changes |
| --- | --- |
| Fixed IP | The address stays pinned until edited |
| Notify | Reports the change. Check routing for the new address before adding it to the draft |
| Auto-update | Two checks at least one full interval apart must return the same single eligible address. Failures, conflicts and multiple answers leave the current address in place |

Before enabling Auto-update, make sure any external routing rules can follow the change. Updating ECMPilot alone can leave client traffic on a different path. See [Dynamic addresses](../practice/dynamic-ip.md).

## Import and undo changes

Choose a default WAN and enter one `host:port`, `host:port@fixed-IP` or `IPv4:port` per line. An omitted port defaults to 443. Classic uses **Preview**. The new UI validates each line as you type. All rows must pass before **Add to draft**. Imported targets start in Live mode. For a first trial, select just the imported rows, use **Bulk actions** to switch them to Observe and check the target count before applying.

- **Save** keeps a draft in this tab. Closing it can discard the draft. If the configuration changes elsewhere, note your intended changes, reset and edit against the latest version.
- **Reset** discards all unapplied changes across targets and global settings. It cannot undo immediate actions such as retests or relearning.
- **Disabled** keeps the saved target. Applying it while the core runs removes isolation for that target and returns new connections to ordinary NAT. Delete also removes the configuration. Existing flows keep their mappings.
- **Export** downloads statistics. For configuration recovery, use [Saved versions](settings.md).

[Behind CGNAT?](../guide/cgnat.md) Check TCP mapping before opting in. Experimental anchoring is off by default.

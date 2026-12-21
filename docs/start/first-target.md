# Set up your first target

After the [pre-installation checks](preflight.md), choose one WAN and one service that permits periodic TCP probes. OpenWrt must control the outgoing TCP source port. Only the remote service needs a public IPv4 address.

## Guided setup

After a fresh v1.2.0 installation, open **Services → ECMPilot** with write access. The wizard opens with the default settings. **Skip** leaves the service and configuration untouched. Select **Guided setup** to reopen it while the target list is empty.

![First setup with the public address, remote TCP port and WAN fields](../assets/guide/en/first-setup.png)

1. Enter the remote public IPv4 address and actual TCP listener port. Choose the active WAN that already carries the service. For a domain, select **Resolve** and check the IPv4 address. Subsequent address changes trigger notifications only.
2. Select **Next**. Check the device, WAN IPv4, forwarding rules and reserved ports. The wizard does not scan other services for conflicts. Confirm permission to probe and select **Review changes**.
3. **Start observation** enables the service, sends probes and changes source NAT for matching new connections. They use ordinary ports. Zero ready ports is normal. Check again if the WAN goes down or its address changes after preview.
4. Check exploration, retests and cooldown. When ready, choose **Switch to live**, review the changes and select **Enable selection**. Wait for ready ports, open a separate TCP connection and check assignment and fallback counters.

Last probe gain compares retests with controls from the same round. Traffic gain uses only paired intervals on the same WAN and target after the switch. With insufficient samples, [check fresh connections](verify.md).

## Manual setup

Use the steps below for **Advanced** or an older panel. The remaining screenshots show [LuCI 1.0.0-r2](../download.md#panel-update).

### Open the target list

Go to **Services → ECMPilot → Targets (目标管理)**. Select **Add (新增)**.

![Empty target list with Add and First target actions](../assets/guide/en/empty.png)

A fresh install should have no targets. If the menu is missing, [check the LuCI package](../troubleshooting/install.md). On an existing installation, check the target list and pending edits before changing anything.

### Enter the remote service

Set a short display name. Select the WAN that already carries the traffic. For a fixed address, leave the domain empty. Select **Observe** explicitly. The editor can initially show **Live**.

![Add target with WAN A, remote TCP port 443, Fixed IP and Observe](../assets/guide/en/first-target.png)

| Field | Example | Check |
| --- | --- | --- |
| WAN | WAN A · `example-a` | Match the actual L3 device, including on a multi-WAN router. |
| Remote IPv4 | `198.51.100.11` | Replace the reserved example. LuCI requires an acceptable public address. |
| Remote TCP port | `443` | The gateway's listener, even if the local proxy listens on `1080`. |
| DNS policy | Fixed IP | Keep this address until manually changed. |
| Mode | Observe | Explore without assigning preferred ports. |
| Selection | Auto | Detect clear bands or fall back to percentile selection. |
| Pool floor | Inherit | Start with the service floor of 32. |

Press **Save (保存)** in the editor. The draft should contain one new enabled target. The target and the service have separate enable flags. Resolve invalid addresses, duplicate endpoints or missing devices in [Target options](../reference/target.md).

### Enable the service

Open **Settings (全局设置) → General**. Set **Core service** to **Enabled**. Leave the pool floor at 32 and the DNS interval at 30 minutes. That interval applies only to DNS checks.

![Enabled service and default pool floor of 32 with two pending changes](../assets/guide/en/settings.png)

**Observe still sends probes and changes NAT for matching connections.** It keeps ordinary source ports separate from the preferred range. Check [port exclusions](../advanced/isolation.md) before applying.

### Review and apply

Select **Save & apply (保存应用)**. Expect the service to change from disabled to enabled and the new target to appear with **Observe** selected. Check the resolved address, TCP port, actual egress device and all other changes. Select **Apply (确认应用)** only when they match your plan.

![Review changes showing the enabled service and one target in Observe mode](../assets/guide/en/preview.png)

A simple save preserves a draft. It does not apply the configuration. If the revision changed in another tab or there are pending UCI edits, [reconcile the draft](../luci/manage.md) first.

### Wait for eligible ports

Open **Overview (运行概览)** and select the target. With standard selection, the first round explores 96 ports. A measured port needs to clear Conntrack and cool down for 125 seconds. A continuous latency distribution also requires an independent retest and another cooldown. Starting several targets together can increase the wait.

![Example during cooldown with no settled history yet](../assets/guide/en/cooldown.png)

Check that valid exploration samples increase. Under **Observe**, the ready counter can stay at `0/32` or the overview can show a dash. Check cooling, eligible spares and completed retests. If there is no activity, [check probes](../troubleshooting/probe.md). If ports never qualify, [inspect the pool](../troubleshooting/inventory.md).

![Probe gains present in Observe mode while business gains and allocations are still empty](../assets/guide/en/observe.png)

The example has 1,536 retests and a 9.89% probe gain. It has no preferred business sample.

### Allow preferred allocations

Edit just this target, change **Mode** from **Observe** to **Live (优选)**, save and review the diff again. Confirm that only the intended mode changes, then apply.

![Existing target changed to Live, retaining its WAN, port and strategy](../assets/guide/en/preferred.png)

Wait for the status to become live and for ready ports to appear. A warming target uses ordinary ports until ready. Keep existing sessions open. [Create a new connection and verify it](verify.md).

Start with standard selection when the public IP and port stay stable across reconnects. If they change, see [CGNAT options](../guide/cgnat.md). In v1.1.0 or later, try experimental anchoring on one target. It is off by default. Compare actual TCP handshakes before and after the change.

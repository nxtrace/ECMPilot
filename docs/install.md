# Install ECMPilot

[中文](zh/install.md) · [Compatibility](compatibility.md) · [Configuration](configuration.md)

Complete the [pre-installation checklist](start/preflight.md). Match `DISTRIB_ARCH` in `/etc/openwrt_release` to the [signed v1.1.0 kit](download.md). Both packages are `1.1.0-r1`. New installations start disabled with no targets. ARM64 support is experimental and limited to QEMU validation.

Check the [memory tiers](compatibility.md#memory-tiers). Start with one target at 256 MiB, a few at 384 MiB. We recommend 512 MiB or more. At 1 GiB there is more room for other services. For an existing installation, follow [upgrade and rollback](start/upgrade.md).

Behind upstream NAT, [check TCP mappings](guide/cgnat.md#tcp-check) first. A stable mapping needs only the router kit. For frequent changes, assess a [separate Linux anchor](guide/anchor-server.md). Kits through v1.0.1 lack anchoring.

## Install dependencies

Keep an independent management connection and back up any existing `/etc/config/ecmp_optimizer`. On stock images, use the signed feeds for your firmware to install missing packages. The dashboard also requires LuCI.

| System | Prerequisites |
| --- | --- |
| 25.12 | `apk update && apk add conntrack` |
| 24.10 | `opkg update && opkg install conntrack ucode-mod-uloop` |

On custom builds, also check fw4, nftables NAT, Conntrack and matching kernel modules. Stop if a dependency or signature check fails. [Troubleshoot installation](troubleshooting/install.md)

## Verify and install the kit

Download `ECMPilot-v1.1.0-<arch>.tar.gz`, `ecmpilot.pub`, `SHA256SUMS` and `SHA256SUMS.sig` from the same [v1.1.0 release](download.md). Copy these four files to a new directory under `/tmp`. Authenticate the release page and compare the SHA-256 of `ecmpilot.pub` with the fingerprint in its release notes. A key downloaded alongside the archive does not independently establish who published it.

```sh
sha256sum ecmpilot.pub
```

Continue after the fingerprint matches. Run in that directory.

```sh
(
  set -e
  . /etc/openwrt_release
  kit="ECMPilot-v1.1.0-${DISTRIB_ARCH}.tar.gz"
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
  cd "ECMPilot-1.1.0-${DISTRIB_ARCH}"
  sh install.sh verify
  sh install.sh install
)
```

Use `sh install.sh core` in place of the last command for a standalone service. The installer checks the signed inner manifest, architecture and package format. APK trust is scoped to the command. The system keyring is unchanged. Installing the LuCI package reloads rpcd. Reopen LuCI if your session expires.

## Graphical installation

On **24.10**, substitute the exact architecture for `<arch>` and verify and unpack the kit on a trusted computer. In **System → Software → Upload Package**, install `ecmp-optimizer_1.1.0-r1_<arch>.ipk` first, then `luci-app-ecmp-optimizer_1.1.0-r1_<arch>.ipk`. Confirm dependencies at each step. Sign in again and open **Services → ECMPilot**.

On **25.12**, use the signed kit above, then continue in LuCI. The default trust store may reject the project APK key. Keep signature verification enabled.

## First target

Open **Services → ECMPilot → Targets** and [set up one target](start/first-target.md) in **Observe** mode. Observation sends probes and isolates source ports. Check the current WAN and existing NAT rules before applying. After switching to **Live**, [verify a new connection](start/verify.md).

If the new dashboard cannot load, open `/cgi-bin/luci/admin/services/ecmp_optimizer?ecmp_ui=classic`. Both views share the service and configuration.

## CLI configuration

On a fresh install, replace the logical name if needed. Replace `192.0.2.10` with the public IPv4 address of a service that allows probes. Check `uci changes ecmp_optimizer` for pending edits before starting. This example uses TCP 443 and observation mode. It never changes a route.

```sh
wan=wan
dev=$(ubus call "network.interface.$wan" status | jsonfilter -e '@.l3_device')
address=192.0.2.10
test -n "$dev" && test -n "$address" && test "$address" != 192.0.2.10 && (
  set -e
  uci set ecmp_optimizer.gateway=target
  uci set ecmp_optimizer.gateway.enabled=1
  uci set ecmp_optimizer.gateway.wan="$wan"
  uci set ecmp_optimizer.gateway.device="$dev"
  uci set ecmp_optimizer.gateway.address="$address"
  uci set ecmp_optimizer.gateway.port=443
  uci set ecmp_optimizer.gateway.mode=observe
  uci set ecmp_optimizer.gateway.dns=fixed
  uci set ecmp_optimizer.main.enabled=1
  uci changes ecmp_optimizer
)
```

Continue only when the changes match your intent. An empty result calls for an address and interface check.

```sh
uci commit ecmp_optimizer &&
/etc/init.d/ecmp-optimizer enable &&
/etc/init.d/ecmp-optimizer reload && (
  for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
    state=$(ubus -S call ecmp-optimizer status 2>/dev/null | jsonfilter -e '@.state' 2>/dev/null)
    [ "$state" = running ] && break
    sleep 1
  done
  ubus call ecmp-optimizer status
)
```

The object may disappear briefly or report `offline` during reload. If the final state is still not `running`, stay in observation mode and inspect `logread -e ecmp-optimizer`.

To apply selection after reviewing the measurements, set `uci set ecmp_optimizer.gateway.mode=live`, commit and reload. An uncommitted UCI edit blocks panel changes. Reconcile that edit before switching tools.

## Troubleshooting

- For installation failures, missing menus or read-only access, [check installation and versions](troubleshooting/install.md).
- For a missing WAN or no preferred ports, review [probe status](troubleshooting/probe.md) and [the pool](troubleshooting/inventory.md).
- For allocations without an improvement, check [actual connections](troubleshooting/hits.md) and [traffic gain](troubleshooting/benefit.md).
- Inspect [logs and history](troubleshooting/logs.md), [port conflicts](troubleshooting/nat.md) or [withdraw the plugin table](start/uninstall.md).

## Upgrade, rollback and removal

### In-place upgrade

[Back up settings and upgrade](start/upgrade.md#in-place-upgrade)

### Roll back the package pair

[Restore LuCI or the package pair](start/upgrade.md)

### Restore ordinary NAT and uninstall

[Disable a target or withdraw and uninstall](start/uninstall.md)

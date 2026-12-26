# Install ECMPilot

[中文](zh/install.md) · [Compatibility](compatibility.md) · [Configuration](configuration.md)

Complete the [pre-installation checklist](start/preflight.md). Match `DISTRIB_ARCH` in `/etc/openwrt_release` to the [signed v1.5.1 kit](download.md). Both packages are `1.5.1-r1`. New installations start disabled with no targets. ARM64 support is experimental and limited to QEMU validation.

Check the [memory tiers](compatibility.md#memory-tiers). Start with one target at 256 MiB, a few at 384 MiB. We recommend 512 MiB or more. At 1 GiB there is more room for other services. For an existing installation, follow [upgrade and rollback](start/upgrade.md).

Behind upstream NAT, [check TCP mappings](guide/cgnat.md#tcp-check) first. A stable mapping needs only the router kit. For frequent changes, assess a [separate Linux anchor](guide/anchor-server.md). Kits through v1.0.1 lack anchoring.

SNAPSHOT support is experimental. Run the one-click installer in `preflight` mode to identify the package manager and missing dependencies. Use the matching command below with feeds for the running kernel.

<!-- install-paths -->[One-click install](install.md#quick-install) · [AI agent](install.md#ai-install) · [Manual / offline](install.md#manual-install)

<!-- router-online -->

<a id="quick-install"></a>

## One-click install

Use a root shell on the **router**. Keep a separate management session and a configuration backup. Confirm the publisher and [release key fingerprint](download.md) through an independent trusted channel.

This command downloads into a private directory under `/tmp`, checks the published digests, verifies the usign signature and checks the script against the signed manifest. Only then does it open the menu. Select **Preflight** first. Review any missing dependencies before installing.

<!-- router-script -->[Get the verified command for this release](https://ecmpilot.nxtrace.org/en/install)

Preflight exits the menu. Run the printed `cd` command to enter the working directory. `preflight` and `status` only read local state. `verify` downloads and verifies the kit. For core only, append `--core-only` to both commands below.

```sh
sh ./install-router.sh preflight --json &&
sh ./install-router.sh verify --non-interactive
```

After both checks pass, reopen the menu with `sh ./install-router.sh`. Choose **Full install** or **Core only**. Review the changes before typing `yes`.

`install` installs the core and LuCI. `core` installs only the core. `upgrade` retains the installed scope. `uninstall` stops the service and removes the plugin rules, retaining settings and history. Non-interactive changes require `--yes`. Review the [rollback procedure](start/upgrade.md) first. With `--assets DIR`, supply the same four files as for offline installation. Keep the script and files on the same release.

The checks report missing dependencies without changing package feeds. For agents, `--json` implies non-interactive mode. Exit 0 means the requested step succeeded. Exit 5 flags a download or verification failure. Exit 8 requires manual recovery. Preserve the recovery files and verify the previous signed packages before rollback.

<!-- /router-online -->

<a id="ai-install"></a>

## AI-assisted installation

Copy the task to an agent with the access you intend to grant. For an offline assistant attach [install.txt](https://ecmpilot.nxtrace.org/en/ai/install.txt). Start with read-only checks. The task grants no permission to connect, change settings or probe a service.

<!-- install-agent -->

<a id="manual-install"></a>

## Manual or offline installation

Run these commands on the router as root. Complete the dependency checks before installing either online or offline.

### Install dependencies

Keep an independent management connection and back up any existing `/etc/config/ecmp_optimizer`. On stock images, use the signed feeds for your firmware to install missing packages. The dashboard also requires LuCI.

| System | Prerequisites |
| --- | --- |
| 25.12 | `apk update && apk add conntrack` |
| 24.10 | `opkg update && opkg install conntrack ucode-mod-uloop` |

On custom builds, also check fw4, nftables NAT, Conntrack and matching kernel modules. Stop if a dependency or signature check fails. [Troubleshoot installation](troubleshooting/install.md)

### Download and verify on the router

Check the signing key against a trusted source first. You need `uclient-fetch` or `wget`, `sha256sum` and `usign`. This command uses the actual `DISTRIB_ARCH` and the published checksums for the selected release. It only downloads and verifies files. Enter the directory printed at the end, then continue with **Verify and install the kit**. Keep TLS checks enabled. Use the offline path when the router cannot reach the release.

<!-- router-download -->[Copy the download command](https://ecmpilot.nxtrace.org/en/install#manual-install)

### Transfer files offline

Download `ECMPilot-v1.5.1-<arch>.tar.gz`, `ecmpilot.pub`, `SHA256SUMS` and `SHA256SUMS.sig` from the same [v1.5.1 release](download.md). Copy these four files to a new directory under `/tmp`. Authenticate the release page and compare the SHA-256 of `ecmpilot.pub` with the fingerprint in its release notes. A key downloaded alongside the archive does not independently establish who published it.

```sh
sha256sum ecmpilot.pub
```

### Verify and install the kit

In the directory containing the four files, check the public key fingerprint and verify the selected kit again before making changes. The final command installs packages.

```sh
(
  set -e
  DISTRIB_ARCH=$(awk -F"['\"]" '$1=="DISTRIB_ARCH=" {print $2; exit}' /etc/openwrt_release)
  case "$DISTRIB_ARCH" in ""|*[!a-zA-Z0-9_-]*) exit 1 ;; esac
  kit="ECMPilot-v1.5.1-${DISTRIB_ARCH}.tar.gz"
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
  cd "ECMPilot-1.5.1-${DISTRIB_ARCH}"
  sh install.sh verify
  sh install.sh install
)
```

Use `sh install.sh core` in place of the last command for a standalone service. The installer checks the signed inner manifest, architecture and package format. APK trust is scoped to the command. The system keyring is unchanged. Installing the LuCI package reloads rpcd. Reopen LuCI if your session expires.

### Graphical installation

On **24.10**, substitute the exact architecture for `<arch>` and verify and unpack the kit on a trusted computer. In **System → Software → Upload Package**, install `ecmp-optimizer_1.5.1-r1_<arch>.ipk` first, then `luci-app-ecmp-optimizer_1.5.1-r1_<arch>.ipk`. Confirm dependencies at each step. Sign in again and open **Services → ECMPilot**.

On **25.12**, use the signed kit above, then continue in LuCI. The default trust store may reject the project APK key. Keep signature verification enabled.

## Confirm the installation

Check the local package records. Expect `ecmp-optimizer` and, for the full kit, `luci-app-ecmp-optimizer` at the same package version. The LuCI menu is **Services → ECMPilot**. With a fresh install the service is disabled, so a missing runtime status alone does not indicate failure.

```sh
if [ -f /lib/apk/db/installed ]; then
  awk '/^P:/{p=substr($0,3)} /^V:/&&(p=="ecmp-optimizer"||p=="luci-app-ecmp-optimizer"){print p,substr($0,3)}' /lib/apk/db/installed
else
  opkg list-installed | awk '$1=="ecmp-optimizer"||$1=="luci-app-ecmp-optimizer"{print $1,$3}'
fi
```

| Question | Evidence |
| --- | --- |
| Installed? | Expected packages and versions, plus LuCI access when installed. |
| Hit a preferred port? | After enabling live selection, a new independent TCP connection increases `issued` for that target. Check `fallback_empty` and `fallback_inactive` over the same interval. |
| Faster handshakes? | Compare valid service RTTs with random probes for the same target, WAN and time window. Include P95, retries and fallback. Without matched samples the benefit is unknown. |

To stop preferred allocations, switch the target back to Observe. Disable it to remove its port isolation. For full recovery see [rollback](start/upgrade.md) or [removal](start/uninstall.md).

## First target

Open **Services → ECMPilot** and use [Guided setup](start/first-target.md#guided-setup) to check the remote port, active WAN and existing NAT rules. Review and start observation. This sends probes and isolates source ports. Confirm selection separately, then [verify a fresh connection](start/verify.md).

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

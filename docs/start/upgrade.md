# Upgrade or roll back a package pair

For [v1.5.1](../install.md), follow [In-place upgrade](#full-upgrade) to replace both packages. Bilingual help is included. The standalone LuCI update below applies only to the original x86_64 pair. A saved configuration can be restored separately in **Settings**.

The header shows the running version while the core is online and its status is fresh. **Installed core** in Maintenance comes from the package database.

<a id="auto-update"></a>

## Automatic updates

Updates are off by default. Confirm **Settings → Maintenance → Enable auto-update** to check once during the 04:00 hour in router local time. Only installed ECMPilot router components are upgraded. The installer preserves service and boot settings. Firmware and the separate Anchor host are outside its scope.

Enabling updates trusts the stable tag, public key digest and installer digest in the [official release metadata](https://ecmpilot.nxtrace.org/releases.json). The router needs a correct clock, trusted CAs, `uclient-fetch` and `jsonfilter`. It verifies the GitHub downloads and signed manifest before running the new installer. Keep manual upgrades for independent review of each key.

Updates may restart the service and sign you out of LuCI. Keep a configuration backup and the previous signed kit. Turn off updates before rolling back manually.

### Automatic update safeguards

The signed installer in the **destination release** provides these safeguards. The v1.5.0 and v1.5.1 schedulers can use them directly. The installers already published with those two versions retain their original behavior.

1. **Before stopping the service**, the installer checks the installed components and files and verifies both signed kits. The new kit pins the previous release key. An unavailable rollback kit, local program edits, pending settings or insufficient space defer the update. Allow at least 48 MiB free in `/tmp` and 64 MiB of available RAM. The installer requires `flock`.
2. **During the switch**, the running core prepares a [port handoff](../reference/cli.md#pool-handoff) bound to the new executable's SHA-256. Established connections retain their mappings. Expired, anchored or otherwise ineligible inventory warms up again. New connections can use ordinary ports during warm-up.
3. **After installation**, the installer checks package versions, files, configuration and boot settings. A previously running core must report successive fresh heartbeats from the same process and have its NAT chain in place. An installed LuCI dashboard must report compatibility. Individual offline or warming targets are allowed. Stopped services stay stopped.
4. **If installation or health checks fail**, the installer restores the staged packages offline, checks the previous version and disables scheduled updates. Read the log before re-enabling them. Concurrent configuration changes or a failed recovery check require manual intervention. Save the logged `/tmp/ecmpilot-recovery.*` directory before rebooting. Power loss or reboot clears this temporary copy.

| Command | Action |
| --- | --- |
| `/etc/init.d/ecmpilot-update on` | Enable |
| `/etc/init.d/ecmpilot-update off` | Disable future checks and let an active installation finish |
| `/etc/init.d/ecmpilot-update enabled` | Exit code 0 means enabled |
| `logread -e ecmpilot-update` | Show updates and failures |

<a id="panel-update"></a>

## Update LuCI only

The `luci-v1.0.0-r2` update requires x86_64 with both `ecmp-optimizer 1.0.0-r1` and `luci-app-ecmp-optimizer 1.0.0-r1` installed. Updating or rolling back the dashboard leaves the core, service configuration and NAT rules in place. **The installer reloads rpcd and may sign you out.** Save your draft and keep an independent management connection.

### Download and verify the archive

Get `ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz`, `ecmpilot.pub`, `SHA256SUMS` and `SHA256SUMS.sig` from the [dashboard update](../download.md#panel-update). Use a new empty directory on the router to keep these files separate from their namesakes in the original release.

```sh
sha256sum ecmpilot.pub
```

Check the public key fingerprint for **this dashboard release** through a trusted channel. Once it matches, verify the signature and archive in the same directory before unpacking.

```sh
(
  set -e
  kit=ECMPilot-LuCI-v1.0.0-r2-x86_64.tar.gz
  usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
  awk -v name="$kit" '$2 == name { print }' SHA256SUMS > kit.sha256
  test "$(wc -l < kit.sha256)" -eq 1
  sha256sum -c kit.sha256
  tar xzf "$kit"
)
```

### Check installed versions

Enter the extracted directory and run the checks. Stop on a signature, architecture, firmware family or installed version mismatch.

```sh
cd ECMPilot-LuCI-v1.0.0-r2-x86_64 && sh install-panel.sh verify
```

### Apply the dashboard update

After verification succeeds, run the update in the extracted directory.

```sh
sh install-panel.sh update
```

Reopen **Services → ECMPilot**. Check the target list and **Help**. Keep the verified kit for rollback.

### Roll back LuCI only

Run the following command only to restore LuCI `1.0.0-r1` from `1.0.0-r2`. The same verified directory contains the original dashboard package and rollback key.

```sh
sh install-panel.sh rollback
```

Sign in again and check the original interface. Leave the core running and its NAT table in place.

<a id="full-upgrade"></a>

## In-place upgrade

Use this procedure when replacing both the core and the dashboard. Restarts rebuild the pool by default. Upgrades from v1.0.1 require a fresh warm-up. Compatible cores can prepare a [pool handoff](../reference/cli.md#pool-handoff) for unanchored targets. Existing connections retain their NAT mappings. New connections can use ordinary ports during warm-up. Schedule the upgrade for a quiet period.

1. Back up your installed packages, checksums, trusted public keys and `/etc/config/ecmp_optimizer`. Save `/etc/ecmp-optimizer` and any existing `/etc/luci-ecmp-optimizer/sites.json`. Saved configurations are under `versions` and runtime history under `history`. Record whether the core is running and enabled at boot.
2. Resolve pending UCI changes. [Verify the download](../install.md). Choose **Upgrade** in the router installer to update the installed components. For a manual upgrade, run `sh install.sh install` for both packages or `sh install.sh core` for the core alone. Compare any `-opkg` or `.apk-new` templates with your current configuration. Keep existing targets.
3. Check ports, WANs, exclusions and DNS policies. Run `/etc/init.d/ecmp-optimizer status`. For a running service, inspect `ubus call ecmp-optimizer status`. In LuCI, check `compatible` in `ubus call luci.ecmp_optimizer snapshot` and review history. Recheck the configuration revision of any same-tab draft.

## Roll back the package pair

Verify the previous packages and confirm that their versions match. Stop the core with `/etc/init.d/ecmp-optimizer stop`. Wait until `pidof ecmp-optimizer` produces no output. Leave the plugin table in place and skip `withdraw`. Substitute the actual filenames below.

- On 24.10 or SNAPSHOT with opkg, run `opkg --force-downgrade install ./old-core.ipk ./old-panel.ipk`.
- On 25.12 or SNAPSHOT with apk, put only the verified previous APK public key in a new temporary directory under its original filename. Set `keys` to the directory path. Run `apk --no-network --repositories-file /dev/null --keys-dir "$keys" verify ./old-core.apk ./old-panel.apk`. Replace `verify` with `add --simulate` to review the plan. Proceed with `add` only if it affects the intended packages.

Early releases may lack installation hooks. Restore the original settings from your backup as needed. Run `/etc/init.d/ecmp-optimizer enable` if previously enabled at boot and `/etc/init.d/ecmp-optimizer start` if previously running. Keep an independent management session if registering the old dashboard requires reloading the shared rpcd.

## Confirm recovery

Check the package versions, dashboard access, target count and established sessions. [Verify a new connection](verify.md) to check allocation. For a full return to ordinary NAT, follow the [removal procedure](uninstall.md).

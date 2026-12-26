# Commands and RPC

These commands describe v1.5.1 and panel API 1. Keep command output local. Snapshots include endpoints and configuration metadata. The status fields `probe_warmup` and `probe_limit` show warm-up and the current cap. In `system`, compare `AvailableKiB` with `MemoryWarnKiB` and `MemoryStopKiB`. The tier uses `MemTotalKiB`. `system.HighPerformance` identifies the active mode. When `probe_warmup` is `false` and the service is operating without throttling, `probe_limit` is 8 with this mode enabled and 4 otherwise.

## Read current status

```sh
/etc/init.d/ecmp-optimizer status
uci changes ecmp_optimizer
ubus call ecmp-optimizer status
ubus call ecmp-optimizer history '{"kind":"target","limit":8}'
ubus call luci.ecmp_optimizer snapshot
```

The final command requires the panel. The core `status` method takes no arguments and reports `offline` when its snapshot is missing or older than 10 seconds. During startup the object may be absent. Wait for [running state](../install.md#cli-configuration).

Core `history` accepts `kind` (default `target`, also `resource`, `daily`, `event`), optional `target` name, exclusive `before` in Unix seconds, `offset` starting at 0 and `limit` default 32, range 1–128. Use `next` as the next offset with the same filters.

Since v1.2.1, the `package_version` field in core status identifies the running binary. After updating both packages, check for `1.5.1-r1` and `compatible: true` in the panel snapshot. The panel blocks writes while an older core still runs.

The panel snapshot exposes the installed version as `core` and the running version as `running_version` only while fresh. `auto_update` shows whether [automatic updates](../start/upgrade.md#auto-update) are enabled.

## Service controls

Use `/etc/init.d/ecmp-optimizer` with one action. No additional flags are needed.

| Action | Effect |
| --- | --- |
| `status`, `enabled` | Check the process and boot setting separately. |
| `enable`, `disable` | Change startup at boot. |
| `start`, `stop` | Start when enabled in UCI, or stop the process. Isolation can remain. |
| `reload` | Re-read UCI. Stop when disabled, signal the running core or start it when needed. |
| `restart` | Rebuild the pool. New arrivals can use ordinary ports during warm-up. |
| `withdraw` | Remove the plugin table only after shutdown. See [removal](../start/uninstall.md). |

The service launches `/usr/sbin/ecmp-optimizer` without arguments. Besides the planned upgrade command below, the positional forms are `withdraw`, `legacy-target` (legacy target history stream) and `panel` (internal JSON over standard input). The latter takes `kind` with `target`, `wan`, `from`, `to`, `port` and `action` as applicable. Kinds include `version`, `resource`, `target`, `daily`, `event`, `ports`, `connections`, `timeline` and `command`. Use LuCI for state changes to retain preview and permission checks.

<a id="pool-handoff"></a>

## Pool handoff during upgrades (from v1.1.0)

**Absent from v1.0.1.** Both cores must support the same handoff format. The first upgrade from an older core, ordinary stops and restarts all start cold. The installer does not request a handoff.

[Verify the signed release and packages](../start/upgrade.md#full-upgrade) first. Set `NEXT_BINARY_SHA256` to the 64 lowercase hexadecimal digits of the **new core executable’s** SHA-256. Run the current core’s command before replacement.

```sh
/usr/sbin/ecmp-optimizer prepare-upgrade "$NEXT_BINARY_SHA256"
```

The running core must receive `SIGTERM` within 15 seconds. Keep the plugin table in place. The new core has 45 seconds from the freeze to accept the one-use snapshot on the same boot.

Only unanchored `live` targets can reuse eligible ports. The egress, endpoint, policy and kernel state must still match. Anchored targets always warm up again. Check `restored` for the initial count and `available` for current stock. New connections may use ordinary ports during warm-up.

## LuCI read methods

The object `luci.ecmp_optimizer` accepts a `data` string containing one JSON object, up to 256 KiB. Empty input defaults to `{}`. Example for the most recent day with at most 8 rows:

```sh
ubus call luci.ecmp_optimizer history '{"data":"{\"kind\":\"target\",\"limit\":8}"}'
```

- `snapshot` reports compatibility, settings and current status. `history` needs `kind` set to `resource`, `target`, `daily`, `event` or `handshakes`. Only target history accepts `bins: true`.
- `distribution` and `decay` aggregate target data. `ports` and `timeline` require a known `target`. Only timeline takes a specific `port`, 61000–65535.
- `connections` takes a target name in `target` and returns up to 512 established connections. `source` includes the original port. `port` is the WAN port. `at` and `rtt` give the handshake time and milliseconds. `retransmit` marks a repeated SYN. `previousAt` and `previous` refer only to port history.
- Use optional `target` and `wan` names where applicable. Resource data is global. `from` is inclusive, `to` exclusive. Both are Unix seconds. Defaults span 86400 seconds ending at now + 1. The range may span up to 91 days and end up to 86400 seconds ahead of the router clock.
- `step` ranges from 0 to 86400 seconds. Resource and target minimums are 60 and 900. Other views ignore it. `offset` is 0–2000000. `limit` defaults to 128 and is capped at 512.

Target history carries paired medians in `Typical`. `Optimized.Slow` requires complete latency coverage. Treat missing values as unknown.

Only the read-only LuCI `history` method accepts `handshakes`. It requires a current target and a compatible running core. Use only `target`, `from`, `to` and `limit` as filters. The default is the last 24 hours. Start within the last 7 days, request at most 86401 seconds and expect at most 50 anomalies. These commands list open connections and handshake anomalies, respectively. Replace `demo` with the target section name.

```sh
ubus call luci.ecmp_optimizer connections '{"data":"{\"target\":\"demo\"}"}'
ubus call luci.ecmp_optimizer history '{"data":"{\"kind\":\"handshakes\",\"target\":\"demo\",\"limit\":8}"}'
```

## Privileged methods

| Method | Inputs and effect |
| --- | --- |
| `versions` | No fields. Return up to 10 saved revisions. |
| `restore` | `revision` and `id`. Return a draft to preview. |
| `resolve` | `domain`. Issue a DNS lookup. |
| `preview` | `revision` and `config`. Return normalized values, changes and a proof. |
| `apply` | Same `revision`, normalized `config`, `token` valid for 600 seconds and `confirm: true`. Re-preview after changes. |
| `command` | Current configuration `revision`, `confirm: true` and `action`. `updates_on` and `updates_off` enable and disable automatic updates, even with the core stopped. `restart` and `clear` are global. `clear` erases history. `relearn` requires `target`. `recheck` requires `target` and can specify `port` 61000–65535. |

Do not share proofs or replay writes after a conflict. Reconcile pending UCI edits and verify [version compatibility](versions.md).

The v1.5.1 setup wizard passes the same `setup_ipv4` to `preview` and `apply`. Both require the selected WAN to be up with the same device and IPv4 address. Regular edits omit this field so an offline target can still be disabled.

Version v1.1.0 adds manual `anchor_check` with `revision`, `confirm: true` and `target`. Omit `port`. Configure both echo endpoints and enable anchoring on this target first. After acceptance read `anchor.check`. See the [TCP check](../guide/cgnat.md#tcp-check).

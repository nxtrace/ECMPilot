# Target options

Use a named `config target` section. Names have 1–32 ASCII letters, digits or underscores. Reserve `main` for the service. Keep names stable for history and drafts. Rules follow v1.0.1 except where marked experimental.

`—` means unset. `*` means required in hand-written UCI.

<a id="wan"></a>

## Egress device

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `wan` | `[a-zA-Z0-9_]{1,32}` | `*` | Logical OpenWrt interface name, e.g. wan. Routing selects the exit before the plugin runs. |
| `device` | `[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,14}` | `*` | Match the current l3_device. Recheck after any uplink change. |

<a id="address"></a>

## Destination IPv4

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `address` | `IPv4` | `*` | Use a real public service address you may probe. LuCI rejects private, reserved and Fake IP ranges. Preview may resolve a missing address for notify or auto when exactly one acceptable answer exists. |

<a id="port"></a>

## Remote TCP port

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `port` | `1–65535` | `*` | Required in UCI. LuCI preview suggests 443. Device, address and port together must be unique. |

<a id="domain"></a>

## DNS name

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `domain` | `ASCII / IDNA` | `—` | At most 253 characters, at least 2 labels of 1–63 each. Letters, digits and internal hyphens. The final label cannot be all digits. Normalize to lower case without the trailing dot. |

<a id="dns"></a>

## Address change policy

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `dns` | `fixed / notify / auto` | `fixed / notify` | Without a domain only fixed is valid. With a domain the default is notify. Auto requires two matching unique answers at least one interval apart. Review external routing first. |

<a id="mode"></a>

## Activation and scope

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `enabled` | `0 / 1` | `1` | Set 0 to keep the definition inactive. Examples explicitly disable targets. |
| `mode` | `observe / pilot / live` | `main.mode` | Observe probes and isolates ordinary NAT. Pilot limits preferred use to test clients. Live assigns preferred ports to matching new IPv4 TCP connections. |
| `pilot_source` | `IPv4` | `—` | Optional extra unicast source in pilot mode alongside the WAN address. Only original source ports 40171–40174 qualify. UCI only. |

<a id="strategy"></a>

## Quality criteria

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `strategy` | `auto / percentile` | `auto` | Auto detects separated bands. Percentile requires a retest even for clear bands. |
| `validation_batches` | `2` | `—` | Optional finite study. Two rounds on initialization share the global budget and do not supply inventory. With anchoring, each round needs 96 fresh candidates alongside normal stock. Insufficient capacity postpones the round by 15 minutes. Omit to disable. UCI only. |

<a id="stock"></a>

## Per-target floor

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `stock` | `32 / 64 / 128` | `main.stock` | Omit to inherit. In normalized management JSON, 0 represents inheritance. Do not write 0 in UCI. |

<a id="exclude-ports"></a>

## Ordinary port exclusions

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `exclude_ports` | `1024–60999` | `—` | Comma-separated single ports or inclusive ranges, sorted and disjoint, e.g. 8080,9000-9010. Affects ordinary NAT and random controls. Keep at least one port and allow room for concurrent sessions. |

<a id="anchor"></a>

## Upstream NAT anchor

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `anchor_enabled` | `0 / 1` | `0` | Explicit opt-in per target. Stored endpoints alone remain inactive. |
| `anchor` | IPv4:port | `—` | Dedicated TCP listener, different from every enabled service endpoint. |
| `anchor_mode` | `idle / echo` | `idle` | Plain idle TCP or ECMPilot Anchor with public endpoint replies. |
| `anchor_key` | `[a-zA-Z0-9_]{1,32}` | `—` | Optional file ID for `echo`. Only the ID belongs here. |
| `anchor_check` | IPv4:port | `—` | Independent `echo` endpoint for a manual check only. Must differ from all enabled services and anchors. |

These fields are experimental in the development branch. See [CGNAT](../guide/cgnat.md) and [budgets](global.md#anchor-limits).

<a id="metadata"></a>

## Display information

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `label` | `0–64` | `—` | Single-line display name. |
| `region` | `0–32` | `—` | Single-line region. |
| `note` | `0–256` | `—` | Single-line note. Keep credentials out of metadata. |
| `tags` | `JSON` | `[]` | Array encoded in a UCI string, up to 16 nonblank items of 1–24 characters each. No control characters in display fields. |

## Apply or restore

In LuCI, save the draft, preview the diff and confirm. For manual UCI edits inspect `uci changes ecmp_optimizer` and follow the [commit and reload steps](../install.md#cli-configuration). Keep a backup and compare targets, devices and exclusions before and after. Existing connections retain their mappings.

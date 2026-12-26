# Service options

One named `config service 'main'` in `/etc/config/ecmp_optimizer` controls all targets. Values follow v1.5.0. Kits through v1.0.1 lack anchor options. UCI stores values as strings. The types describe how they are interpreted.

`—` means unset.

<a id="enabled"></a>

## Start the service

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `enabled` | `0 / 1` | `0` | Enable on reload. Also enable the init script for startup at boot. Stopping leaves ordinary-port isolation in place. |
| `mode` | `observe / pilot / live` | `live` | Default mode for targets with no override. Set observe explicitly for a new installation. UCI only. |

<a id="high-performance"></a>

## High performance mode

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `high_performance` | `0 / 1` | `0` | Available since v1.3.0. Raise routine probe starts from 4 to 8 per second and concurrency from 4 to 8. |

Toggle this option under **Settings → General** and apply. All targets share the limit. Each target still has at most 4 starts per second and 2 in flight. Switching preserves ready ports and existing connections. [Protection and recovery](../advanced/resources.md)

<a id="stock"></a>

## Minimum ready stock

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `stock` | `32 / 64 / 128` | `32` | Per-target floor. A target can override it. The current size can increase with demand. Specify this value explicitly in a hand-written file. |

<a id="exclude-preferred-ports"></a>

## Reserve preferred ports

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `exclude_preferred_ports` | `61000–65535` | `—` | Comma-separated ports or inclusive ranges, e.g. 62000-62009,64500. Counts the union. Leave at least 96 ports and enough to meet every configured floor. |

<a id="dns-interval"></a>

## DNS checks

| Option | Type or values | Default | Effect and limits |
| --- | --- | --- | --- |
| `dns_interval` | `15 / 30 / 60 min` | `30` | Time between DNS checks. Probe cadence is independent. |
| `resolver` | `IPv4:53` | `127.0.0.1:53` | Trusted DNS over TCP. UCI takes precedence over sites.json, then the built-in default. UCI only. Changing this resets evidence for automatic updates. |

## Apply or restore

In LuCI, save the draft, preview the diff and confirm. For manual UCI edits inspect `uci changes ecmp_optimizer` and follow the [commit and reload steps](../install.md#cli-configuration). Keep a backup and compare targets, devices and exclusions before and after. Existing connections retain their mappings.

<a id="anchor-limits"></a>

## Anchor budgets (experimental)

| Name | Range | Default | Scope |
| --- | --- | --- | --- |
| `anchor_limit` | `8–1024` | `256` | All opening and connected anchor sockets |
| `anchor_wan_limit` | `8–512` | `128` | Per egress device across remote endpoints |

Each group is also capped at 256. The lowest applicable limit wins. Limits never enable a target. [Capacity planning](../guide/cgnat.md)

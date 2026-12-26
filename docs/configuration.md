# UCI configuration

[简体中文](zh/configuration.md) · [First target](install.md#first-target) · [Selection policy](design.md)

ECMPilot reads `/etc/config/ecmp_optimizer`. Use one named `config service 'main'` section and a named `config target` section per destination and outbound device. Use 1–32 ASCII letters, digits or underscores for section names and logical WAN names. Keep the target name stable. Two names cannot select the same device, IPv4 address and TCP port.

## Downloadable examples

The service and targets in these examples start disabled. For an existing setup, keep the service section and merge only the targets you need. Replace addresses, ports, WANs, devices and exclusions before previewing. LuCI rejects documentation addresses, private ranges and Fake IPs.

- [Single WAN](../examples/single-wan.uci)
- [Multi-WAN](../examples/multi-wan.uci)
- [Proxy](../examples/proxy.uci)
- [VPN](../examples/vpn.uci)
- [Multiple targets](../examples/multi-target.uci)
- [High concurrency](../examples/high-concurrency.uci)
- [Dynamic DNS](../examples/dynamic-dns.uci)

## Service

| Option | Initial value | Meaning |
| --- | --- | --- |
| `enabled` | `0` | `1` starts the service on reload. Boot also needs the init script enabled. |
| `high_performance` | `0` | `1` enables [High performance](reference/global.md#high-performance) for up to 8 routine probe starts per second and 8 in flight. |
| `mode` | `live` | Inherited by targets without their own mode. Set `observe` for a cautious first run. |
| `stock` | `32` | Inventory floor per target. Choose 32, 64 or 128. |
| `exclude_preferred_ports` | empty | Global exclusions in 61000–65535, e.g. `62000-62009,64500`. Leave at least 96 ports and enough for the highest floor. |
| `resolver` | `127.0.0.1:53` | Trusted IPv4 DNS server, TCP port 53. Set via UCI. It must return real A records. |
| `dns_interval` | `30` | Minutes between DNS checks. Choose 15, 30 or 60. This does not change the probe cycle. |

### Existing site metadata

Administrators can maintain an optional `/etc/luci-ecmp-optimizer/sites.json`. Package installation leaves the file untouched.

```json
{
  "resolver": "127.0.0.1:53",
  "targets": {
    "gateway": {
      "wan": "wan",
      "address": "192.0.2.20",
      "port": 443,
      "domain": "gateway.example.org",
      "dns": "fixed"
    }
  }
}
```

Resolver precedence is the UCI main section, then the site file, then `127.0.0.1:53`. The section name, WAN, IP and port must all match. A domain is inherited only when both `domain` and `dns` are missing from the UCI target. The file can select `fixed`. Other imported domains default to `notify`. The file cannot add or activate targets or enable automatic address changes. Editing a target’s address, port or WAN in LuCI writes its current domain and DNS policy to UCI.

## Target

| Option | Initial value | Meaning |
| --- | --- | --- |
| `enabled` | `1` | Set `0` to keep the definition without running the target. |
| `wan` | required | Logical OpenWrt interface, e.g. `wan`. |
| `device` | required | Actual L3 output device from `ubus call network.interface.wan status`, e.g. `pppoe-wan`. Up to 15 bytes. |
| `address` | required | Public unicast IPv4. In Notify or Auto-update mode, LuCI can fill an empty address during preview when DNS returns one valid answer. |
| `port` | required in UCI | Destination TCP port 1–65535. The editor suggests 443. |
| `mode` | inherited | `observe`, `pilot` or `live`. See below. |
| `stock` | inherited | Override the service floor with 32, 64 or 128. |
| `strategy` | `auto` | Detect distinct latency bands, otherwise use percentile selection. `percentile` forces independent retests of new candidates. |
| `exclude_ports` | empty | Exclude ordinary NAT and control source ports in 1024–60999. Use sorted, non-overlapping intervals, e.g. `8080,9000-9010`. Leave ample ports for concurrent sessions. |
| `domain` | empty | Optional DNS name with at least two labels. Use ASCII or IDNA A-labels. |
| `dns` | `fixed` without a domain, `notify` with one | Choose `fixed`, `notify` or explicitly opt into `auto`. Specify the policy when editing UCI. |
| `label`, `region`, `note` | empty | Single-line display text. Limits are 64, 32 and 256 characters respectively. |
| `tags` | `[]` | A JSON array in a single UCI string, e.g. `'["api","west"]'`. Up to 16 nonempty entries of 24 characters each. |
| `pilot_source` | empty | Optional additional source IPv4 for `pilot`. Set via UCI. |
| `validation_batches` | unset | Advanced UCI option. The only accepted value is `2`. Remove it to disable the finite study. |

## Modes

- **observe** keeps measurements running. Matching new connections use ordinary-range NAT. This mode changes NAT behavior.
- **pilot** limits preferred allocation to source ports 40171–40174 on the current WAN address and optionally `pilot_source`. Other matching connections use ordinary-range NAT. Reserve these test ports for controlled clients.
- **live** lets every matching new connection use the pool. Routing still decides which connections match. Low measured benefit does not disable the target.

Set `validation_batches=2` for two rounds of [scheduled retests](evaluation/stability.md) per initialization. The study shares the global probe limit and keeps its candidates out of the live pool. Check `study` in status and remove the option when done.

## DNS and saving

`fixed` keeps the address. `notify` reports a change without rewriting it. `auto` requires two identical, unique, acceptable answers separated by at least the configured interval. Failed, multiple, reserved or conflicting answers leave the last address intact. Changes to the target or resolver invalidate the old evidence. Review any external routing policy separately before using automatic updates.

LuCI applies changes against the revision shown in the preview. For concurrent changes, pending UCI edits or a version mismatch, refresh and resolve the conflict first. The panel keeps up to 10 earlier configurations. Back up separately before direct UCI edits.

```sh
uci changes ecmp_optimizer
uci commit ecmp_optimizer
/etc/init.d/ecmp-optimizer reload
```

After enabling the service, follow the [CLI steps](install.md#cli-configuration) to confirm it has started.

Initialize `main.stock` and every target port explicitly in hand-written files. Recheck the device after switching from DHCP or static addressing to PPPoE. [Troubleshooting and withdrawal](install.md#troubleshooting).

[Behind CGNAT?](guide/cgnat.md) Check TCP mapping before opting in. Experimental anchoring is off by default.

# Versions and JSON schemas

[Latest](../index.md) · [older LuCI help](https://github.com/nxtrace/ECMPilot/blob/v1.0.1/docs/reference/versions.md) (v1.0.1) · [Next](https://github.com/nxtrace/ECMPilot/blob/main/docs/reference/versions.md) (main)

Match the installed core and LuCI versions to the feature you plan to use.

## Published software

| Use | Core | LuCI | Panel API |
| --- | --- | --- | --- |
| [Full kit v1.6.0](../download.md) · automatic update safeguards | `1.6.0-r1` | `1.6.0-r1`, bilingual | 1 |
| [Full kit v1.5.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.1) · port allocation and automatic recovery | `1.5.1-r1` | `1.5.1-r1`, bilingual | 1 |
| [Full kit v1.5.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.5.0) · running version, automatic updates and SNAPSHOT | `1.5.0-r1` | `1.5.0-r1`, bilingual | 1 |
| [Full kit v1.4.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.4.0) · open connections and slot recovery | `1.4.0-r1` | `1.4.0-r1`, bilingual | 1 |
| [Full kit v1.3.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.3.0) · high performance | `1.3.0-r1` | `1.3.0-r1`, bilingual | 1 |
| [Full kit v1.2.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.1) · median gain and handshake anomalies | `1.2.1-r1` | `1.2.1-r1`, bilingual | 1 |
| [Full kit v1.2.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.2.0) · router installer and guided setup | `1.2.0-r1` | `1.2.0-r1`, bilingual | 1 |
| [Full kit v1.1.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.1.0) · optional anchoring | `1.1.0-r1` | `1.1.0-r1`, bilingual | 1 |
| [Full kit v1.0.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) | `1.0.1-r1` | `1.0.1-r1`, bilingual | 1 |
| [Original v1.0.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) | `1.0.0-r1` | `1.0.0-r1`, Chinese | 1 |
| [Bilingual LuCI update](../download.md#panel-update) | Keep `1.0.0-r1` | Update `1.0.0-r1` to `1.0.0-r2` | 1 |

The update requires both original packages. Check `compatible` in [the snapshot](cli.md) before editing. Matching API numbers alone do not establish package compatibility.

## Schema files

These JSON Schema 2020-12 files describe normalized management documents. The site builds their field names and scalar types against the Go definitions. They do not accept raw backups or UCI text.

- [config.schema.json](https://ecmpilot.nxtrace.org/schemas/config.schema.json) — the `config` value with `main` and `targets`. The service object exposes `enabled`, `stock`, `exclude_preferred_ports` and `dns_interval`. Version v1.1.0 also accepts `anchor_limit` and `anchor_wan_limit`. In v1.3.0 the optional boolean `high_performance` defaults to `false`.
- [targets.schema.json](https://ecmpilot.nxtrace.org/schemas/targets.schema.json) — the array inside `config.targets`. A target's `stock` of 0 inherits the global floor. An absent `anchor_enabled` leaves anchoring off. Bulk text import in LuCI has a separate format.
- [versions.schema.json](https://ecmpilot.nxtrace.org/schemas/versions.schema.json) — the `versions` response. Each of up to 10 `rows` has `id`, `at` in Unix seconds and target `count`. Private configuration contents are excluded.

## Validation boundary

The router still verifies address eligibility, range order and capacity, active devices, uniqueness and configuration revision. A normalized draft may differ from input. UCI-only settings, including the resolver, are described in [service](global.md) and [target options](target.md). Keep full revisions and proofs private.

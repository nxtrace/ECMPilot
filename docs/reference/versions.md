# Versions and JSON schemas

[Latest](https://ecmpilot.nxtrace.org/latest/en/reference/versions), [older LuCI help](https://ecmpilot.nxtrace.org/v1.0/en/reference/versions) and [Next](https://ecmpilot.nxtrace.org/next/en/reference/versions) share this handbook. Match the installed core and LuCI versions to the feature you plan to use.

## Published software

| Use | Core | LuCI | Panel API |
| --- | --- | --- | --- |
| [Full kit v1.1.0](../download.md) · optional anchoring | `1.1.0-r1` | `1.1.0-r1`, bilingual | 1 |
| [Full kit v1.0.1](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.1) | `1.0.1-r1` | `1.0.1-r1`, bilingual | 1 |
| [Original v1.0.0](https://github.com/nxtrace/ECMPilot/releases/tag/v1.0.0) | `1.0.0-r1` | `1.0.0-r1`, Chinese | 1 |
| [Bilingual LuCI update](../download.md#panel-update) | Keep `1.0.0-r1` | Update `1.0.0-r1` to `1.0.0-r2` | 1 |

The update requires both original packages. Check `compatible` in [the snapshot](cli.md) before editing. Matching API numbers alone do not establish package compatibility.

## Schema files

These JSON Schema 2020-12 files describe normalized management documents. The site builds their field names and scalar types against the Go definitions. They do not accept raw backups or UCI text.

- [config.schema.json](https://ecmpilot.nxtrace.org/schemas/config.schema.json) — the `config` value with `main` and `targets`. The service object exposes `enabled`, `stock`, `exclude_preferred_ports` and `dns_interval`. Version v1.1.0 also accepts `anchor_limit` and `anchor_wan_limit`.
- [targets.schema.json](https://ecmpilot.nxtrace.org/schemas/targets.schema.json) — the array inside `config.targets`. A target's `stock` of 0 inherits the global floor. An absent `anchor_enabled` leaves anchoring off. Bulk text import in LuCI has a separate format.
- [versions.schema.json](https://ecmpilot.nxtrace.org/schemas/versions.schema.json) — the `versions` response. Each of up to 10 `rows` has `id`, `at` in Unix seconds and target `count`. Private configuration contents are excluded.

## Validation boundary

The router still verifies address eligibility, range order and capacity, active devices, uniqueness and configuration revision. A normalized draft may differ from input. UCI-only settings, including the resolver, are described in [service](global.md) and [target options](target.md). Keep full revisions and proofs private.

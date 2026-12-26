# Many targets and sudden bursts

`Client groups → one existing WAN → several independent TCP gateways`

## Share the probe budget

The three observe-only targets below each need 96 initial probes. At the default 252 ms spacing, 287 gaps take at least 72.324 seconds. Staggered starts, cooldown and retesting add time. A target set to optimize can trigger faster warm-up, with a 15-second stagger and 126 ms global spacing. Start with a floor of 32 and review demand before raising it.

![Illustrative dashboard comparing available stock and fallbacks across targets](../assets/guide/en/overview.png)

[Download example](../../examples/multi-target.uci) · Service and targets are disabled. Replace reserved addresses and device names before enabling.

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'gateway_a'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.40'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'

config target 'gateway_b'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.41'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'

config target 'gateway_c'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.42'
	option port '8443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
```

## Size the busy endpoint separately

For 12 new sockets per minute, 125 seconds without replenishment, 8 extra arrivals and 20% headroom, the [stock calculator](../evaluation/calculators.md#inventory) estimates 40 ready slots. Start with 64 for that endpoint. A 128-port pool can still exhaust during synchronized restarts. This second file is an alternative example. Merge only its target when a service section already exists.

[Download example](../../examples/high-concurrency.uci) · Service and targets are disabled. Replace reserved addresses and device names before enabling.

```uci
# Replace all example values before enabling. Keep existing routing policies.
config service 'main'
	option enabled '0'
	option mode 'observe'
	option stock '32'
	option dns_interval '30'
	option resolver '127.0.0.1:53'

config target 'busy_rpc'
	option enabled '0'
	option wan 'wan'
	option device 'pppoe-wan'
	option address '192.0.2.50'
	option port '443'
	option mode 'observe'
	option strategy 'auto'
	option dns 'fixed'
	option stock '64'
```

## Verify and recover

Enable one target at a time. During peak traffic compare the increases in `fallback_empty` and `issued` with the lowest observed `available`. Check occupied and cooling ports, active probes and load protection. Check `contiguous` at the cursor. Compare the increase in `recovered` with the number of connections that exhausted all nine lookups.

Reduce that target's floor or disable the latest additions when probe work grows without useful coverage. Verify the earlier targets and established sessions. Keep the global rate and resource limits intact.

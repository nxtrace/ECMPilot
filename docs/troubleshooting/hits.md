# A new connection missed the pool

Compare the same target twice without restarting or editing it. Keep the previous connection and open an independent outer TCP connection. Record only counter deltas.

## Check locally

```sh
ubus call ecmp-optimizer status
nft list table ip ecmp_optimizer
```

1. All three counters flat? Check socket reuse, IPv6, UDP, DNAT and the actual output device. Verify the remote address and port after any proxy or DNS change.
2. A rise in `fallback_inactive` means preferred assignments were inactive. Check for `observe`, `pilot` source restrictions, warm-up, protection or an expired assignment rule.
3. A rise in `fallback_empty` means the lookup limit was reached. A rise in `recovered` counts successful assignments after a gap. Check [stock and cooldown](inventory.md). A rise in `issued` confirms local assignment. Verify the port seen at the server and the handshake result separately.

## A drop after upgrades

The [full-day study](../results.md) saw 339 inactive fallbacks during two warm-ups and 91 more from empty slots. All 430 ordinary handshakes succeeded. Sum counters within process lifetimes. Report the full-day rate of 98.53% separately from the 99.68% outside warm-up. For application failures, also check timeouts and application logs.

## Recover and verify

Correct only the mismatched target. Observe another independent connection, then [evaluate paired samples](benefit.md). Keep normal fallback available during diagnosis.

# The server sees another source port

Match the same new TCP connection at the router and server, then compare the source ports each side records.

## Check locally

```sh
nft list table ip ecmp_optimizer
ubus call ecmp-optimizer status
```

1. Identify the actual output device and public IPv4. Match a new arrival by destination, time and client activity. An application behind a load balancer may see the balancer instead of the original peer.
2. Compare the public IPv4 and port on the initial TCP connection, after a gap and while a separate authorized connection stays open. Try a second IP as well as a second port on the same host. [TCP mapping checks](../guide/cgnat.md#tcp-check) cover both cases. The experimental switch stays off unless selected for that target.
3. Check competing postrouting logic and reserved ports using the [isolation guide](../advanced/isolation.md). Check `conflicts` alongside handshake failures. Keep unrelated policies untouched.

## Recover and verify

The public port can differ from the local one. Start with ordinary selection when the service sees a stable public IP and port after idle gaps with the same local port. For changing mappings, use Observe to [assess anchoring](../guide/cgnat.md#nat-types). Confirm reuse at the service even when both echo endpoints agree. Disable the target if neither method preserves the mapping.

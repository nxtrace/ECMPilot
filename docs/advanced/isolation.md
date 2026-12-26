# Keep NAT ranges separate

After routing selects the WAN, ECMPilot handles matching new IPv4 TCP connections. Concurrent connections from one WAN address to the same server and port need distinct source ports. Reserve existing mappings before enabling probes and assignments.

## Reserve existing mappings

| Source port space | Use | Exclusion |
| --- | --- | --- |
| 1024–60999 | Ordinary NAT and random controls | Per target `exclude_ports` |
| 61000–65535 | Preferred ports and exploration | Global `exclude_preferred_ports` |

Check port forwards, inbound services, hairpin rules and other source NAT policies before enabling. Mark `0x45434d50` identifies the plugin's own probes. Do not reuse it. The postrouting priority is 98. Replies, DNAT and established mappings stay outside preferred assignment.

## Observe a collision safely

Run `nft list table ip ecmp_optimizer` and check the target’s `conflicts` and `fallback_empty` counters. Nine missed lookups on one connection cause a fallback. Compare the assigned port with the one seen by the server to [check for upstream rewriting](../troubleshooting/nat.md).

For repeated fallback with stock available, inspect the target’s `ports_*` map with `nft -n list table ip ecmp_optimizer`. Keys are slot numbers from 0 to 511. With `type mark`, nft may display slot 1 as `0x00000001`. For out-of-range keys such as `16777216` on older rules, save the output of `nft -v` and [the error preceding the exit](../troubleshooting/logs.md).

Disable only the affected target during a conflict. Review exclusions and the remaining capacity before enabling it again. Do not flush Conntrack. Stopping the whole process leaves ordinary isolation until [withdrawal](../start/uninstall.md).

# Host ECMPilot Anchor

ECMPilot Anchor is a standalone Linux TCP listener. It holds idle sockets and can report the client’s public IPv4 and port on that connection. It never relays service traffic or dials out. No database, web console or project-operated public endpoint is involved. Install the server on a host you control, separately from the router.

**Experimental build.** Build from the development branch. The published v1.0.1 assets do not include this program. Start with [TCP mapping checks](cgnat.md#tcp-check).

## Place the listener

| Deployment | When to use it |
| --- | --- |
| On the service host | Listen on a dedicated TCP port such as 34125 on the service IP. Keep the original port for service traffic. This tests networks that reuse a mapping only on one remote IP |
| On a separate shared VPS | Use a stable address that accepts idle TCP directly. Check cross-IP reuse first. Server RTT affects warm-up, while all service traffic remains direct |
| An authorized third-party idle listener | Use Idle TCP. The listener must tolerate long periods of silence without a first message. It provides socket health only. Avoid HTTP, SSH banners, TLS handshake timeouts and streaming responders |

A manual check requires **another ECMPilot Anchor echo endpoint**, for example `192.0.2.31:34126`. Repeat the deployment on a second host or use a separate unit, configuration and port on the same host. Testing two ports on one IP establishes behavior only for that IP. Use matching authentication settings. The anchor, check endpoint and service must all differ.

Choose a listener that sees the original client source. Reverse proxies, pooled gateways and some load balancers expose their own IP and port instead. Confirm both listeners use the same outbound WAN from the router. A stable public IPv4 on a Linux host is the simplest setup.

## Build and verify

Use Python 3 and Go 1.23 or later from a trusted source checkout. The build machine may be separate. The server needs a matching static binary and a process manager. This example builds and extracts on amd64 Linux. For ARM64, set `arch=arm64`. Add `--arch arm64` or `--arch amd64` to the build script to produce only one archive.

```sh
python3 -B packaging/anchor/build.py
cd out/anchor
sha256sum -c SHA256SUMS
version=$(cat ../../VERSION)
arch=amd64
tar -xzf "ECMPilot-Anchor-v${version}-linux-${arch}.tar.gz"
cd "ECMPilot-Anchor-v${version}-linux-${arch}"
./ecmpilot-anchor -version
```

The output is `ECMPilot-Anchor-v<version>-linux-<arch>.tar.gz`. The output directory must be empty. Local checksums verify consistency. For a published build, verify the public key fingerprint independently and check the signed manifest before trusting its file hashes. A development build inherits the checkout version. That string alone does not establish release status.

## Listener and firewall

Start on loopback first. Stop with Ctrl+C.

```sh
./ecmpilot-anchor -listen 127.0.0.1:34125 -allow 127.0.0.1/32 -stats-interval 15s
```

Replace all documentation addresses. Set `ANCHOR_LISTEN` to an IPv4 the server actually owns. Behind a cloud port mapping, bind locally and configure the public endpoint on the router. `ANCHOR_ALLOW` takes the clients’ public source IPs as observed by the server, or canonical CIDRs, separated by commas.

```sh
umask 077
cp -n anchor.env.example anchor.env
```

Edit `anchor.env` with the settings for this instance.

```sh
ANCHOR_LISTEN=192.0.2.30:34125
ANCHOR_ALLOW=198.51.100.8/32
ANCHOR_MAX_CONNS=4096
ANCHOR_MAX_PER_IP=512
ANCHOR_STATS_INTERVAL=1m
```

Allow incoming TCP only from the intended sources in both the cloud security group and the host firewall. Review broader allow rules and keep management access intact. The example assumes an existing UFW setup with default-deny inbound policy. Add a separate rule at the check endpoint.

```sh
sudo ufw allow proto tcp from 198.51.100.8/32 to 192.0.2.30 port 34125
```

An IP allowlist cannot distinguish unrelated users sharing a public address. Prefer authentication. Update the allowlist when dynamic egress addresses change. Keep anonymous listeners off the public Internet.

## Linux with systemd

Work from the extracted directory. The unit uses a dynamic user and an 8192 file descriptor limit. Back up existing binaries, unit files, configuration and credentials first.

```sh
sudo install -d -m 0700 /etc/ecmpilot-anchor
sudo install -m 0755 ecmpilot-anchor /usr/local/bin/ecmpilot-anchor
sudo install -m 0644 ecmpilot-anchor.service /etc/systemd/system/
sudo install -m 0600 anchor.env /etc/ecmpilot-anchor/anchor.env
```

### Optional authentication

Provision one independent random key to both endpoints and the router. Generate it once and deliver the same file to the second host over a trusted management channel. The drop-in requires systemd with [LoadCredential](https://www.freedesktop.org/software/systemd/man/latest/systemd.exec.html#LoadCredential=) and [credential directory specifier](https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html#Specifiers) support. The drop-in uses `/usr/bin/install` to create a mode `0400` key in a private runtime directory for each unit. Stopping one instance removes its copy and leaves other units running.

```sh
sudo sh -eu -c 'umask 077; set -C; openssl rand -hex 32 > /etc/ecmpilot-anchor/anchor.key'
sudo install -d -m 0755 /etc/systemd/system/ecmpilot-anchor.service.d
sudo install -m 0644 auth.conf.example /etc/systemd/system/ecmpilot-anchor.service.d/auth.conf
```

On OpenWrt, create `/etc/ecmp-optimizer/anchor-keys` as an administrator with mode `0700`. Transfer the same key securely to `site_a.key`, a regular file with mode `0400` or `0600`. It contains 32 random bytes encoded as 64 hexadecimal digits, optionally followed by a newline. Enter only `site_a` in the target configuration. Keep the key itself out of UCI, command arguments, tickets and Git.

Echo mode uses a time-limited challenge and response. Each side authenticates the other using the shared key. Connection metadata remains visible and the reply is not encrypted. An authenticated listener cannot serve plain idle clients. Omit the key file and drop-in for an unauthenticated listener.

### Start and check logs

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now ecmpilot-anchor.service
sudo systemctl status ecmpilot-anchor.service --no-pager
sudo journalctl -u ecmpilot-anchor.service -n 20 --no-pager
```

Restart the service after editing `anchor.env`. Run `systemctl daemon-reload` first after unit or drop-in changes. For startup failures, check address assignment, port conflicts, credential permissions, allowlist syntax and the journal.

## Docker Compose

Choose this deployment instead of installing the systemd service. Use Linux Docker with the Compose plugin in the archive directory matching your host. The image builds from `scratch`, uses UID 65532, drops capabilities and has a read-only root filesystem. [Host networking](https://docs.docker.com/engine/network/drivers/host/) leaves inbound access under the host firewall. No container port publication is needed.

For a listener without a key, use the base configuration.

```sh
docker compose --env-file anchor.env -f compose.yaml config -q
docker compose --env-file anchor.env -f compose.yaml up -d --build
docker compose --env-file anchor.env -f compose.yaml logs --tail 20
```

For authentication, skip the preceding startup commands and use the following pair of files. Run `sudo install -d -m 0700 /etc/ecmpilot-anchor`, then generate or securely transfer the same key as in the authentication section. Only the key file is needed. Skip installation of the systemd unit. These commands assume Linux Docker without user namespace remapping. Adjust ownership to the host UID mapped to the container as necessary. The key is mounted read-only and excluded from the build context.

```sh
sudo install -o 65532 -g 65532 -m 0400 /etc/ecmpilot-anchor/anchor.key ./anchor.key
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml config -q
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml up -d --build
```

On the same host, run the second listener with a distinct project name, directory, environment file and listening port. Two instances cannot bind the same address and port.

## Plan capacity and monitor

- `-listen` defaults to `127.0.0.1:34125` and `-allow` to `127.0.0.1/32`. Only IPv4 TCP is accepted. `-max-conns` defaults to 4096 and `-max-per-ip` to 512. Both must be positive.
- Sum the router limits that can reach this instance and leave room for reconnects and manual checks. Four routers on one public IP with 128 connections each can already occupy all 512 slots. Raising server limits does not raise an ISP’s port quota.
- Each connection needs a file descriptor, kernel TCP memory and an application session. Leave spare descriptors for other work. Measure RSS, socket memory and CPU at low volume before scaling. There is no universal minimum memory claim.
- `-stats-interval` defaults to `1m`. Set it to `0` to disable periodic reports. `active`, `peers` and `peak` count active sockets, current source IPs and peak concurrency. `accepted`, `replies`, `denied`, `global_limit`, `ip_limit`, `accept_errors`, `handshake_errors`, `unexpected_data` and `read_errors` are cumulative since startup. Idle clients do not increment replies. `cpu_ms` is cumulative CPU time. `rss_kib` is current process RSS, negative when unavailable. Track `goroutines` and kernel TCP memory separately.
- Authentication or query timeouts, extra data, resets and keepalive failure release the session. Server keepalive starts after 90 idle seconds, with 3 unanswered attempts spaced 30 seconds apart. Anonymous idle sessions can hold slots indefinitely. Limit both sources and capacity.

```sh
ss -lnt 'sport = :34125'
ss -Hnt state established 'sport = :34125' | wc -l
ss -tm 'sport = :34125'
```

If `ip_limit` rises, check for shared egress. If `handshake_errors` rises, compare authentication settings, keys and listener mode. Healthy `active` counts still require [separate evidence for service mapping and RTT](cgnat.md).

## Upgrade, rotate keys or remove

Disable anchoring for dependent targets or schedule maintenance. Closing an anchor invalidates its old measurements. Unissued stock is withdrawn and new connections may fall back. Save the previous binary and configuration. Verify the new kit, replace the program and restart the unit, or rebuild from the new directory with the same Compose project name. Rotate keys on both listeners and the router together with a new file ID. Re-enable and check again. Restore the previous binary and matching configuration on failure.

For systemd, remove only the files installed for this instance.

```sh
sudo systemctl disable --now ecmpilot-anchor.service
sudo rm -f /etc/systemd/system/ecmpilot-anchor.service.d/auth.conf
sudo rm -f /etc/systemd/system/ecmpilot-anchor.service /usr/local/bin/ecmpilot-anchor
sudo systemctl daemon-reload
```

For Compose, use the original project directory. Omit the second `-f` option for an unauthenticated setup.

```sh
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml down
```

Remove only ingress rules dedicated to this instance. Once no other router or endpoint depends on the key, retire configuration, extra key copies and old images according to your retention policy.

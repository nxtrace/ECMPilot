# Self-host ECMPilot Anchor

ECMPilot Anchor keeps a TCP connection open to help preserve an upstream port mapping. It runs on a Linux server you control. Application traffic goes directly to the service. There is no public relay or shared server.

## Do you need an anchor?

Start with [standard selection](cgnat.md#nat-types). A dedicated public IPv4 or a stable mapping after reconnects usually needs no server. Consider anchoring only when the same local port gets different public mappings and a live connection may preserve one.

The router needs ECMPilot v1.1.0 or later with anchoring enabled for an individual target. Kits through v1.0.1 lack this feature. No address or NAT type automatically enables it.

| Where to run | What to install |
| --- | --- |
| OpenWrt / ImmortalWrt | [Router kit](../install.md). Start with one authorized IPv4 TCP service in observation mode. |
| Linux server | Choose the [installer](#install-anchor), [standalone binary](#server-files) or [Docker Compose](#docker-compose). Use only one method per listener. |
| Service host | Keep the existing address and port. To test reuse on that IP, add two separate listeners there with permission. |

Two ports on one IP test only that IP. Testing across addresses requires independent listeners on different IPs. Use a direct path that preserves the client source address. A reverse proxy may expose only its own address.

[CGNAT / Anchor agent pack](../development/ai.md#cgnat) · [TCP mapping check](cgnat.md#tcp-check)

<a id="install-anchor"></a>

## Install with systemd

Use an authorized Linux amd64 or arm64 host running systemd 247 or newer. You need Bash, curl, OpenSSL, sha256sum, ss and flock. Keep a separate management connection. Before changing anything, back up existing units, configuration and credentials.

The installer creates two authenticated listeners sharing one dedicated key. Replace all example addresses below.

| Setting | Example | Meaning |
| --- | --- | --- |
| `--allow` | `198.51.100.8/32` | Client public egress seen by the server. Use narrow CIDRs, separated by commas. |
| `--listen-ip` | `192.0.2.30` | IPv4 assigned to this host. The installer defaults to all local IPv4 addresses. |
| `--public-ip` | `203.0.113.30` | Address the router can reach, possibly translated by the cloud provider. |
| `--port` / `--check-port` | `34125` / `34126` | Separate TCP ports for the anchor and second echo. Leave all service ports unchanged. |

Limit both the cloud security group and the host firewall to the authorized client egress. Keep existing rules and management access. The installer leaves those policies alone. With cloud NAT, map both ports and enter the actual public endpoints on the router.

Confirm the key fingerprint and script digest through a trusted channel. The command downloads into a private temporary directory and verifies the signature before running the script. Prefer a regular account with sudo. The same command works on root-only hosts. Return to the printed directory for management commands.

<!-- anchor-install -->[Copy the verified installation command](https://ecmpilot.nxtrace.org/en/guide/anchor-server#install-anchor)

Choose **Install → both** and enter the addresses above for your network. The installer checks the pinned RSA key, signed manifest and executable digest. It generates or reuses `/etc/ecmpilot-anchor/anchor.key`. Check both instances for `local_auth=ok`. This proves local authentication only. The installer adds the local test source as a single /32.

For unattended setup, use the verified script **instead of** the menu. As root, omit `sudo` from management commands. For separate hosts, select `--instance anchor` on the first and `--instance check` on the second. Securely provision the first key to the second before installation and add `--key-file /root/anchor.key` there.

```sh
sudo bash ./install-anchor.sh install --non-interactive --version 1.2.0 \
  --allow 198.51.100.8/32 --public-ip 203.0.113.30 --listen-ip 192.0.2.30
```

<a id="openwrt-check"></a>

## Connect OpenWrt and check the mapping

1. On OpenWrt, create `/etc/ecmp-optimizer/anchor-keys` as root, mode `0700`. Through a trusted encrypted channel transfer the same key as `/etc/ecmp-optimizer/anchor-keys/site_a.key`, a root-owned regular file with mode `0600`. Enter only `site_a` in LuCI. Keep the key out of chat, logs, UCI, command arguments and source control.
2. In **Services → ECMPilot → Targets**, edit one permitted target. Select **Observe**, explicitly enable upstream NAT anchoring and choose **ECMPilot Anchor**. Use `203.0.113.30:34125` for the anchor and `203.0.113.30:34126` for the check, replacing the examples. Neither endpoint may coincide with an enabled service. The check must also differ from every enabled anchor.
3. Review and apply. Observe sends real probes but leaves new application connections on ordinary ports. Wait for an open anchor, then run the [manual TCP check](cgnat.md#tcp-check) in target details. Both listeners and the service must use the selected WAN.
4. All three matches only confirm the two tested endpoints for that interval. A mismatch means the mapping changed. Missing replies, local-only replies or a lost anchor leave the result unknown. Compare the service’s observations separately, then measure real handshake RTT, retries and fallback before expanding live selection. Disable anchoring on that target when it cannot preserve the mapping.

<a id="server-files"></a>

## Server downloads and manual deployment

Choose [Linux Anchor files](../download.md#anchor) by the **server’s** `uname -m`. Use `amd64` for x86_64, `arm64` for aarch64. The archive includes the static executable, systemd templates, both Compose methods and licenses. The bare binary suits an existing supervisor. Keep the router kit and server files separate.

Download the chosen file, `ecmpilot.rsa.pub`, `SHA256SUMS` and `SHA256SUMS.rsa.sig` from the same release. Run `sha256sum ecmpilot.rsa.pub` and compare the public key digest through an independent trusted channel before using it. The usign alternative pairs `SHA256SUMS.sig` with `ecmpilot.pub`.

<!-- anchor-rsa -->

For the archive, select the server architecture below. To verify only the standalone program, set `file` to its exact release filename before running the verification block.

```sh
arch=amd64
file="ECMPilot-Anchor-v1.2.0-linux-${arch}.tar.gz"
(
  set -eu
  openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS
  awk -v name="$file" '$2 == name && NF == 2 { print }' SHA256SUMS > selected.sha256
  test "$(wc -l < selected.sha256)" -eq 1
  sha256sum -c selected.sha256
)
```

Only unpack a verified archive in a new directory. Check the version before starting. For offline systemd installation, supply `--assets DIR` containing the signed manifest, RSA key, signature and matching **bare executable** alongside the verified installer.

```sh
tar -xzf "$file"
cd "ECMPilot-Anchor-v1.2.0-linux-${arch}"
./ecmpilot-anchor -version
```

For manual or Docker deployment, provision one dedicated key. On the first host only, generate it once in a private directory. Keep any existing key. The file holds 32 random bytes encoded as 64 hexadecimal digits, optionally followed by one newline.

```sh
(umask 077; set -C; openssl rand -hex 32 > anchor.key)
```

For a manual deployment, use a dedicated unprivileged account and a separate supervised process for each port. Run the second command in a different service unit. Use `chmod 0755` and the actual path when using the bare executable.

```sh
./ecmpilot-anchor -listen 192.0.2.30:34125 -allow 198.51.100.8/32 -key-file ./anchor.key
./ecmpilot-anchor -listen 192.0.2.30:34126 -allow 198.51.100.8/32 -key-file ./anchor.key
```

## Docker Compose

Use a Linux Docker host with the Compose plugin. The archive’s `compose.image.yaml` starts `anchor-a` and `anchor-b` with host networking and a read-only root. Do not run alongside another process using the same ports. The following assumes rootful Docker without user namespace remapping.

<!-- anchor-published -->
The pinned multi-platform image is `ghcr.io/nxtrace/ecmpilot-anchor:v1.2.0` for Linux amd64 and arm64. In the extracted directory prepare `anchor.key` as above. Set these values in a private `.env` file. The default binds are loopback-only. Include the local host /32 only when running local authentication checks.

```sh
ANCHOR_A_LISTEN=192.0.2.30:34125
ANCHOR_B_LISTEN=192.0.2.30:34126
ANCHOR_ALLOW=198.51.100.8/32,192.0.2.30/32
```

Mount the shared key read-only for UID 65532. Keep it out of `.env`. Confirm the resolved settings and pull the matching platform image before starting.

```sh
sudo chown 65532:65532 ./anchor.key
sudo chmod 0400 ./anchor.key
```

For Compose, use the following commands.

```sh
docker compose -f compose.image.yaml config --quiet &&
docker compose -f compose.image.yaml pull &&
docker compose -f compose.image.yaml up -d --no-build
docker compose -f compose.image.yaml logs --tail=20
```

On a split deployment, start only `anchor-a` or `anchor-b` on the corresponding host. Test locally with the actual bind addresses and ports, then run the OpenWrt check separately.

```sh
docker compose -f compose.image.yaml exec -T anchor-a /usr/local/bin/ecmpilot-anchor -check-local -key-file=/anchor.key -listen=192.0.2.30:34125
docker compose -f compose.image.yaml exec -T anchor-b /usr/local/bin/ecmpilot-anchor -check-local -key-file=/anchor.key -listen=192.0.2.30:34126
```

For plain Docker, use this alternative with the same key permissions. Set the local bind and allowed sources. On separate hosts, keep only the port for that host.

```sh
(
  set -eu
  image=ghcr.io/nxtrace/ecmpilot-anchor:v1.2.0
  bind=192.0.2.30
  allow=198.51.100.8/32,192.0.2.30/32
  docker pull "$image"
  for port in 34125 34126; do
    docker run -d --name "ecmpilot-anchor-$port" --network host \
      --user 65532:65532 --read-only --cap-drop ALL --security-opt no-new-privileges:true \
      --restart unless-stopped --ulimit nofile=8192:8192 \
      --mount "type=bind,src=$PWD/anchor.key,dst=/anchor.key,readonly" \
      "$image" -key-file=/anchor.key -allow="$allow" -listen="$bind:$port"
  done
)
```

For updates, verify and pin the new tag, retain the key and configuration, and recreate the containers with the original method. Check the name before removing a single container, for example `docker stop ecmpilot-anchor-34125 && docker rm ecmpilot-anchor-34125`.

<!-- /anchor-published -->

For a local image build, pair `compose.yaml` with `compose.auth.yaml` and supply `anchor.env` from the included example. Use separate projects, ports and settings for two instances. Do not start an unauthenticated base template on a public address.

<a id="maintenance"></a>

## Update, roll back or uninstall

Disable anchoring for affected targets first. Preserve the verified previous version, configuration, key and original firewall policy. Closing an anchor invalidates dependent measurements and may cause fallback on new connections.

For script-managed services, download and verify the new installer before updating. Select `anchor`, `check` or `both` to match the installation. Use `configure` to change the permitted egress after a public address change. Check status and logs independently.

```sh
sudo bash ./install-anchor.sh status --instance both --non-interactive
sudo bash ./install-anchor.sh logs --instance both --non-interactive
```

Choose **Update** from the menu or run the verified new script explicitly.

```sh
sudo bash ./install-anchor.sh update --instance both --non-interactive
```

On failure, check the old services, restore the matching previous program and configuration, then repeat both local and remote checks. For Docker, pin the previous verified image and restore the matching Compose project. Rotate keys on both listeners and OpenWrt together. The installer refuses to overwrite a different key.

Only for removal, choose **Uninstall** and confirm. To remove both managed services non-interactively, use the following command. It keeps the key.

```sh
sudo bash ./install-anchor.sh uninstall --instance both --non-interactive --yes
```

For Compose, run `docker compose -f compose.image.yaml down` in the original project. For a manual installation, stop just its managed processes. Remove only firewall exceptions you added for these instances. Retire secrets only after checking for other users.

<a id="advanced"></a>

## Advanced configuration

- The service name is `ecmpilot-anchor@<name>.service`. Use `anchor` for the anchor and `check` for the TCP check. Each instance has its own address and port. Use distinct TCP ports in 1024–65535.
- A bare program defaults to `127.0.0.1:34125` and permits `127.0.0.1/32`. Set `-allow` and `-key-file` explicitly. Authentication verifies both ends but does not encrypt the reply. An idle-only third-party listener cannot perform the echo check.
- Per instance, `-max-conns` defaults to 4096, `-max-per-ip` to 512. Reserve capacity for reconnects and shared egress. Router limits default to 256 total and 128 per WAN. More server slots do not change upstream NAT limits.
- `-stats-interval` defaults to `1m`. Use `0` to disable summaries. Monitor `active`, `peers`, `peak`, `cpu_ms`, `rss_kib`, file descriptors and kernel TCP memory separately. A negative RSS value means unavailable.

<a id="source"></a>

## Build from source

From the matching trusted source root, use Python 3 and Go 1.23 or newer with an empty output directory. Omit `--arch` to build both architectures. The local manifest checks file consistency only.

```sh
python3 -B packaging/anchor/build.py --arch amd64
cd out/anchor
sha256sum -c SHA256SUMS
```

## Troubleshooting

| Symptom | Check first |
| --- | --- |
| Signature or SHA-256 failure | Stop. Confirm the release, architecture, key fingerprint and file set. Do not skip verification. |
| Port in use or startup failure | Inspect the actual bind address, `ss -lnt`, systemd version and previous services. Leave the business port alone. |
| Local authentication succeeds, remote fails | Check client egress, cloud translation, security group, firewall and host network. `denied` tracks rejected sources. |
| `handshake_errors` grows | Check both keys, owner, permissions and echo mode. Do not print the key. |
| `ip_limit` or `global_limit` grows | Check sharing, client count and connection budgets. Reduce the scope before raising limits. |
| Echoes match but the service differs | Compare the actual service’s IP and port. Test a listener on its IP or return to ordinary selection. |

[Router settings](cgnat.md#tcp-check) · [Mapping limitations](cgnat.md#nat-types)

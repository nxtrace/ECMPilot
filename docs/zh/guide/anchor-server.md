# 自托管 ECMPilot Anchor

ECMPilot Anchor 用空闲 TCP 连接尝试保持上游端口映射。它运行在你有权管理的 Linux 服务器上，业务仍然直连。项目不提供公共锚点。

## 是否需要锚点

独立公网 IPv4 或重连后公网映射稳定时，优先使用[普通优选](cgnat.md#nat-types)。同一源端口重连后映射常变、空闲连接又可能保住映射时，再考虑部署。

路由器需使用 ECMPilot v1.1.0 或更高版本。v1.0.1 及更早版本不含锚定。锚定默认关闭，检测到共享地址或 NAT 类型也不会自动启用。

| 在哪里运行 | 安装内容 |
| --- | --- |
| OpenWrt / ImmortalWrt | [路由器套件](../install.md)。先选一个获准探测的 IPv4 TCP 目标，使用观察模式。 |
| Linux 服务器 | [安装脚本](#install-anchor)、[独立程序](#server-files)、[Docker Compose](#docker-compose) 三选一。 |
| 业务主机 | 保留原业务地址和端口。验证同 IP 复用时，可获准后在该机另开两处监听。 |

同 IP 双端口只验证该 IP。验证跨 IP 复用，需在不同 IP 上部署独立监听服务。使用保留客户端源地址的直达路径，经过反向代理可能只能看到代理地址。

[CGNAT / Anchor AI 资料包](../development/ai.md#cgnat) · [TCP 映射自检](cgnat.md#tcp-check)

<a id="install-anchor"></a>

## 脚本安装

在获准使用的 Linux `amd64` 或 `arm64` 主机上操作。需要 systemd 247 或更新版、Bash、`curl`、OpenSSL、`sha256sum`、`ss` 和 `flock`。保留独立管理连接，先备份已有服务、配置和密钥。

脚本默认创建两个认证监听实例，共用一份专用密钥。下表地址均为示例，须按实际网络替换。

| 参数 | 示例 | 填写内容 |
| --- | --- | --- |
| `--allow` | `198.51.100.8/32` | 服务器实际看到的客户端公网出口。尽量只允许单个出口，多个地址或网段用逗号分隔。 |
| `--listen-ip` | `192.0.2.30` | 服务器本机持有的 IPv4。脚本默认监听本机全部 IPv4。 |
| `--public-ip` | `203.0.113.30` | 路由器可达的公网地址。云主机经过映射时可与监听地址不同。 |
| `--port` / `--check-port` | `34125` / `34126` | 锚点与第二回显各用一个 TCP 端口，保留原业务端口。 |

云安全组与主机防火墙都只向获准的客户端出口放行这两个端口，保留原有规则和管理入口。脚本不会改动防火墙。云主机有地址转换时，分别映射两端口，路由器填写实际公网端点。

先从独立可信渠道核对公钥指纹和脚本摘要。命令在私有临时目录下载，验签通过后才执行。优先使用普通用户，执行时会调用 `sudo`。仅有 root 的主机可用同一命令。后续管理需进入输出的脚本目录。

<!-- anchor-install -->[复制官网校验命令](https://ecmpilot.nxtrace.org/zh/guide/anchor-server#install-anchor)

菜单选择 **安装 > both**，按上表填写。脚本核对内置 RSA 公钥指纹、清单签名及程序摘要，生成或复用 `/etc/ecmpilot-anchor/anchor.key`。两个实例均显示 `local_auth=ok` 表示本机认证通过，公网可达性需另查。脚本会为本机自检额外允许一个 `/32` 来源。

非交互安装可直接使用验过的脚本，无需再运行菜单。下文的管理命令在 root 环境省略 `sudo`。分机时主机一选 `--instance anchor`，主机二选 `--instance check`。先安全传递同一密钥，主机二安装时增加 `--key-file /root/anchor.key`。

```sh
sudo bash ./install-anchor.sh install --non-interactive --version 1.5.1 \
  --allow 198.51.100.8/32 --public-ip 203.0.113.30 --listen-ip 192.0.2.30
```

<a id="openwrt-check"></a>

## OpenWrt 连接与自检

1. 在 OpenWrt 以 root 创建 `/etc/ecmp-optimizer/anchor-keys`，目录权限 `0700`。经可信加密通道将同一密钥存为 `/etc/ecmp-optimizer/anchor-keys/site_a.key`，使用 root 所有的普通文件，权限 `0600`。LuCI 只填 `site_a`。密钥内容不得放入聊天、日志、UCI、命令参数或代码仓库。
2. 进入 **服务 > ECMPilot > 目标管理** 编辑一个获准目标，选择 **观察** 模式。
3. 手动开启 **上游 NAT 锚定**，锚定模式选择 **ECMPilot Anchor**。锚定端点与自检端点示例为 `203.0.113.30:34125` 和 `203.0.113.30:34126`，须按实际替换。两端均不得与启用的业务端点重复，自检端点还需避开所有启用的锚点。
4. 核对后应用。观察会真实探测，新业务仍走普通端口。等待锚点已连接，在目标详情手动发起 [TCP 自检](cgnat.md#tcp-check)。两处回显和业务均需走选定出口。
5. 3 次一致只说明这两个端点在该时段复用映射。任一次不同表示有变化。缺少应答、仅返回非公网地址或锚点丢失时结论未知。单独核对业务端记录，少量试用优选后比较实际握手 RTT、重传及回退。无法保持业务映射时关闭该目标锚定。

<a id="server-files"></a>

## 下载中心与手动部署

按**服务器**的 `uname -m` 选择 [Linux 锚定服务文件](../download.md#anchor)。x86_64 选 `amd64`，aarch64 选 `arm64`。压缩包包含静态程序、systemd 模板、两种 Compose 配置与许可证。已有进程管理器可选独立程序。路由器安装包与服务器文件分开保存。

从同一版本下载所选文件、`ecmpilot.rsa.pub`、`SHA256SUMS` 和 `SHA256SUMS.rsa.sig`。先执行 `sha256sum ecmpilot.rsa.pub`，从独立可信渠道核对公钥摘要。使用 `usign` 时，改用 `SHA256SUMS.sig` 和 `ecmpilot.pub` 这一组。

<!-- anchor-rsa -->

下面校验服务器压缩包，按实际架构改值。只验证独立程序时，在验签前把 `file` 换成发布页上对应的完整文件名。

```sh
arch=amd64
file="ECMPilot-Anchor-v1.5.1-linux-${arch}.tar.gz"
(
  set -eu
  openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS
  awk -v name="$file" '$2 == name && NF == 2 { print }' SHA256SUMS > selected.sha256
  test "$(wc -l < selected.sha256)" -eq 1
  sha256sum -c selected.sha256
)
```

验签和摘要均通过后才在空目录解包，启动前核对版本。离线安装可给已验证的脚本加 `--assets DIR`，目录内放清单、RSA 公钥、签名和对应架构的**独立程序**。

```sh
tar -xzf "$file"
cd "ECMPilot-Anchor-v1.5.1-linux-${arch}"
./ecmpilot-anchor -version
```

手动与 Docker 部署均需准备专用密钥。在首台主机的私有目录中只生成一次。已有密钥时保留原文件。密钥为 32 字节随机值，以 64 位十六进制文本保存，末尾可有一个换行。

```sh
(umask 077; set -C; openssl rand -hex 32 > anchor.key)
```

手动部署使用独立的非特权账户，每个端口分别托管一个进程。第二条命令在另一服务单元运行。使用独立程序时先设置 `chmod 0755`，并替换成实际路径。

```sh
./ecmpilot-anchor -listen 192.0.2.30:34125 -allow 198.51.100.8/32 -key-file ./anchor.key
./ecmpilot-anchor -listen 192.0.2.30:34126 -allow 198.51.100.8/32 -key-file ./anchor.key
```

## Docker Compose

使用 Linux Docker 主机与 Compose 插件。包内 `compose.image.yaml` 通过主机网络启动 `anchor-a` 和 `anchor-b`，容器根文件系统只读。同一端口不能与其他服务共用。以下示例适用于未启用用户命名空间重映射的 rootful Docker。

<!-- anchor-published -->
多架构镜像固定为 `ghcr.io/nxtrace/ecmpilot-anchor:v1.5.1`，支持 Linux amd64 和 arm64。在解压目录按上节准备 `anchor.key`。默认仅监听回环地址，按实际情况在私有的 `.env` 文件中填写以下内容。只有进行本机认证自检时才增加本机 /32 来源。

```sh
ANCHOR_A_LISTEN=192.0.2.30:34125
ANCHOR_B_LISTEN=192.0.2.30:34126
ANCHOR_ALLOW=198.51.100.8/32,192.0.2.30/32
```

共享密钥由 UID 65532 只读挂载，`.env` 中不写密钥。先核对配置并拉取对应平台镜像。

```sh
sudo chown 65532:65532 ./anchor.key
sudo chmod 0400 ./anchor.key
```

使用 Compose 时执行以下命令。

```sh
docker compose -f compose.image.yaml config --quiet &&
docker compose -f compose.image.yaml pull &&
docker compose -f compose.image.yaml up -d --no-build
docker compose -f compose.image.yaml logs --tail=20
```

分机时在对应主机只启动 `anchor-a` 或 `anchor-b`。本机认证检查填写实际监听地址和端口，之后另做 OpenWrt 自检。

```sh
docker compose -f compose.image.yaml exec -T anchor-a /usr/local/bin/ecmpilot-anchor -check-local -key-file=/anchor.key -listen=192.0.2.30:34125
docker compose -f compose.image.yaml exec -T anchor-b /usr/local/bin/ecmpilot-anchor -check-local -key-file=/anchor.key -listen=192.0.2.30:34126
```

也可直接用 Docker，和 Compose 二选一。沿用上面的密钥权限，按实际修改监听地址和允许来源。分机时每台只保留对应端口。

```sh
(
  set -eu
  image=ghcr.io/nxtrace/ecmpilot-anchor:v1.5.1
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

更新时核对并固定新版标签，保留原配置和密钥，按原方式重建容器。单独移除时先核对容器名，例如 `docker stop ecmpilot-anchor-34125 && docker rm ecmpilot-anchor-34125`。

<!-- /anchor-published -->

本机构建镜像时，配合使用 `compose.yaml`、`compose.auth.yaml` 及由示例填写的 `anchor.env`。双实例需分开设置项目名、端口和配置。不要在公网单独启动无认证的基础模板。

<a id="maintenance"></a>

## 更新、回退与卸载

先停用受影响目标的锚定，保留验过的旧版本、配置、密钥和原防火墙策略。锚点关闭会使关联测量失效，新连接可能回退。

脚本管理的服务更新前先下载并核验新脚本。按实际安装选择 `anchor`、`check` 或 `both`。公网出口变化后用 `configure` 更新允许来源。状态和日志可单独查看。

```sh
sudo bash ./install-anchor.sh status --instance both --non-interactive
sudo bash ./install-anchor.sh logs --instance both --non-interactive
```

在菜单选择 **更新**，或显式执行已核验的新脚本。

```sh
sudo bash ./install-anchor.sh update --instance both --non-interactive
```

失败时先核对旧服务，按需恢复配套的旧版程序与配置，重做本机和远端检查。Docker 恢复原项目配置与已核验的旧镜像。轮换密钥时两个监听实例和 OpenWrt 同步更新。脚本会拒绝用不同密钥覆盖旧文件。

仅在卸载时选择 **卸载** 并确认。下列非交互命令移除两个受管实例，保留密钥。

```sh
sudo bash ./install-anchor.sh uninstall --instance both --non-interactive --yes
```

Compose 版回到原项目执行 `docker compose -f compose.image.yaml down`。手动部署只停用相应进程。撤销仅为这些实例添加的防火墙规则。确认密钥无其他使用方后再按保留策略清理。

<a id="advanced"></a>

## 高级配置

- 服务名为 `ecmpilot-anchor@<实例名>.service`。锚点实例为 `anchor`，自检实例为 `check`，可分别配置地址和端口。选择互不重复的 TCP 端口，范围 1024–65535。
- 独立程序默认监听 `127.0.0.1:34125`，只允许 `127.0.0.1/32`。显式设置 `-allow` 和 `-key-file`。认证验证双方身份，回显内容未加密。第三方纯空闲监听服务不支持回显自检。
- 每实例 `-max-conns` 默认 4096，`-max-per-ip` 默认 512。为共享出口和重连保留余量。路由器默认整机 256、每出口 128。增加服务端容量不会提高上游 NAT 限额。
- `-stats-interval` 默认 `1m`，设为 `0` 可关闭定期统计。分别观察 `active`、`peers`、`peak`、`cpu_ms`、`rss_kib`、文件描述符和内核 TCP 内存。RSS 为负表示无法获取。

<a id="source"></a>

## 源码编译

在对应版本的可信源码根目录执行。使用 Python 3、Go 1.23 或更新版，输出目录需为空。省略 `--arch` 可同时构建两种架构。本地清单只能核对文件一致性。

```sh
python3 -B packaging/anchor/build.py --arch amd64
cd out/anchor
sha256sum -c SHA256SUMS
```

## 故障排查

| 现象 | 优先检查 |
| --- | --- |
| 签名或摘要不符 | 停止。核对版本、架构、公钥指纹与文件，保留验签。 |
| 端口占用或启动失败 | 检查实际监听地址、`ss -lnt`、systemd 版本和旧服务，保留业务端口。 |
| 本机认证成功，公网不通 | 核对客户端实际出口、云端映射、安全组、防火墙及主机网络。`denied` 表示来源被拒。 |
| `handshake_errors` 增长 | 核对双方密钥、属主、权限与回显模式，不打印密钥。 |
| `ip_limit` 或 `global_limit` 增长 | 核对共享出口、客户端数量和连接预算，先缩小范围。 |
| 两处回显端点映射一致，业务不同 | 核对业务实际 IP 和端口，可在其 IP 另设监听，或恢复普通优选。 |

[路由器配置](cgnat.md#tcp-check) · [映射限制](cgnat.md#nat-types)

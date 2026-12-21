# 自托管 ECMPilot Anchor

ECMPilot Anchor 是独立的 Linux TCP 服务。它接受空闲连接，也可在同一连接上回显客户端的公网 IPv4 和端口。服务不转发业务，不主动拨号，不需要数据库或 Web 后台。项目不提供公共锚点。路由器无需安装本章的服务器程序。

**实验版本。** 当前使用开发分支源码单独构建，v1.0.1 下载页没有这些压缩包。先核对[适用条件和 TCP 自检](cgnat.md#tcp-check)。

## 选择部署位置

| 场景 | 选址和限制 |
| --- | --- |
| 业务主机有管理权限 | 同一个公网 IPv4 单独监听 TCP 34125。业务保留原端口。适合验证只按目的 IP 复用的网络 |
| 多个目标共用独立 VPS | 选直达、长期稳定、允许空闲 TCP 的服务器。先测试跨 IP 复用，再逐目标开启。服务器延迟影响预热，不在业务转发路径上 |
| 自有第三方空闲监听器 | 选「空闲连接」模式。监听器必须允许长时间空闲且无需首包，只能看到健康状态。避免 HTTP、SSH 横幅、TLS 握手超时和持续推送数据的服务 |

自检需要**另一个 ECMPilot Anchor 回显端点**，例如 `192.0.2.31:34126`。可在第二台服务器重复部署，或在同一主机使用独立的服务单元、配置文件和监听端口。同机不同端口的结论只对该 IP 有意义。两端使用相同认证设置。锚点、自检端点、业务端点三者不能重复。

使用直达监听或保留客户端源地址的网络。普通反向代理、连接复用网关和部分四层负载均衡会让回显看到代理地址。确认路由器到两端的出站线路一致。优先使用具有稳定公网地址的 Linux 主机。

## 构建与校验

在可信源码根目录使用 Python 3 和 Go 1.23 或更新版本。构建机可与服务器分离。服务器只需要与架构匹配的静态程序和一种进程管理方式。下例在同一台 amd64 Linux 主机上构建并解包。ARM64 改用 `arch=arm64`。可给脚本加 `--arch arm64` 或 `--arch amd64` 只构建一个包。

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

输出文件为 `ECMPilot-Anchor-v<版本>-linux-<架构>.tar.gz`，与路由器安装套件分开。构建目录需为空。本地清单只能检查文件是否一致。下载正式发布产物时，先通过独立渠道核实公钥指纹和签名清单，再核对文件摘要。开发包的版本字段沿用源码版本号，不能据此认定已发布。

## 监听和防火墙

先用本地回环检查程序能否启动。按 Ctrl+C 退出。

```sh
./ecmpilot-anchor -listen 127.0.0.1:34125 -allow 127.0.0.1/32 -stats-interval 15s
```

以下地址均为示例。`ANCHOR_LISTEN` 填服务器实际持有的本机 IPv4，云主机做端口映射时用本地绑定地址。路由器填写客户端可达的公网端点。`ANCHOR_ALLOW` 填服务端实际看到的出口公网地址或规范 CIDR，多个来源用逗号分隔。

```sh
umask 077
cp -n anchor.env.example anchor.env
```

以下示例使用单个出口。请按实际地址编辑 `anchor.env`。

```sh
ANCHOR_LISTEN=192.0.2.30:34125
ANCHOR_ALLOW=198.51.100.8/32
ANCHOR_MAX_CONNS=4096
ANCHOR_MAX_PER_IP=512
ANCHOR_STATS_INTERVAL=1m
```

在云安全组和现有主机防火墙中仅允许所需来源访问该 TCP 端口。核对其他宽泛的允许规则，保留管理入口。以下例子仅适用于已启用 UFW、默认拒绝入站的主机。自检端点独立放行。

```sh
sudo ufw allow proto tcp from 198.51.100.8/32 to 192.0.2.30 port 34125
```

共享公网 IP 背后可能还有其他用户，单靠白名单不能区分他们。优先启用认证。动态出口变化时同步更新允许列表。不要开放全网匿名监听。

## Linux 与 systemd

在解压目录操作。模板通过动态用户运行，文件描述符上限为 8192。已有部署先备份程序、服务文件、配置和密钥。

```sh
sudo install -d -m 0700 /etc/ecmpilot-anchor
sudo install -m 0755 ecmpilot-anchor /usr/local/bin/ecmpilot-anchor
sudo install -m 0644 ecmpilot-anchor.service /etc/systemd/system/
sudo install -m 0600 anchor.env /etc/ecmpilot-anchor/anchor.env
```

### 可选认证

两端点和路由器使用同一份独立随机密钥。首次生成一次，第二台服务器使用安全管理通道传入同一文件。启用下列认证配置需要支持 [LoadCredential](https://www.freedesktop.org/software/systemd/man/latest/systemd.exec.html#LoadCredential=) 的 systemd 及 [凭据目录](https://www.freedesktop.org/software/systemd/man/latest/systemd.unit.html#Specifiers) 支持。启动时由 `/usr/bin/install` 在每个单元独立的运行目录中写入权限为 `0400` 的密钥副本。停用该单元会移除其副本，其他实例可继续运行。

```sh
sudo sh -eu -c 'umask 077; set -C; openssl rand -hex 32 > /etc/ecmpilot-anchor/anchor.key'
sudo install -d -m 0755 /etc/systemd/system/ecmpilot-anchor.service.d
sudo install -m 0644 auth.conf.example /etc/systemd/system/ecmpilot-anchor.service.d/auth.conf
```

在 OpenWrt 上用管理员权限创建 `/etc/ecmp-optimizer/anchor-keys`，目录模式 `0700`。经可信加密通道将同一密钥写为 `site_a.key`，使用普通文件，权限 `0400` 或 `0600`。文件内容为 32 字节随机值的 64 位十六进制文本，允许一个末尾换行。目标中只填 `site_a`。不要把密钥内容写入 UCI、命令参数、工单或 Git。

回显模式在短时限内完成挑战应答，双方用预共享密钥验证对端。网络仍能看到连接元数据，回显本身没有加密。启用认证的监听器不兼容纯空闲客户端。未启用认证时可省略密钥和认证配置。

### 启动与日志

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now ecmpilot-anchor.service
sudo systemctl status ecmpilot-anchor.service --no-pager
sudo journalctl -u ecmpilot-anchor.service -n 20 --no-pager
```

修改 `anchor.env` 后需重启服务。修改单元或认证配置后先执行 `systemctl daemon-reload`。启动失败先查绑定地址是否存在、端口占用、凭据文件权限、白名单和日志。

## Docker Compose

与 systemd 二选一。在 Linux 上使用带 Compose 插件的 Docker，在对应架构的解压目录操作。模板从 `scratch` 构建，使用非特权 UID 65532、只读根文件系统和 [主机网络](https://docs.docker.com/engine/network/drivers/host/)。端口由主机防火墙控制，无需发布容器端口。

不启用认证时使用基础配置。

```sh
docker compose --env-file anchor.env -f compose.yaml config -q
docker compose --env-file anchor.env -f compose.yaml up -d --build
docker compose --env-file anchor.env -f compose.yaml logs --tail 20
```

启用认证时直接使用以下配置，跳过上一组启动命令。先执行 `sudo install -d -m 0700 /etc/ecmpilot-anchor`，按「可选认证」生成或安全传入同一密钥。仅需密钥文件，无需安装 systemd 单元。命令适用于未做用户命名空间重映射的 Linux Docker，其他环境按容器实际 UID 调整文件所有者。绑定文件只读，构建上下文排除了密钥。

```sh
sudo install -o 65532 -g 65532 -m 0400 /etc/ecmpilot-anchor/anchor.key ./anchor.key
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml config -q
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml up -d --build
```

在同一主机运行第二个端点时，使用不同的项目名、单独目录和环境文件，并改监听端口。不要让两个实例绑定同一个地址和端口。

## 容量规划与监控

- `-listen` 默认 `127.0.0.1:34125`，`-allow` 默认 `127.0.0.1/32`。仅接受 IPv4 TCP。`-max-conns` 默认 4096，`-max-per-ip` 默认 512，均可调且须为正整数。
- 先合计所有路由器实际可能指向此实例的并发上限，再预留重连和自检空间。同一公网地址下有 4 台路由器、每台最多 128 条时，单 IP 已可能达到 512 条。服务器限额不会增加运营商分配的公网端口数。
- 每条连接消耗一个服务端 FD、内核 TCP 内存和应用会话。让 FD 上限高于总连接数并为系统服务留余量。先小批量实测 RSS、内核内存和 CPU，无统一最低内存承诺。
- `-stats-interval` 默认 `1m`，`0` 停止周期日志。`active`、`peers`、`peak` 分别为活动连接、当前来源 IPv4 数和峰值。`accepted`、`replies`、`denied`、`global_limit`、`ip_limit`、`accept_errors`、`handshake_errors`、`unexpected_data`、`read_errors` 为进程累计值。纯空闲客户端不会增加回显数。`cpu_ms` 为累计 CPU 时间，`rss_kib` 为当前进程常驻内存，读取失败为负值。另看 `goroutines` 和系统 TCP 内存。
- 认证或回显超时、额外数据、重置及保活失败会释放会话。服务器保活空闲 90 秒，间隔 30 秒，最多 3 次未应答。未认证的空闲连接可一直占用额度，必须限制来源与容量。

```sh
ss -lnt 'sport = :34125'
ss -Hnt state established 'sport = :34125' | wc -l
ss -tm 'sport = :34125'
```

`ip_limit` 增长时先确认是否共享出口。`handshake_errors` 增长时核对双方认证、密钥及监听模式。`active` 正常只能证明连接存活，仍需[验证业务复用和 RTT](cgnat.md)。

## 升级、轮换与卸载

先在路由器停用依赖此实例的锚定或安排维护窗口。服务端退出会使原测量失效，未发放库存会撤下，新连接可回退。保留原二进制和配置，验签后替换程序并重启，或在新包目录用相同项目名重新构建容器。密钥轮换需同步两端监听器和路由器，使用新的密钥文件名，重新启用后再做自检。异常时恢复原版本和配套配置。

卸载 systemd 版时，只删除本实例安装的文件。

```sh
sudo systemctl disable --now ecmpilot-anchor.service
sudo rm -f /etc/systemd/system/ecmpilot-anchor.service.d/auth.conf
sudo rm -f /etc/systemd/system/ecmpilot-anchor.service /usr/local/bin/ecmpilot-anchor
sudo systemctl daemon-reload
```

Compose 版在原项目目录执行。无认证部署省略第二个 `-f` 选项。

```sh
docker compose --env-file anchor.env -f compose.yaml -f compose.auth.yaml down
```

撤销仅为本实例添加的入口规则。确认其他端点和路由器不再使用这些密钥后，按本地保留策略移除配置、密钥副本和旧镜像。

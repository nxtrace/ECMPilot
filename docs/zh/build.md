# 源码构建

[English](../build.md) · [许可和对应源码](../../NOTICE.md) · [安装](install.md)

使用独立 Linux 构建机。参考环境为 Go 1.27.5、Node.js 24、npm 11、Python 3.12、Git、OpenSSL 3 和 GNU tar。安装 C 工具链、CMake、Meson、Ninja、pkg-config、OpenSSL 和 zlib 开发包、curl、zstd、fakeroot。Ubuntu 包名见工作流。Go 模块声明最低 Go 1.23，使用标准库和本地管理模块。

检出对应版本的干净源码，或按签名清单验证后解压 `ECMPilot-v1.6.0-source.tar.gz`。在项目根目录执行命令。签名密钥保存在源码树以外的新目录。

```sh
set -eu
umask 077
work=$(mktemp -d)
tools/host-tools.sh "$work/host"
export PATH="$work/host:$PATH"
export GOTOOLCHAIN=local GOWORK=off CGO_ENABLED=0
go -C packages/ecmp-optimizer test ./...
go -C packages/luci-app-ecmp-optimizer/rpc test ./...
(
    cd packages/luci-app-ecmp-optimizer-next
    npm ci --ignore-scripts --no-audit --no-fund
    npm run build
)
tools/make-keys.sh "$work/keys"
python3 tools/build.py --keys "$work/keys" --out "$work/packages"
(
    cd "$work/packages/x86_64"
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
    sha256sum -c SHA256SUMS
    apk --no-network --keys-dir "$PWD" --repositories-file /dev/null verify ./*.apk
)
```

`tools/host-tools.sh` 校验 apk-tools 3.0.5 和 usign 的源码包哈希后编译。离线构建可提前把脚本中指定的两个压缩包放入 `$work/host`。完整发行源码在 `vendor/npm` 附带对应 npm 库归档，构建机使用的 esbuild 平台可执行文件另备。离线时按锁文件核验各归档和平台包，预填 npm 缓存，再用 `npm ci --offline` 安装。上方普通流程会访问公开软件源。

仅构建核心时可跳过 Node.js 步骤，给 `tools/build.py` 增加 `--core-only`。`--format ipk` 或 `--format apk` 可限制格式。默认架构为 `x86_64`。构建和发布命令均加上 `--arch all`，可同时生成 x86_64 和四种[实验性 ARM64 套件](compatibility.md)。每次构建使用空输出目录。非 root 打包 APK 时通过 fakeroot 设置文件属主。

## 发行

在仅包含待发布源码的干净 Git 工作树中完成双格式构建，沿用同一终端执行以下命令。

```sh
python3 tools/release.py --packages "$work/packages" --keys "$work/keys" --out "$work/release"
(
    cd "$work/release"
    usign -V -p ecmpilot.pub -m SHA256SUMS -x SHA256SUMS.sig
    openssl dgst -sha256 -verify ecmpilot.rsa.pub -signature SHA256SUMS.rsa.sig SHA256SUMS
    sha256sum -c SHA256SUMS
    sha256sum ecmpilot.pub ecmpilot.rsa.pub
)
```

发行工具同时构建两个 Linux 架构的 Anchor 独立程序与压缩包，安装脚本固定该版 RSA 公钥摘要。usign 和 OpenSSL 验证同一份清单。镜像由[独立工作流](../../.github/workflows/anchor-image.yml)读取已验签的程序打包。

路由器签名套件包含自动升级脚本和 `packaging/rollback-keys` 中的历史公钥指纹。正式发布后，`node tools/docs/release.mjs` 在核对发行清单及安装器后追加本版指纹。将该文件与官网更新清单一并提交，保留旧记录以支持跨版本回退。

发行工具按 Git 跟踪清单收集源码，逐个对照 `package-lock.json` 核验依赖。可用 `--npm-cache /path/to/vendor/npm` 复用已核验的 npm 归档。私钥单独保存，禁止写入安装包、源码、CI 产物和日志。本机构建使用自己的签名，安装前通过可信渠道核实公钥指纹。

Go 构建移除本地路径及版本库信息。默认包时间戳为 1767225600。比较构建时保持工具版本、源码和 `SOURCE_DATE_EPOCH` 一致。更换密钥会改变签名、公钥以及带签名的归档。可以比较 IPK 原始字节，核对已验签 APK 的 `apk adbdump` 内容标识，或直接比较解包后的文件。

[工作流](../../.github/workflows/ci.yml)在推送和拉取请求时检查。完整套件的版本标签必须与 `VERSION` 一致。[LuCI 1.0.0-r2](development/changes.md) 使用单独的 `luci-v1.0.0-r2` 标签构建，仅更新原版面板。每次构建单独生成签名密钥，仅将公开材料放入发行草稿。人工发布前核对公钥指纹、对应源码、校验清单、安装包和发行说明。每个版本单独确认信任。

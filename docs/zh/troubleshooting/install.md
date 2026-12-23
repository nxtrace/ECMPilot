# 安装失败或菜单缺失

保留旧包，按[安装前检查](../start/preflight.md)核对设备。确认问题出在验签、依赖安装还是 LuCI 菜单。

## 本地核对

```sh
cat /etc/openwrt_release
uname -r
df -h / /tmp
```

- **架构或内核不匹配**：对照[支持范围](../compatibility.md)核查系统、内核与 `DISTRIB_ARCH`。ARM 设备不能使用 `x86_64` 文件，内核模块需要固件对应的软件源。
- **25.12 验签失败**：原版上传器会拒绝陌生 APK 公钥。请使用[签名套件](../install.md)和临时密钥目录。指纹或摘要不符时重新取得可信文件，保留验签。
- **菜单缺失或只读**：仅安装核心时没有菜单。双包安装后重新登录，检查 `ubus call luci.ecmp_optimizer snapshot`。只读时核对版本和权限。仅核心和面板均已安装 `1.0.0-r1` 时，才可使用[面板更新包](../download.md#panel-update)。

## 恢复与确认

全新安装默认停用。添加目标，开启服务并[等待启动](../start/first-target.md)。升级失败时恢复[旧签名包](../start/upgrade.md)。

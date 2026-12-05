# TOSHIBA e-STUDIO2803AM — macOS 原生 CUPS 驱动

把 2803AM 的 GDI 打印协议做成 macOS 原生 CUPS 驱动：不依赖 Windows、不共享打印、不桥接。

```
PDF / 图片 → cupsfilter → CUPS raster → rastertoestudio → PJL + JBIG-1 → socket://<IP>:9100
```

## ✅ 先读：验证状态与来源

**2026-12-05 已在真机出纸验证通过。** 目标设备经 SNMP 识别为
**TOSHIBA e-STUDIO2303AM**（与 2803AM 同平台、共用官方驱动包）。
用本项目的 `rastertoestudio` 把测试 PDF 编成 PJL + JBIG-1 数据流，经 `socket://IP:9100`
发送后，设备成功打印出测试页（A4 / 600dpi / 1 页）。数据流的本地校验为：
`prncheck` 1 页 4961×7016、60925 字节、DOTCOUNT 一致、0 失败。

仍需说明的边界：

- 验证对象是 **2303AM**，不是 2803AM 本体；2803AM 未做真机出纸。
- 已验证：A4 / 600dpi / 单页 / 黑白；A3 双面 / 长边装订（2026-12-05，真机出纸确认）。
- 未覆盖：多份叠加双面、短边装订、旁路纸盒、特殊介质。
- 同机发 PostScript 测试页时，设备提示设置纸张类型（Generic PS PPD 与设备纸型不匹配），
  已取消；这不影响本项目的 PJL+JBIG 路径。
- 协议（`PJL 信封 + JBIG-1 位图`）逆向自同平台的 **e-STUDIO2323AM / 2823AM** 实体 Windows 驱动抓包，
  由开源项目 [`Tuteng-1/e-studio2323am-cups-driver`](https://github.com/Tuteng-1/e-studio2323am-cups-driver)
  完成，许可为 GPL-2.0-or-later。本项目是其**衍生作品**，沿用协议实现与代码，
  补上 2803AM / 2303AM 的 PPD、脚本和验证流程。

东芝官方只为 2303AM/2803AM 提供 Windows GDI 驱动，没有 macOS 驱动；因此本驱动属于
互操作性逆向实现，**不提供任何担保**。打印前请确认纸张与纸盒设置，避免浪费耗材。

`TOSHIBA`、`e-STUDIO` 是各自权利人的商标；本项目与 TOSHIBA TEC 无隶属或背书关系。
仓库内不含任何东芝的二进制、源代码或文档。

> 文中出现的 `192.0.2.10` 是 RFC 5737 文档示例地址，不是真实设备；使用时替换成你自己的打印机 IP。

## 目录

| 路径 | 说明 |
|---|---|
| `src/rastertoestudio.c` | CUPS filter：raster → PJL + JBIG |
| `src/estudio_jbig.c/.h` | JBIG 编码封装（含 `DOTCOUNT`） |
| `third_party/jbigkit/` | jbigkit 2.1，GPL-2.0-or-later，含 `ESTUDIO_KEEP_SDE_ZEROS` 本地开关 |
| `ppd/eSTUDIO2803AM.ppd` | 打印机描述：A4/A3/Letter 等纸型、纸盒、介质、省墨、平滑 |
| `ppd/eSTUDIO2303AM.ppd` | 同平台 2303AM 的 PPD（已真机验证的机型） |
| `tools/prncheck.c` | 打印流校验器：解码 + `DOTCOUNT` + 重编码逐字节比对 |
| `tools/mkraster.c` | 生成测试用 CUPS raster |
| `tools/checkopts.sh` | PPD 选项 → PJL 行映射自测 |
| `tools/replay.py` | 抓包位图 → raster 重放 → 与原始打印流逐字节比对 |
| `tools/mkpdf.py` | 生成测试 PDF |
| `scripts/estudioctl.sh` | 打印机管理 CLI（安装/添加/改端口/测试页/删除/卸载） |
| `scripts/install.sh` | 安装脚本封装 |
| `scripts/build-pkg.sh` | 生成 `.pkg` 安装包 |
| `scripts/pkg-postinstall.sh` | 安装包的安装后脚本（建队列、设默认） |
| `TOSHIBA-eSTUDIO2303AM-mac-driver.pkg` | 可直接双击安装的 macOS 安装包（在 [Releases](https://github.com/LJ7782/estudio2303am-mac-driver/releases/latest) 下载，不进 Git 仓） |
| `scripts/build-app.sh` | 打包「eSTUDIO 打印机管理.app」 |
| `app/main.applescript` | 图形界面源码（只调用 `estudioctl.sh`） |
| `docs/protocol-notes.md` | 协议笔记（含验证状态说明） |
| `docs/capture-guide.md` | Windows 端抓包与验证指南 |

## 构建与自测

需要 macOS + Xcode Command Line Tools + CUPS 头文件（`cups-config`）。

```sh
make                  # 编译 filter
make check            # 校验 PPD 结构
make test             # 合成 raster → filter → 解码/DOTCOUNT/重编码校验
make test-options     # PPD 选项 → PJL 行 / 纸张尺寸 / 多份结构映射
make test-pdf         # 真实 PDF → cgpdftoraster → filter
make test-appctl      # 打印机管理 CLI 自测（无需 root）
make test-appui       # 界面自测（无需 root）
```

以下命令需要你自己的 2803AM 抓包（见 `docs/capture-guide.md`），本仓库不含抓包样本：

```sh
make test-capture     # 用你自己的 .prn 做逐字节回归
make test-replay      # 抓包位图重放，逐字节比对
```

## 安装

### 方式一：安装包（推荐，已真机验证的 2303AM）

从 [Releases](https://github.com/LJ7782/estudio2303am-mac-driver/releases/latest) 下载 `TOSHIBA-eSTUDIO2303AM-mac-driver.pkg`，双击，按提示输入管理员密码即可。它会：

1. 把 filter 装到 `/usr/libexec/cups/filter/rastertoestudio`（root:wheel, 755）
2. 把 PPD 装到 `/Library/Printers/PPDs/Contents/Resources/eSTUDIO2303AM.ppd`
3. 重启 CUPS 加载 filter，建立 `eSTUDIO2303AM` 队列（`socket://192.0.2.10:9100`）并设为默认

包未签名，首次安装若被 Gatekeeper 拦截：右键点击 `.pkg` →「打开」，
或在「系统设置 → 隐私与安全性」中点「仍要打开」。

想自己打包（需要已编译出 `rastertoestudio`）：

```sh
sudo ./scripts/build-pkg.sh        # 产出 TOSHIBA-eSTUDIO2303AM-mac-driver.pkg
```

**改打印机 IP**：默认是 `192.0.2.10`。装前可在终端用环境变量覆盖：

```sh
sudo env ESTUDIO_PRINTER_IP=192.0.2.10 installer -pkg TOSHIBA-eSTUDIO2303AM-mac-driver.pkg -target /
```

装完想改 IP：`sudo lpadmin -p eSTUDIO2303AM -v socket://新IP:9100`。

**卸载**：

```sh
sudo lpadmin -x eSTUDIO2303AM
sudo rm -f /usr/libexec/cups/filter/rastertoestudio \
           /Library/Printers/PPDs/Contents/Resources/eSTUDIO2303AM.ppd
```

### 方式二：命令行

```sh
sudo make install                                       # 只装驱动
sudo ./scripts/install.sh --queue 192.0.2.10       # 装驱动 + 建 socket 队列
```

如果你手上的机器实际是 **2303AM**（先用 `snmpwalk -v2c -c public <IP> 1.3.6.1.2.1.1.1.0`
确认），用 2303AM 的 PPD：

```sh
sudo cp rastertoestudio /usr/libexec/cups/filter/
sudo cp ppd/eSTUDIO2303AM.ppd /Library/Printers/PPDs/Contents/Resources/
sudo lpadmin -p eSTUDIO2303AM -E -v socket://192.0.2.10:9100 \
  -P /Library/Printers/PPDs/Contents/Resources/eSTUDIO2303AM.ppd
sudo lpadmin -d eSTUDIO2303AM
```

然后 `lp -d eSTUDIO2303AM /path/to/file.pdf` 即可打印。

> CUPS 会以 root 运行 filter，因此 `/usr/libexec/cups/filter/rastertoestudio` 的属主必须是
> `root:wheel`、权限 755。直接把工作区里的 filter 路径写进 PPD 会被 CUPS 判为
> 「不安全权限」并拒绝执行（已实测）。

手动等价操作（2803AM）：

```sh
sudo lpadmin -p eSTUDIO2803AM -E -v socket://192.0.2.10:9100 \
  -P /Library/Printers/PPDs/Contents/Resources/eSTUDIO2803AM.ppd
```

图形界面（可选）：

```sh
make app
open "app/build/eSTUDIO 打印机管理.app"
```

> `.pkg` 只安装 filter 和 PPD；管理 app 在源码包的 `app/build/` 里（`make app` 生成），
> 需手动拷到「应用程序」文件夹。

## 设置打印机

Windows 上「打印首选项」里的项目在这里分成两处：

- **临时设置**（本次打印）：应用里 ⌘P → 打印机选项 → 纸张 / 介质来源 / 介质类型 / 双面 / 省墨 / 平滑。
  「双面」也可以直接用打印对话框「布局」页的「双面」勾选框（macOS 读的是 PPD 的 `Duplex`）。
- **持久默认值**：用管理 app 的「打印设置」菜单，或下面的 `lpoptions` 命令。

设备自身的配置（碳粉余量、网络、纸盒登记、计数器）在浏览器打开 `http://192.0.2.10/`（TopAccess）。

管理 app 的「打印设置」会读取当前默认值，让你逐项选纸张、纸盒、介质、双面、省墨、平滑，
保存后一次写入。等价命令行：

```sh
scripts/estudioctl.sh get-options eSTUDIO2303AM       # 查看当前默认值
scripts/estudioctl.sh set-options eSTUDIO2303AM PageSize=A3 InputSlot=Tray2
```

`set-options` 对取值做白名单校验，非法值整批拒绝；它是用户级设置，不需要管理员密码。
某项没设过时 `get-options` 会回落到 PPD 默认值。打印对话框里的临时选择仍会覆盖默认值。

注意：`Resolution` 只有 600dpi 有效，选别的值 filter 会告警并忽略。

双面的三个取值：`None`（单面，默认）、`DuplexNoTumble`（长边装订，像书）、
`DuplexTumble`（短边装订，像便签本）。选了双面时 filter 下发 `DUPLEX=ON` 与
`BINDING=LONGEDGE|SHORTEDGE`；单面时保持抓包原样 `DUPLEX=OFF`。

```sh
scripts/estudioctl.sh set-options eSTUDIO2303AM Duplex=DuplexNoTumble   # 默认双面（长边）
scripts/estudioctl.sh set-options eSTUDIO2303AM Duplex=None             # 恢复单面
```

卸载：

```sh
sudo make uninstall
# 或
sudo ./scripts/estudioctl.sh uninstall-driver --remove-queues
```

## 调试

```sh
ESTUDIO_DEBUG=1 ./rastertoestudio 1 user title 1 "PageSize=A4" page.raster > out.prn
./tools/prncheck out.prn --pbm /tmp/bands
```

`ESTUDIO_DEBUG=1` 会往 stderr 打印每页 raster 尺寸、JBIG 字节数和黑点数；
CUPS 把 filter 的 stderr 写入 `/var/log/cups/error_log`。

## 许可

- `src/`、`ppd/`、`tools/`、`scripts/`、`app/`、本文档：**GPL-2.0-or-later**（见 `LICENSE`）
- `third_party/jbigkit/`：Markus Kuhn 的 jbigkit 2.1，**GPL-2.0-or-later**（见其 `COPYING`）
- 上游协议与实现：`Tuteng-1/e-studio2323am-cups-driver`，GPL-2.0-or-later

之所以采用 GPL：filter 静态链接 jbigkit，编译产物属于 GPL 派生作品。

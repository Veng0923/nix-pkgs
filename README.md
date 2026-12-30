# nix-pkgs

Veng0923 的自定义 Nix 包集合：**nixpkgs 里没有、又确实要用的包**集中放这里，
以 flake overlay 的形式供个人配置仓库（[nixos-config](https://github.com/Veng0923/nixos-config)）消费。

当前包含：

| 包 | 说明 |
|----|------|
| `bennu-bin` | Bennu 文件管理器（Rust + Iced）的预编译发行包，照 AUR 的 `bennu-bin` 转写 |
| `winc-bin` | Winc 代码编辑器（Rust + 自研 CPUI 工具包）的预编译发行包，照上游 release 的 Arch 包转写 |
| `navop-bin` | Navop 一体化远程工作台（数据库 / SSH / SFTP / 终端 / 远程桌面 / 监控 / AI）的预编译发行包，照 AUR 的 `navop-bin` 转写；**x86_64 与 aarch64 双架构** |
| `lamco-rdp-server-bin` | lamco-rdp-server（Wayland 原生 RDP 服务端，BUSL-1.1）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |
| `shotori-bin` | Shotori（Wayland 原生截图工具：标注 / 贴图 / 长截图 / 本地 OCR）的预编译发行包，照 AUR 的 `shotori-bin` 转写；**x86_64 与 aarch64 双架构** |
| `transom-bin` | Transom（GTK4/libadwaita + FreeRDP 3 的 RDP 客户端，原生 Wayland、剪贴板支持图片/文件）的预编译发行包，照上游 release 的 AppImage 包装；**x86_64 与 aarch64 双架构** |
| `openxplorer-bin` | OpenXplorer（Windows 11 文件资源管理器风格的 GTK 4 文件管理器，AGPL-3.0-only）的预编译发行包，照上游 release 的 Debian 包转写（2.1.10 起上游不再发 Arch 包） |
| `kuku-remote-lite-bin` | KuKu Remote Lite（Rust + cpui 的纯 CPU 渲染轻量远程桌面主控 / 被控端，无需 GTK / WebKitGTK，glibc ≥ 2.28，AGPL-3.0-only）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |
| `openidea-bin` | OpenIDEA（Rust + Tauri 2 / GTK 3 / WebKitGTK 4.1 写的 IDE，IntelliJ IDEA 风格键位与工具窗口，Apache-2.0）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |
| `plinth-bin` | Plinth（纯 Rust 写、无 WebView 的本地优先 Markdown 编辑器，GPL-3.0-or-later）的预编译发行包，照上游 release 的 Arch 包转写；**x86_64 与 aarch64 双架构** |
| `apifox-bin` | Apifox（API 文档 / 调试 / Mock / 自动化测试一体化工具，**unfree**）的 Linux 预编译包，照官网 `latest.zip` 里的 AppImage 用 `appimageTools.wrapType2` 包装；**x86_64 与 aarch64 双架构** |
| `clion-bin` | CLion（JetBrains 的 C/C++ IDE，**unfree**）的官方 Linux tarball 预编译包：nixpkgs 的 `clion` 卡在 2026.2.4.1 且被标 knownVulnerabilities（CVE-2026-111497 / CVE-2026-114938），这里直接取最新 2026.3.x，**保留 tarball 自带的 JBR 与 .NET runtime**（修复就在这两者里）；**x86_64 与 aarch64 双架构** |
| `ironrdp-viewer-bin` | IronRDP Viewer（Devolutions 的 Rust RDP 实现里带窗口的 RDP 客户端，winit + softbuffer 软件渲染，无需 GPU / GTK）的预编译包，照上游 release 的 Linux tar.gz 转写；**x86_64 与 aarch64 双架构** |
| `pure-clash-bin` | Pure Clash（Rust + Zed GPUI 写的轻量原生 Mihomo 桌面客户端，GPL-3.0，随包 1.19.34 内核与离线 Geo 数据）的预编译发行包，照上游 release 的 Debian 包转写 |
| `clashlite-bin` | Clash Lite（Rust + NSH/GTK4 写的轻量桌面代理客户端，内置 Concord 内核与离线 Geo 数据，PolyForm Noncommercial 1.0.0 **unfree**）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |
| `skwir-bin` | Skwir（Rust + Zed GPUI 写的文件管理器，Apache-2.0；内置全部 helper、skwird、随包库与字体）的完整预编译包，照上游 release 的 `skwir-<版本>-linux-<arch>.tar.zst` 转写；**x86_64 与 aarch64 双架构** |
| `scoria-bin` | Scoria（Rust + GPUI 写的本地知识库，直接打开 Obsidian vault：同目录、同 `.obsidian` 配置、同 Markdown / canvas / bases，无导入转换，MIT）的预编译发行包，照上游 release 的 Linux tar.gz 转写；vault 的 Git 同步与「默认应用打开」需要外部 `git` / `xdg-open`，已在 wrapper 里前置 |
| `opensidian-bin` | Opensidian（Rust + Tauri 2 / GTK 3 / WebKitGTK 4.1 写的 vault 兼容 Markdown 笔记应用，图谱 / canvas / 社区插件，直接打开 Obsidian vault，GPL-3.0-or-later，**glibc ≥ 2.43**）的预编译发行包，照上游 release 的 Debian 包转写；**x86_64 与 aarch64 双架构** |

## 结构

```
flake.nix            # 导出 overlays.default，以及 packages.x86_64-linux / packages.aarch64-linux
pkgs/<包名>.nix      # 一个文件一个包
update.sh            # 把各包的 version/sha256 升到上游最新 release（navop-bin / lamco-rdp-server-bin / shotori-bin / transom-bin / kuku-remote-lite-bin / openidea-bin / plinth-bin / apifox-bin / clion-bin / ironrdp-viewer-bin / clashlite-bin / skwir-bin / opensidian-bin 各含两个架构；其余为单 x86_64 资产）
.trellis/            # 任务记录（prd/design/implement 三件套），本地态文件已在 .trellis/.gitignore 里忽略
```

只放包定义，不放任何主机或用户配置；NixOS 的接线在 `nixos-config` 里。

## 消费

```nix
inputs.nix-pkgs = {
  url = "github:Veng0923/nix-pkgs";
  inputs.nixpkgs.follows = "nixpkgs";   # 复用消费方的 nixpkgs，避免求值两份
};

# 挂 overlay 之后包名直接可用（`bennu-bin`、`winc-bin`、`navop-bin`、`lamco-rdp-server-bin`、`shotori-bin`、`transom-bin`、`openxplorer-bin`、`kuku-remote-lite-bin`、`openidea-bin`、`plinth-bin`、`apifox-bin`、`clion-bin`、`ironrdp-viewer-bin`、`pure-clash-bin`、`clashlite-bin`、`skwir-bin`、`scoria-bin`、`opensidian-bin`）
modules = [ { nixpkgs.overlays = [ nix-pkgs.overlays.default ]; } ];
```

`navop-bin`、`lamco-rdp-server-bin`、`shotori-bin`、`transom-bin`、`kuku-remote-lite-bin`、`openidea-bin`、`plinth-bin`、`apifox-bin`、`clion-bin`、`ironrdp-viewer-bin`、`clashlite-bin`、`skwir-bin` 与 `opensidian-bin` 的包定义按宿主平台（`stdenv.hostPlatform`）自动选
x86_64 / aarch64 的资产，所以在 x86_64 与 aarch64 的 NixOS 配置里写同一个包名即可。

**unfree 提示**：`apifox-bin`、`clion-bin` 与 `clashlite-bin` 的 license 是 unfree（其余包都是自由软件），消费方的 nixpkgs 要开
`nixpkgs.config.allowUnfree = true`（或加 `allowUnfreePredicate`）；没开时求值阶段就会失败。

## 单独构建

```bash
nix build .#bennu-bin      # 只构建这个包，比整机 build 快得多
nix shell .#bennu-bin      # 临时试用
nix build .#winc-bin
nix build .#navop-bin      # 当前机器的架构
nix build .#lamco-rdp-server-bin
nix build .#shotori-bin
nix build .#transom-bin
nix build .#openxplorer-bin
nix build .#kuku-remote-lite-bin
nix build .#openidea-bin
nix build .#plinth-bin
NIXPKGS_ALLOW_UNFREE=1 nix build .#apifox-bin --impure  # apifox-bin 是 unfree，必须带这两个
NIXPKGS_ALLOW_UNFREE=1 nix build .#clion-bin --impure   # clion-bin 是 unfree，必须带这两个
nix build .#ironrdp-viewer-bin
nix build .#pure-clash-bin
NIXPKGS_ALLOW_UNFREE=1 nix build .#clashlite-bin --impure   # clashlite-bin 是 unfree，必须带这两个
nix build .#skwir-bin
nix build .#scoria-bin
nix build .#opensidian-bin
```

aarch64 入口单独导出（`packages.aarch64-linux.navop-bin`、`packages.aarch64-linux.lamco-rdp-server-bin`、`packages.aarch64-linux.shotori-bin`、`packages.aarch64-linux.transom-bin`、`packages.aarch64-linux.kuku-remote-lite-bin`、`packages.aarch64-linux.openidea-bin`、`packages.aarch64-linux.plinth-bin`、`packages.aarch64-linux.apifox-bin`、`packages.aarch64-linux.clion-bin`、`packages.aarch64-linux.ironrdp-viewer-bin`、`packages.aarch64-linux.clashlite-bin`、`packages.aarch64-linux.skwir-bin`、`packages.aarch64-linux.opensidian-bin`）：

```bash
nix build .#packages.aarch64-linux.navop-bin
nix build .#packages.aarch64-linux.lamco-rdp-server-bin   # 在 aarch64 机器上，或配了 remote builder / binfmt 时
nix build .#packages.aarch64-linux.shotori-bin            # 同上
nix build .#packages.aarch64-linux.transom-bin            # 同上
nix build .#packages.aarch64-linux.kuku-remote-lite-bin        # 同上
nix build .#packages.aarch64-linux.openidea-bin             # 同上
nix build .#packages.aarch64-linux.plinth-bin              # 同上
NIXPKGS_ALLOW_UNFREE=1 nix build .#packages.aarch64-linux.apifox-bin --impure  # 同上（unfree）
NIXPKGS_ALLOW_UNFREE=1 nix build .#packages.aarch64-linux.clion-bin --impure  # 同上（unfree）
nix build .#packages.aarch64-linux.ironrdp-viewer-bin          # 同上
NIXPKGS_ALLOW_UNFREE=1 nix build .#packages.aarch64-linux.clashlite-bin --impure  # 同上（unfree）
nix build .#packages.aarch64-linux.skwir-bin             # 同上
nix build .#packages.aarch64-linux.opensidian-bin       # 同上
```

`bennu-bin` / `winc-bin` / `openxplorer-bin` / `pure-clash-bin` / `scoria-bin` 上游只发 x86_64 资产，没有 aarch64 入口。

## 下载代理

除 `clion-bin`、`apifox-bin` 外，其余包的发布包都在 GitHub Releases 上、国内直连不通；
`clion-bin` 在 JetBrains 自己的下载站上（`download.jetbrains.com`，国内会 302 到
`download-cdn.clf.jetbrains.com.cn`，实测直连几十 MB/s，**不需要代理**）；`apifox-bin` 在官网的
`file-assets.apifox.com`（无版本号 latest.zip，有 IP 频率限制/验证码）。`pkgs/bennu-bin.nix`、
`pkgs/winc-bin.nix`、`pkgs/navop-bin.nix`、`pkgs/lamco-rdp-server-bin.nix`、`pkgs/shotori-bin.nix`、`pkgs/transom-bin.nix`、`pkgs/openxplorer-bin.nix`、`pkgs/kuku-remote-lite-bin.nix`、`pkgs/openidea-bin.nix`、`pkgs/plinth-bin.nix`、`pkgs/apifox-bin.nix`、`pkgs/clion-bin.nix`、`pkgs/ironrdp-viewer-bin.nix`、`pkgs/pure-clash-bin.nix`、`pkgs/clashlite-bin.nix`、`pkgs/skwir-bin.nix`、`pkgs/scoria-bin.nix` 与 `pkgs/opensidian-bin.nix` 里的 `src` 都是**手写的固定输出派生**（不是 `fetchurl`），
它把代理变量列在 `impureEnvVars` 里，所以只有对应包的那次下载会认这些变量——同一次构建里别的包看不到它们。

**默认不用代理**（包参数 `proxy` 的默认值是空串）：直连能通、或系统级已经走 TUN/透明代理时，
不该再叠一层代理。需要代理时由调用方**注入**，优先级（变量按包分开、`no_proxy` 同表透传）：

```
BENNU_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # bennu-bin
WINC_PROXY  > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # winc-bin
NAVOP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # navop-bin
LAMCO_RDP_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）   # lamco-rdp-server-bin
SHOTORI_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # shotori-bin
TRANSOM_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # transom-bin
OPENXPLORER_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连） # openxplorer-bin
KUKU_REMOTE_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连） # kuku-remote-lite-bin
OPENIDEA_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）    # openidea-bin
PLINTH_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # plinth-bin
APIFOX_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # apifox-bin
CLION_PROXY  > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # clion-bin
IRONRDP_VIEWER_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连） # ironrdp-viewer-bin
PURE_CLASH_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）    # pure-clash-bin
CLASHLITE_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）      # clashlite-bin
SKWIR_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）           # skwir-bin
SCORIA_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）       # scoria-bin
OPENSIDIAN_PROXY > proxy > https_proxy > all_proxy > 包参数 proxy 的默认值（空 = 直连）  # opensidian-bin
```

### 命令行注入（只影响对应的包）

> 前提：调用方的 `nix.settings.experimental-features` 里要有 `configurable-impure-env`，
> 否则 Nix 只会打一条 `Ignoring setting 'impure-env'` 然后丢弃设置。
> 目前的消费方（nixos-config）**没有**启用这个实验特性，所以实际改地址请走下面的「改包参数」。

```bash
sudo nixos-rebuild switch --flake .#kvm \
  --option impure-env "NAVOP_PROXY=socks5://127.0.0.1:1080"
# 其余同理，把变量名换成 BENNU_PROXY / WINC_PROXY / LAMCO_RDP_PROXY / SHOTORI_PROXY / TRANSOM_PROXY / OPENXPLORER_PROXY / KUKU_REMOTE_PROXY / OPENIDEA_PROXY / PLINTH_PROXY / APIFOX_PROXY / CLION_PROXY / IRONRDP_VIEWER_PROXY / PURE_CLASH_PROXY / CLASHLITE_PROXY / SKWIR_PROXY / SCORIA_PROXY / OPENSIDIAN_PROXY
```

`impure-env` 是 Nix 官方为「多用户安装 + FOD 下载 + 代理由构建时决定」提供的设置
（见 [conf-file 文档](https://nix.dev/manual/nix/latest/command-ref/conf-file.html)），
需要 `configurable-impure-env` 实验特性、且调用者在 `trusted-users` 里（root 满足）。
变量名必须是上面那一串之一，写别的（比如 `my_proxy=...`）会被静默忽略。

走 nix-daemon 时，这些变量由 **daemon** 在执行构建时收集，所以设置 daemon 的环境同样有效
（同样受上面那个实验特性约束）：

```nix
systemd.services.nix-daemon.environment.BENNU_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.WINC_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.NAVOP_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.LAMCO_RDP_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.SHOTORI_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.TRANSOM_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.OPENXPLORER_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.KUKU_REMOTE_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.OPENIDEA_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.PLINTH_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.APIFOX_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.CLION_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.IRONRDP_VIEWER_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.PURE_CLASH_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.CLASHLITE_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.SKWIR_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.SCORIA_PROXY = "socks5://127.0.0.1:1080";
systemd.services.nix-daemon.environment.OPENSIDIAN_PROXY = "socks5://127.0.0.1:1080";
```

### 改包参数（要改文件）

```nix
bennu-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # 用代理
bennu-bin.override { proxy = ""; }                          # 显式直连（与默认一致，写出来只为自证）
winc-bin.override { proxy = "socks5://127.0.0.1:1080"; }    # winc 同理
navop-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # navop 同理
lamco-rdp-server-bin.override { proxy = "socks5://127.0.0.1:1080"; }   # lamco-rdp-server 同理
shotori-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # shotori 同理
transom-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # transom 同理
openxplorer-bin.override { proxy = "socks5://127.0.0.1:1080"; }       # openxplorer 同理
kuku-remote-lite-bin.override { proxy = "socks5://127.0.0.1:1080"; }       # kuku-remote-lite 同理
openidea-bin.override { proxy = "socks5://127.0.0.1:1080"; }               # openidea 同理
plinth-bin.override { proxy = "socks5://127.0.0.1:1080"; }                 # plinth 同理
apifox-bin.override { proxy = "socks5://127.0.0.1:1080"; }                 # apifox 同理
clion-bin.override { proxy = "socks5://127.0.0.1:1080"; }                  # clion 同理（但直连 CN CDN 更快，见备注）
ironrdp-viewer-bin.override { proxy = "socks5://127.0.0.1:1080"; }         # ironrdp-viewer 同理
pure-clash-bin.override { proxy = "socks5://127.0.0.1:1080"; }         # pure-clash 同理
clashlite-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # clashlite 同理
skwir-bin.override { proxy = "socks5://127.0.0.1:1080"; }                # skwir 同理
scoria-bin.override { proxy = "socks5://127.0.0.1:1080"; }               # scoria 同理
opensidian-bin.override { proxy = "socks5://127.0.0.1:1080"; }           # opensidian 同理
```

## winc-bin 备注

- **内置 server 不进包**：`winc` 二进制里内嵌了 `winc-server`，需要时由它自己释放到
  `$HOME/.winc-server/<digest>/` 再执行。所以包里只有 `bin/winc` 与 `bin/winc-pty`，
  首次启动只要有可写的 `$HOME`（Nix store 只读不影响）。
- **别用应用内的「检查更新」**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **桌面入口已改写**：`.desktop`、Dolphin 服务菜单、Nemo 动作里的裸 `winc` 在构建时被改成
  store 绝对路径，不依赖登录环境的 `PATH`。
- **可选组件不打包**：Git 集成要系统里有 `git`，SSH 远程要 `openssh`，提权命令要 `polkit`，
  原生文件对话框要 `xdg-desktop-portal`，打开外链/目录要 `xdg-utils`；字体由系统 fontconfig 提供
  （对应 Arch 包里的 optdepends 与 `ttf-font`）。

## navop-bin 备注

- **单二进制 + 内嵌资源**：包内只有 `bin/navop`（186 MB / aarch64 209 MB，资源已内嵌）、
  `share/applications/navop.desktop`、hicolor 图标与 mime 定义；没有 `usr/lib`，也没有第二个可执行文件。
- **双架构**：上游每个 release 同时发 `navop_<版本>_amd64.deb` 与 `navop_<版本>_arm64.deb`，
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
- **别用应用内的「检查更新」**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **桌面入口与图标已修正**：`.desktop` 的 `Exec=navop %U` 改写成 store 绝对路径；
  上游把 512 图标放在笔误的 `hicolor/512x515/` 目录里，构建时按 PNG 实际宽高重命名到 `512x512`。
- **运行时会写用户级 desktop**：navop 启动后会注册文件关联，自己写
  `~/.local/share/applications/navop.desktop` 并调 `update-desktop-database`。
  上游二进制原本会把内嵌 desktop 模板的 `Exec=` 行替换成 `current_exe()`（带版本号的 store 路径），
  升级 / GC 后用户级文件仍指向旧路径、又优先于系统级 desktop，导致应用菜单打不开。
  构建时已改写内嵌模板，让用户级 desktop 的 `Exec` 保持裸 `navop`（从 `PATH` 启动当前版本）；
  包内的 `share/applications/navop.desktop` 仍是 store 绝对路径，由系统 profile 更新。
  包里的 dlopen 库（`libEGL` / wayland / arm64 的 `libvulkan`）通过 **RPATH** 提供、不用 wrapper，
  所以 `bin/navop` 保持为 ELF 本体。
  从旧版升级后，如果 `~/.local/share/applications/navop.desktop` 还是旧的 store 路径，
  先手动跑一次新版 `navop`（或删掉该文件）即可刷新；之后升级不再需要处理。
- **不打包 appindicator**：AUR 的依赖表列了 `libappindicator` / `libayatana-appindicator`，
  但两个架构的二进制里都没有引用（系统托盘走纯 Rust 的 `ksni`，D-Bus StatusNotifierItem），
  所以这里不引入它们。
- **可选组件不打包**：Git 集成要系统里有 `git`，SSH / SFTP 要 `openssh`，tmux 会话要 `tmux`，
  凭证库与密钥环要 D-Bus + Secret Service（gnome-keyring / kwallet），原生文件对话框要
  `xdg-desktop-portal`，字体由系统 fontconfig 提供，GPU 渲染要系统 `hardware.graphics` 的
  mesa / Vulkan 驱动；Oracle 支持要用户自备 Instant Client（`libclntsh`）。

## lamco-rdp-server-bin 备注

- **双架构**：上游每个 release 同时发 `lamco-rdp-server_<版本>-1_amd64.deb` 与 `_arm64.deb`，
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
  sha256 与上游 release 的 `SHA256SUMS` 一致。
- **许可证**：BUSL-1.1，nixpkgs 记为 unfree（`unfreeRedistributable`）——消费方的
  `nixpkgs.config.allowUnfree` 必须为 `true`，否则在求值期就报错；单机自用属于其免费范围。
- **包里内容**：`bin/lamco-rdp-server`、`bin/lamco-rdp-server-gui`、
  `lib/systemd/user/app-io.lamco.rdp-server.{service,socket}`、`share/applications`、
  `share/icons/hicolor/*`、metainfo。构建时把 unit 的 `ExecStart=/usr/bin/lamco-rdp-server`
  与 desktop 的 `Exec=lamco-rdp-server-gui` 改成 store 绝对路径，并补上上游仓库里的
  D-Bus 会话激活文件 `share/dbus-1/services/io.lamco.RdpServer.service`（deb 没带）。
- **PAM 与 /etc 不打包**：deb 里的 `etc/pam.d/lamco-rdp-server` 是 Debian 的 `@include common-auth`
  写法，NixOS 上不用它；由 NixOS 模块声明 `security.pam.services.lamco-rdp-server = {}` 生成
  `/etc/pam.d/lamco-rdp-server`（服务名与二进制里写死的 `lamco-rdp-server` 一致）。
- **运行时库**：DT_NEEDED 的 `libpam` / `libva`(-drm) / `libpipewire-0.3` / `libxkbcommon` /
  `libstdc++` 由 autoPatchelfHook 写进 RPATH；dlopen 的 `libEGL`（libglvnd）、wayland、
  `libopenh264`、vulkan-loader、libgbm、`libX11`/`libxcb`/`libXcursor`/`libXi`、`libdbus-1`
  走 `runtimeDependencies`；`/run/opengl-driver/lib`（NVIDIA 的 `libcuda` / `libnvidia-encode`、
  VA-API 驱动）走 `appendRunpaths`。不用 wrapper，`bin/lamco-rdp-server` 保持为 ELF 本体。
- **软件 H.264 靠运行时加载的 OpenH264**：包里带的是 nixpkgs 的 `openh264`（走 RPATH）；
  KVM 这类没有硬件 H.264 编码器的机器会回落到它，纯 CPU 编码。
- **用户级状态不进包**：`~/.config/lamco-rdp-server/`（config.toml、首次启动自签的
  cert.pem/key.pem）由服务端自己写；worker 用户级配置在 NixOS 的 `home/<用户>.nix` 或手工，不在这里。

## shotori-bin 备注

- **双架构**：上游每个 release 同时发 `shotori-v<版本>-x86_64.tar.gz` 与
  `shotori-v<版本>-aarch64.tar.gz`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 `SHA256SUMS` 一致）；`update.sh` 会一起重算。
- **包里内容**：`bin/shotori`（单一二进制，约 90MB，资源 / 托盘与通知图标已内嵌）、
  `share/applications/shotori.desktop`、`share/icons/hicolor/*/apps/shotori.{svg,png}`、
  `share/licenses/shotori/LICENSE`。构建时把 desktop 里裸的 `Exec=shotori tray` /
  `Exec=shotori gui` 与 `TryExec=shotori` 改成 store 绝对路径。
- **Wayland 专用**：要求支持 `zwlr-screencopy-v1` 与 `wlr-layer-shell-v1` 的合成器
  （niri / Hyprland / sway / river / labwc / Wayfire / KWin / COSMIC）；GNOME Mutter 与 X11 不支持。
- **运行时库**：DT_NEEDED 的 `libxcb` / `libxkbcommon`(-x11) / `libstdc++` / `libgcc_s`
  以及 aarch64 多出的 `libfreetype` 由 autoPatchelfHook 写进 RPATH；dlopen 的 `libwayland-client` /
  `libwayland-egl`、`libvulkan`、`libEGL`、`libdbus-1` 走 `runtimeDependencies`；
  `/run/opengl-driver/lib`（Vulkan ICD / 驱动）走 `appendRunpaths`。不用 wrapper，
  `bin/shotori` 保持为 ELF 本体。
- **OCR 模型不进包**：内置的 PP-OCRv6 模型由「`shotori ocr --download`」或设置页首次使用时
  下载到用户目录（约 31MB，SHA-256 校验），nixpkgs 里没有可预置的模型包；
  Nix store 只读不影响写入 `$HOME`。
- **可选组件不打包**：原生保存对话框要 `xdg-desktop-portal`（`export.auto_save = true` 时跳过），
  通知要通知守护进程（mako / dunst / swaync 等，可选），GPU 渲染要系统 `hardware.graphics`
  的 mesa / Vulkan 驱动，字体由系统 fontconfig 提供。
- **别用应用内的自更新**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。

## transom-bin 备注

- **双架构**：上游每个 release 同时发 `transom-linux-x86_64.AppImage` 与
  `transom-linux-aarch64.AppImage`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 `SHA256SUMS.txt` 一致）；`update.sh` 会一起重算。
- **AppImage 包装而不是解包重打包**：`appimageTools.wrapType2` 把 AppImage 解包后套一层
  `buildFHSEnv`（bwrap）运行，FreeRDP 3 与 GTK 运行时用 AppImage 自带的那套（不依赖系统 FreeRDP，
  也不依赖 `programs.appimage` 的 binfmt / `appimage-run`）。
- **包里内容**：`bin/transom`（指向 bwrap 包装脚本）、
  `share/applications/io.github.jm2.Transom.desktop`（`Exec` 改成 store 绝对路径，
  保留 `.rdp` / `rdp://` 关联与 `StartupWMClass`）、`share/icons/hicolor/*/apps/io.github.jm2.Transom.{svg,png}`、
  `share/mime/packages/io.github.jm2.Transom.xml`、`share/metainfo/`。AppDir 里那整棵 Adwaita 图标不搬。
- **只做 RDP**，没有 VNC/SSH/SPICE，也没有插件；界面是 GTK4/libadwaita。
- **目前是 0.1.x Alpha**（上游自己标的），发布节奏快；升级走 `update.sh` + `nix flake update nix-pkgs`。

## openxplorer-bin 备注

- **单架构**：上游早期 release 同时发 x86_64 的 Arch 包（`openxplorer-<版本>-1-x86_64.pkg.tar.zst`），
  但 2.1.10 起不再发 Arch 资产，只剩 Debian 包（`openxplorer_<版本>_all.deb`，虽然写着
  `Architecture: all`，内容仍只有 x86_64 二进制；另有 rpm / AppImage / Flatpak）。本仓库因此改取 deb
  （解包后把 `/opt/openxplorer/{bin,libexec}` 摊平到 `$out/bin`、`$out/libexec`），只有
  `packages.x86_64-linux.openxplorer-bin`，没有 aarch64 入口。
- **包里内容**：`bin/openxplorer`（GTK 4 主程序，约 46MB）、`bin/openxplorer-mount-share`（SMB
  持久挂载助手）、`bin/winspace` 与 `bin/winspace-mount-share`（上游兼容旧命令的符号链接）、
  `libexec/openxplorer-admin-delete`（管理员永久删除助手，见下）、
  `lib/systemd/user-environment-generators/60-openxplorer-file-dialogs`、
  `share/applications/io.winspace.Development.desktop`、
  `share/dbus-1/services/io.winspace.Development.service`、
  `share/xdg-desktop-portal/portals/io.winspace.Development.portal`、
  `share/polkit-1/actions/io.winspace.Development.policy`、hicolor 图标、metainfo、
  `share/swcatalog/xml/openxplorer.xml`、14 种语言的 `.mo` 翻译，以及上游随包携带的许可证
  （`share/doc/openxplorer`，含 LICENSE、Rust 依赖的许可证与版权说明）。
  Debian 的自更新助手 `openxplorer-install-update`（apt-get 包装）及其 polkit action / 规则模板
  在 NixOS 上用不了，构建时删掉。
- **路径改写**：desktop 里所有裸 `Exec=openxplorer` / `TryExec=openxplorer` 改成 store 绝对路径；
  D-Bus 会话激活文件的 `Exec=/usr/bin/openxplorer` 改成 store 绝对路径；polkit action 的
  `org.freedesktop.policykit.exec.path` 从 `/opt/openxplorer/libexec/openxplorer-admin-delete`
  改成 `$out/libexec/openxplorer-admin-delete`（见下一项）。
- **管理员删除助手与 polkit**：主程序用 `current_exe()` 找 `openxplorer-admin-delete`，候选路径是
  `<prefix>/libexec/<程序文件名>/openxplorer-admin-delete` 和 `<prefix>/libexec/openxplorer-admin-delete`。
  deb 已经把它直接放在 `libexec/` 下；`wrapGAppsHook4` 包装后实际可执行文件叫 `.openxplorer-wrapped`，
  第一候选不再匹配，但第二候选正好命中，不用挪文件，只需同步改写 polkit action 的 exec.path。
  要让 `admin://` 下「永久删除整个文件夹」可用，消费方需要 `security.polkit.enable = true`、把本包放进
  `environment.systemPackages`（polkit action 经系统 profile 的 `share/polkit-1/actions` 可见），并且
  `pkexec` 在 PATH 上（NixOS 的 polkit 提供）。
- **运行时库与 wrapper**：DT_NEEDED 的 `libgtk-4` / `libpango` / `libgdk_pixbuf` / `libcairo` /
  `libgraphene` / `libgio` / `libgobject` / `libglib` / `libgstpbutils` / `libgstreamer` /
  `libsoup-3` / `libsqlite3` / `libgcc_s` / `libm` / `libc` 由 autoPatchelfHook 写进 RPATH；
  GSettings schema、gdk-pixbuf loader、GIO 模块（dconf 与 gvfs）与 GStreamer 插件路径由
  `wrapGAppsHook4` 生成的包装器补齐（`bin/openxplorer` 是包装器，实际 ELF 是
  `bin/.openxplorer-wrapped`）；`gvfs` 已作为依赖打进运行时闭包，wrapper 的 `XDG_DATA_DIRS`
  也带上 `${gvfs}/share`。NixOS 侧要让 `smb://` / 回收站 / 设备列表正常工作，仍需
  `services.gvfs.enable = true`（由它接线 gvfsd 的 D-Bus 服务与 systemd 单元）。
- **别用应用内的自更新 / 检查更新装包**：主程序按可执行文件路径判断安装方式，`/nix/store/...`
  会被认成 `Unpackaged`，走不到 Debian 包的 `/opt/openxplorer` 自更新分支；包里也没有 Debian 的
  `openxplorer-install-update` 助手。应用会提示用系统包管理器或 GitHub Releases。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **两个上游硬编码 `/usr/bin` 的功能在 NixOS 上不可用**（可选功能，不影响主程序浏览文件）：
  - 「Show in folder」集成（`org.freedesktop.FileManager1`）：启用时写入的 D-Bus 服务文件与
    autostart 条目里硬编码 `Exec=/usr/bin/winspace --filemanager-service`，NixOS 没有该路径。
  - 「Set up network mount (SMB)」持久挂载助手：界面给出的命令硬编码
    `sudo /usr/bin/openxplorer-mount-share ...`，助手自身又调用 `/usr/bin/systemctl` 与 `/usr/bin/getent`；
    NixOS 上这些路径都不存在。`openxplorer-mount-share --help` 能跑，但按它建 systemd 单元的方式不适用。
    通过 GVfs 浏览 SMB 共享不依赖这个助手（装 `gvfs` 等即可）。
- **可选组件不打包**：手机（MTP）等要系统 gvfs 的对应后端并启用 `services.gvfs.enable`，记住 SMB 密码要
  Secret Service（gnome-keyring / keepassxc），设为默认文件管理器要 `xdg-utils`，终端要桌面终端，
  压缩包管理器要 `file-roller`，Share 的邮件 portal 要 `xdg-desktop-portal-gtk`，Details 里的音视频要
  GStreamer 的 base / good 插件包（包内只带 `gst-plugins-base`，`gst-plugins-good` 等需系统另装）；
  字体由系统 fontconfig 提供。Open and Save dialogs 的 opt-in 依赖
  `share/xdg-desktop-portal/portals/io.winspace.Development.portal` 与 systemd 用户环境生成器，
  需要系统 profile 合并 `share` / `lib/systemd/user-environment-generators` 后并在设置里手动开启。
- **许可证**：AGPL-3.0-only（自由软件，非 unfree）。

## kuku-remote-lite-bin 备注

- **双架构**：上游每个 release 同时发 `KuKu-Remote-Lite-linux-amd64.deb` 与
  `KuKu-Remote-Lite-linux-arm64.deb`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 `SHA256SUMS.txt` 一致）；`update.sh` 会一起重算。
- **Lite 版**：纯 CPU 渲染（cpui）的轻量版本，不依赖 GTK / WebKitGTK，既是主控也是被控端；
  上游标准版（Tauri 2 + GTK 3 / WebKitGTK）没有收进本仓库。
- **包里内容**：`bin/kuku-remote-lite`（单一 ELF，资源与界面已内嵌）、
  `share/applications/kuku-remote-lite.desktop`、
  `share/icons/hicolor/128x128/apps/kuku-remote-lite.png`、
  `share/icons/hicolor/scalable/apps/kuku-remote-lite.svg`。
  构建时把 desktop 里 Debian 的 `Exec=/usr/bin/kuku-remote-lite` 改成 store 绝对路径
  （`Icon` / `StartupWMClass` / `Categories` 原样保留）。
- **只打包桌面客户端**：上游 install.sh 还会另装静态的 `kuku-remote-agent`（无头服务器守护进程）
  与独立的 `kuku` CLI，它们不在 Debian 包里，因此本包只包含 Lite 客户端本身。
- **运行时库**：DT_NEEDED 只有 `libstdc++` / `libgcc_s` / glibc，由 autoPatchelfHook 写进 RPATH；
  二进制保持为 ELF 本体（上游会按 `current_exe` 定位自身，因此不用 wrapper）。
  dlopen 的 `libfontconfig` / `libpipewire-0.3` / `libva`(-drm) /
  `libavcodec`/`libavutil`（包内带 nixpkgs 的 `ffmpeg_8`，soname 与二进制搜索的 62/60 匹配） /
  `libwayland-client` / `libEGL` / `libGLESv2` / `libgbm` / `libX11`(-xcb) / `libxcb` /
  `libXext` / `libXfixes` / `libXcursor` / `libXi` / `libXtst` / `libxkbcommon`(-x11) /
  `libei` / `libopus` / `libpcsclite` 走 `runtimeDependencies`；
  `/run/opengl-driver/lib`（NVIDIA 的 `libcuda` / `libnvidia-encode`、VA-API 驱动）走
  `appendRunpaths`。
- **Wayland 与 X11**：Wayland 桌面采集 / 输入走 `xdg-desktop-portal` 的 ScreenCast 与
  RemoteDesktop（pipewire + libei）；X11 走 X11 采集与 XTest，运行时库已在闭包里。
- **可选组件不打包**：无头服务器守护进程 `kuku-remote-agent` 与独立 `kuku` CLI 不在 deb 里；
  屏幕采集 / 输入的 xdg-desktop-portal 后端、通知、字体、GPU 驱动由系统提供；
  剪贴板需要系统 `wl-clipboard`（Wayland）或 `xclip` / `xsel`（X11）；
  智能卡 PIV 功能需要系统 pcscd，远程音频虚拟麦克风需要 PulseAudio / pipewire-pulse 的
  `pactl` / `pacat`。
- **别用应用内自动更新**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。

## openidea-bin 备注

- **双架构**：上游每个 release 同时发 `OpenIDEA_<版本>_amd64.deb` 与 `OpenIDEA_<版本>_arm64.deb`，
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
  （上游另有 rpm / AppImage / tar.gz，本仓库取 FHS 布局的 deb。）
- **包里内容**：`bin/openidea`（Tauri 2 主程序，约 364MB，前端资源已内嵌；实际 ELF 是
  `wrapGAppsHook3` 包装后的 `bin/.openidea-wrapped`）、
  `lib/OpenIDEA/gstreamer-1.0/libgsttauriasset.so`（Tauri 的 `asset://` 媒体 GStreamer 插件，
  Tauri 运行时按 `current_exe` 的 `<prefix>/lib/OpenIDEA/gstreamer-1.0` 自动加入
  `GST_PLUGIN_PATH`，保持与上游 deb 相同的目录布局即可）、
  `share/applications/OpenIDEA.desktop`、hicolor 32 / 128 / 256@2 图标。
  构建时把 desktop 里裸的 `Exec=openidea` 与 `Exec=openidea --new-window`
  改成 store 绝对路径（`Icon` / `StartupWMClass` / `Categories` 原样保留）。
- **运行时库与 wrapper**：DT_NEEDED 的 `libgtk-3` / `libgdk-3` / `libgdk_pixbuf` / `libcairo` /
  `libglib` / `libgobject` / `libgio` / `libdbus-1` / `libwayland-client` / `libwebkit2gtk-4.1` /
  `libjavascriptcoregtk-4.1` / `libsoup-3` / `libgcc_s` 由 autoPatchelfHook 写进 RPATH；
  托盘用 dlopen 的 `libayatana-appindicator3.so.1` 走 `runtimeDependencies` 写进 RPATH；
  GSettings schema、gdk-pixbuf loader、GIO 模块与 GStreamer 插件路径由 `wrapGAppsHook3`
  生成的包装器补齐（`bin/openidea` 是包装器，实际 ELF 是 `bin/.openidea-wrapped`）。
- **别用应用内的检查更新 / 自动更新**：二进制由 Tauri bundler 打上了 Debian 包标记，但 Nix 下
  `/nix/store` 只读、也没有它期望的 dpkg / AppImage 安装布局，应用内自更新装不上。
  升级走 `update.sh` + `nix flake update nix-pkgs`。
- **可选组件不打包**：Git 集成要系统有 `git`，SSH / Remote Host 要 `openssh`，
  终端要桌面终端，JDK / Python / Node / 各语言工具链与调试器由项目或用户自备，
  打开外链/目录要 `xdg-utils`，原生文件对话框要 `xdg-desktop-portal`，字体由系统 fontconfig
  提供；音视频预览除包内的 asset 插件外，还需要系统安装 GStreamer 各插件包
  （`gst-plugins-good` / `bad` / `libav` 等）与 GPU 驱动。
- **许可证**：Apache-2.0（自由软件，非 unfree）。

## plinth-bin 备注

- **双架构**：上游每个 release 同时发 `plinth-<版本>-1-x86_64.pkg.tar.zst` 与
  `plinth-<版本>-1-aarch64.pkg.tar.zst`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256
  各自钉住（与上游 `SHA256SUMS` 一致）；`update.sh` 会一起重算。
  （上游另有 deb / rpm / AppImage，本仓库取 FHS 布局的 Arch 包。）
- **包里内容**：`bin/plinth`（纯 Rust 主程序，约 24MB，资源与字体排版/渲染全内嵌，无 WebView）、
  `bin/plinth-pty`（内置终端的辅助进程，主程序按 `current_exe` 在**同目录**查找它，所以这里
  不套 wrapper，保持 `bin/plinth` 为 ELF 本体）、
  `share/applications/plinth.desktop`、`share/applications/plinth-url-handler.desktop`
  （`plinth://` scheme）、`share/icons/hicolor/256x256/apps/plinth.png`、
  `share/licenses/plinth/{LICENSE,NOTICE}`，以及
  `share/plinth/file-manager/`（`configure` 脚本 + Dolphin 服务菜单 / Nemo 动作模板）。
- **路径改写**：desktop、Dolphin 服务菜单与 Nemo 动作模板里的裸 `Exec=plinth` 改成 store
  绝对路径，`%F` / `%u` / `%P` 参数原样保留；`Icon` / `MimeType` / `StartupWMClass` 不动。
- **文件管理器集成按用户开启**：主 desktop 由系统 profile 注册；Dolphin / Nemo 的右键菜单需要
  每个用户自己跑一次（例如通过系统 profile：
  `/run/current-system/sw/share/plinth/file-manager/configure enable dolphin files`，
  也可直接调用 store 里的脚本；Nemo 还支持 `folders` / `current-folder` / `all`）。脚本在
  `~/.local/share` 下建软链指向 store 里已改好绝对路径的模板，降级/卸载时可用 `disable` 取消。
- **运行时库**：DT_NEEDED 只有 glibc 与 `libgcc_s`（`plinth-pty` 另需 glibc 里的 `libutil`），
  由 autoPatchelfHook 写进 RPATH；dlopen 的 `libfontconfig` / `libX11`(-xcb) / `libxcb` /
  `libXcursor` / `libXi` / `libXrandr` / `libxkbcommon`(-x11) / `libwayland-client` 走
  `runtimeDependencies` 写进 RPATH。纯 CPU 渲染，不依赖 GTK / WebKitGTK / GL / Vulkan。
- **别用应用内的检查更新 / 自动更新**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **可选组件不打包**：字体由系统 fontconfig 提供（上游 Debian 包依赖 `fonts-dejavu-core`，
  建议系统装 DejaVu / Noto 字体）；内置终端需要系统有可用 shell（`/etc/shells` 或 `$SHELL`），
  Git 集成要 `git`，打开外链/目录要 `xdg-utils`，原生文件对话框要 `xdg-desktop-portal`，
  预览外部格式（PDF / DOCX 等）的辅助工具由上游或用户自备。
- **许可证**：GPL-3.0-or-later（自由软件，非 unfree；早期版本曾为 Apache-2.0，见包内 NOTICE）。

## apifox-bin 备注

- **双架构**：官网同时提供 `Apifox-linux-latest.zip`（x86_64，内含 `Apifox.AppImage`）与
  `Apifox-linux-arm64-latest.zip`（aarch64，内含 `Apifox-2.8.59-arm64.AppImage`），
  包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住；`update.sh` 会一起重算。
- **AppImage 包装**：用 `appimageTools.wrapType2` 把 AppImage 解包后套 `buildFHSEnv`（bwrap）运行，
  不依赖 NixOS 的 `programs.appimage` binfmt / `appimage-run`。AppDir 里自带的 6 个 `usr/lib` 库
  （appindicator / notify / Xss / Xtst 等）原样保留，其余 GTK / NSS / GStreamer 等由 FHS 环境提供。
- **包里内容**：`bin/apifox`（bwrap 包装脚本）、`share/applications/apifox.desktop`
  （`Exec` 改成 store 绝对路径，保留上游的 `--no-sandbox %U` 与 `StartupWMClass=Apifox`）、
  `share/icons/hicolor/*/apps/apifox.png`（16 到 1024 全套）。
- **版本号来源**：官网下载地址没有版本号（永远是 latest），版本号从包内 desktop 的
  `X-AppImage-Version`（以及 `resources/app.asar` 的 `package.json`）读到，当前为 `2.8.59`；
  `update.sh` 用 AUR `apifox-bin` 的版本号来判断是否有新版，再重新下载两个 latest.zip 更新哈希。
- **上游下载有反爬**：`file-assets.apifox.com` 对同一 IP 频繁请求会返回“Apifox 下载验证”的
  HTML 页面（验证码）而不是 zip。`update.sh` 在全量下载时若撞上验证页，会拿到 HTML 的哈希；
  遇到这种情况请用浏览器手动下载 zip 后 `sha256sum` 替换 `outputHash_x86_64` / `outputHash_aarch64`
  （或在干净的出口 IP / 代理下重新跑 `update.sh apifox-bin`）。
- **unfree**：Apifox 是闭源软件（`license = lib.licenses.unfree`），消费方要
  `nixpkgs.config.allowUnfree = true`；独立构建要 `NIXPKGS_ALLOW_UNFREE=1 nix build .#apifox-bin --impure`。
- **别用应用内的检查更新 / 自动更新**：Nix 下 store 只读，应用没法自装；升级走 `update.sh apifox-bin`
  + `nix flake update nix-pkgs`。

## clion-bin 备注

- **为什么自己打包**：nixpkgs 的 `clion` 只有 2026.2.4.1，且被标了两个 `knownVulnerabilities`：
  `CVE-2026-111497`（捆绑的 .NET runtime 里的 Brotli 解码器越界写，CVSS v4 AV:N/AC:L/PR:N/UI:N
  且 **CISA KEV 已在野利用**）与 `CVE-2026-114938`（JBR 里的 Oracle JDK CPU，CVSS 3.1 8.1）。
  2026.3.x 起 JetBrains 已把 .NET runtime 升到 10.0.14+、JBR 升到 25.0.5.1+ 修掉；但 nixpkgs 升不上去
  （2026.3.x 的 clion-radler 新增依赖已从 nixpkgs 删除的 `libsoup_2_4` / `webkitgtk_4_0`，且 CLion/Rider
  目前没有活跃维护者，见 <https://github.com/NixOS/nixpkgs/issues/590447>）。所以这里照官方 tarball 自己包。
- **双架构**：上游给 `CLion-<版本>.tar.gz`（x86_64）与 `CLion-<版本>-aarch64.tar.gz`，包内按
  `stdenv.hostPlatform` 选；两份 sha256 与 JetBrains 自己的 `.sha256` 文件一致，`update.sh` 会一起重算。
- **刻意不替换 tarball 自带的运行时**：nixpkgs 的 `clion` 会把 `jbr/` 换成 nixpkgs 的
  `jetbrains-jdk`、把 `plugins/clion-radler/DotFiles/linux-*/dotnet` 换成 nixpkgs 的
  `dotnetCorePackages.sdk_10_0`；本包**一个都不换**——修复就在 2026.3.x 自带的那套里
  （当前包内实测：JBR `25.0.5.1+1-b635.117`、.NET `10.0.15`），也就不用管 nixpkgs 那两套运行时。
- **包里动了什么**：
  1. `plugins/remote-dev-server/selfcontained` 删除（里面的 Xvfb 要 libpam / libaudit；nixpkgs 的
     jetbrains builder 也是同样处理）→ 远程开发（Gateway）后端不可用，其它功能不受影响；
  2. `plugins/clion-radler/DotFiles/ICorDebugMobile` 删除（Android 设备上的 .NET 调试代理，依赖
     Android 的 Bionic，桌面既跑不了也用不上）；
  3. 捆绑的 lldb / gdb 里那份 Python 3.12 的 `lib-dynload/*.so` 是按 OpenSSL 1.1 编译的，
     `patchelf --replace-needed` 把 `libssl.so.1.1 / libcrypto.so.1.1` 改成 `.so.3`（nixpkgs 的
     jetbrains shared-libs hook 同款处理）；
  4. `libjcef.so` 的 rpath 里的 `"."` 改成 `$ORIGIN`（否则 autoPatchelfHook 会把构建目录写进 rpath）；
  5. `bin/clion64.vmoptions` 末尾追加 `-Djna.library.path=...`（插件里的 JNA 用；FFM 那条走 wrapper
     的 `LD_LIBRARY_PATH`）；
  6. **重打两个「IDE 运行时自己解包」的压缩包**：`plugins/platform-daemon-plugin/jetbrainsd_linux_*.tar.gz`
     （`jetbrainsd` / `askpass`，即 `com.jetbrains.daemon` 那个常驻 daemon）与
     `plugins/fullLine/full-line-native-server-linux-*.zip`（`full-line-inference`，补全用的原生服务）。
     它们是通用发行版二进制，ELF interpreter 写死 `/lib64/ld-linux-x86-64.so.2`，NixOS 上没有这个
     路径 → 一启动就 ENOENT（`idea.log` 里是 DaemonClient 连续 10 次重试、`NonZeroExitCode(127)`）。
     installPhase 里解包 → `autoPatchelf`（改 interpreter 为 nixpkgs 的 ld.so、RPATH 补 glibc 等）→
     按**原文件名**打回去，运行时照旧解到 `~/.cache` 就能跑。
- **wrapper**：`bin/clion`（原生 launcher ELF）与 `bin/clion.sh` 都套 `wrapProgram`：PATH 前置
  coreutils / git / gnugrep / which 与包内 `jbr/bin`，`LD_LIBRARY_PATH` 前置 `e2fsprogs` /
  `libnotify` / `libsecret` / `udev`（CLion 平台核心用 FFM 加载的库）以及 `fontconfig` / `icu` /
  `openssl`（见下），`CLION_JDK` / `JDK_HOME` / `JAVA_HOME` 默认指向包内 `jbr`。
  `$out/bin/clion` 软链到 `bin/clion`；desktop 条目由 `makeDesktopItem` 生成
  （tarball 里没有 `.desktop`），`StartupWMClass=jetbrains-clion`。
- **必须走 `LD_LIBRARY_PATH` 的三样（踩过的坑，缺一个都启动不了）**：JBR 与 clion-radler 的 .NET
  后端用 `dlopen` 探这几个库，而它们都在 `DT_NEEDED` 里没有、JBR/lib 里也没有 `.note.dlopen` 段，
  `autoPatchelfHook` 既看不见也不会把 `runtimeDependencies` 写进共享库的 RPATH
  （那个只作用于可执行文件），所以只能由 wrapper 注入：
  - `fontconfig`：JBR 的 `libfontmanager.so` → `dlopen("libfontconfig.so.1")` 失败时，
    CLion 启动即抛 `java.lang.RuntimeException: Fontconfig head is null, check your fonts or fonts configuration`；
  - `icu`（icu4c 78）：.NET 后端 `Rider.Backend` 找不到 libicu 就 FailFast：
    `Couldn't find a valid ICU package installed on the system...`，进程 134 退出；
  - `openssl`：.NET 后端的 crypto 原生库探 OpenSSL，探不到报 `No usable version of libssl was found`。
  （nixpkgs 的 `clion` 不踩这些坑是因为它把 tarball 自带的 JBR / .NET 运行时换成了 nixpkgs 自己编译的
   `jetbrains-jdk` 与 `dotnetCorePackages.sdk_10_0`，那些的 rpath 里已经带了这些库。）
- **动态库**：tarball 自带的库（jbr/lib、bin/lldb 与 bin/gdb 的 python、libcef 等）优先，缺的那些由
  autoPatchelfHook 写进 RPATH：msalruntime 的 curl / openssl / gtk3 / webkitgtk_4_1 / libsoup_3 /
  libsecret / p11-kit / harfbuzz / pango / cairo / gdk-pixbuf，libcef 的 nss / nspr / alsa-lib / udev，
  libawt_xawt 的 libXtst，捆绑 Python 的 libxcrypt-legacy，.NET 的 lttng-ust，musl 目标的
  libc.musl-*.so.1（`musl`），以及 `stdenv.cc.cc.lib` 的 libgcc_s。
  `autoPatchelfIgnoreMissingDeps` 只放行桌面用不到的那几个：`libnsl.so.1`（捆绑 Python 的 nis 模块）
  与 Android/musl 那组 unversioned `libc/libm/libdl/liblog.so`、`libc.musl-*.so.1`。
- **默认直连下载**：`download.jetbrains.com` 在国内 302 到 `download-cdn.clf.jetbrains.com.cn`，
  实测直连 ~37 MB/s（走 clash 代理只有几百 KB/s），所以消费方别给它套 `proxy`。
- **别用应用内的检查更新 / 自动更新**：`/nix/store` 只读，装不上；升级走 `update.sh clion-bin`
  + `nix flake update nix-pkgs`。另外 CLion 首次启动会问 license（unfree 商业软件，需自己激活）。
- **输入法 / Wayland 备注**：包内 `clion64.vmoptions` 里是 `-Dawt.toolkit.name=auto`（JBR 25 会自己选
  Wayland 或 XToolkit）。若中文输入法异常，可在 `~/.config/JetBrains/CLion2026.3/clion64.vmoptions`
  里加 `-Dawt.toolkit.name=XToolkit` 走 xwayland-satellite。
- **许可证**：unfree（JetBrains 商业许可，非自由软件）。消费方要 `nixpkgs.config.allowUnfree = true`；
  独立构建要 `NIXPKGS_ALLOW_UNFREE=1 nix build .#clion-bin --impure`。

## ironrdp-viewer-bin 备注

- **上游按包分别发 tag**：IronRDP 同一个仓库的 release tag 带包名前缀（`ironrdp-viewer-v*`、
  `ironrdp-agent-v*`、`ironrdp-activex-v*`），`releases/latest` 可能指向别的包，所以包内 URL
  直接写完整 tag；`update.sh` 也特殊处理（`Devolutions/IronRDP#<tag前缀>`），列出 releases 取
  第一条匹配前缀的正式版。`ironrdp-activex` 只有 Windows `ironrdpax.dll`，Linux 不打包；
  `ironrdp-agent` 是无头 CLI，本仓库没有收进，只保留带窗口的 `ironrdp-viewer`。
- **双架构**：按 `stdenv.hostPlatform` 选 `ironrdp-viewer-<版本>-linux-{x64,arm64}.tar.gz`，
  两份 sha256 各自钉住（与上游 `*.tar.gz.sha256` 一致）；`update.sh` 只拉 sidecar 校验和文件，
  不重新下载整个 tarball。
- **包里内容**：单裸二进制（上游 tarball 里就只有 `ironrdp-viewer`，没有 desktop / 图标 /
  许可证文本），装成 `bin/ironrdp-viewer`；不套 wrapper，保持 ELF 本体。要菜单入口得自行在
  NixOS / home-manager 里用 `makeDesktopItem`。
- **运行时依赖**：winit + softbuffer 的窗口 RDP 客户端，软件渲染，不依赖 GPU / GTK / WebKitGTK。
  DT_NEEDED 只有 `libz` / `libm` / `libasound` / `libgcc_s` / `libc`（`alsa-lib` / `zlib` /
  `stdenv.cc.cc.lib` 由 autoPatchelfHook 写进 RPATH）；运行时 dlopen 的 `libwayland-client`、
  `libxkbcommon`(-x11)、`libX11`(-xcb)、`libxcb`、`libXcursor`、`libXi` 走 `runtimeDependencies`
  写进 RPATH。
- **用法**：`ironrdp-viewer <HOSTNAME> --username <USER> --password <PASS>` 或
  `ironrdp-viewer --rdp-file ./my-server.rdp`；日志级别可用 `IRONRDP_LOG` 调整。
- **可选组件不打包**：查看器要 Wayland 或 X11 合成器；托盘 / 通知 / 原生对话框等由桌面环境提供，
  字体、音频设备与 GPU 驱动由系统提供。
- **构建基线**：上游 Linux 二进制在 Ubuntu 22.04 上构建，要求 glibc ≥ 2.35（NixOS 26.11 的
  glibc 满足）。
- **许可证**：MIT OR Apache-2.0（自由软件，非 unfree）。

## pure-clash-bin 备注

- **单架构**：上游每个 release 只发 x86_64 的 Linux deb / rpm / AppImage（Windows 另有安装版与便携版），
  没有 aarch64 资产，因此只有 `packages.x86_64-linux.pure-clash-bin`，没有 aarch64 入口。
- **包里内容**：`libexec/pure-clash/pure-clash`（Rust + GPUI 主程序，约 40MB）、
  `libexec/pure-clash/kernel/1.19.34/pc-mihomo`（随包 Mihomo 内核，静态 Go 二进制，约 62MB）、
  `libexec/pure-clash/kernel/1.19.34/{LICENSE,NOTICE.md,manifest.json}`、
  `libexec/pure-clash/geodata/{GeoSite.dat,GeoIP.dat,Country.mmdb,manifest.json,LICENSE,NOTICE.md}`、
  `bin/pure-clash`（指向 `libexec` 真实 ELF 的符号链接）、
  `share/applications/pure-clash.desktop`、`share/icons/hicolor/64x64/apps/pure-clash.png`、
  `share/licenses/pure-clash/copyright`，以及 `share/fonts/pure-clash/PureClashUIFont1.otf`
  （构建期从 Noto Sans CJK SC 可变字体切出的静态字重字体，见下一项）。
  构建时把 desktop 里裸 `Exec=pure-clash` 改成 store 绝对路径。
- **字重修正（字体偏细）**：上游 Linux 字体逻辑用 GPUI/cosmic-text 加载
  `Noto Sans CJK SC` 这类可变字体时总按 `Weight::NORMAL`（400）建字体实例，
  代码里的 `font_medium` / `font_semibold` 实际都会被压回 400，界面看起来偏细，
  且应用内没有字体设置项。构建期用 fonttools 把 Noto Sans CJK SC 切成静态字重
  （默认 500，可在消费方用 `pkgs.pure-clash-bin.override { fontWeight = 600; }` 调整），
  改名为 `PureClashUIFont1` 放进 `share/fonts/`，并把主程序里唯一一处
  `Noto Sans CJK SC` 字面量原地替换成等长的 `PureClashUIFont1`（不动 ELF 结构）。
  **消费方必须把 `pure-clash-bin` 同时加进 NixOS 的 `fonts.packages`**，
  系统 fontconfig 才会收录这个静态字体；例如：

  ```nix
  fonts.packages = [ pkgs.pure-clash-bin ];
  # 原来的 environment.systemPackages / home-manager packages 照旧
  ```

  不加入 `fonts.packages` 时应用找不到 `PureClashUIFont1`，会退回下一个候选
  `Noto Sans`（仍是可变字体、仍然偏细）。字体由构建期 `fonttools` 生成
  （只依赖 nixpkgs 的 `noto-fonts-cjk-sans`，不新增运行时依赖，也不影响系统里
  其他程序的 Noto 字体）。
- **随包资源的相对路径**：上游在 Linux 上按 `current_exe()` 的父目录找 `kernel/<版本>/pc-mihomo`
  与 `geodata/`，所以 deb 的 `/opt/pure-clash` 整棵树放进 `$out/libexec/pure-clash/`，
  `bin/pure-clash` 只是符号链接；`current_exe()` 解析到真实路径后资源仍在同级目录，不用 wrapper。
- **运行时库**：DT_NEEDED 的 `libxcb` / `libxkbcommon`(-x11) / `libgcc_s` 由 autoPatchelfHook 写进 RPATH；
  wgpu 运行时 dlopen 的 `libwayland-client` / `libwayland-egl`、`libvulkan`、`libEGL` 走
  `runtimeDependencies`；`/run/opengl-driver/lib`（Vulkan / EGL 驱动）走 `appendRunpaths`。
  随包 `pc-mihomo` 是静态 ELF，autoPatchelfHook 会跳过它，文件内容保持原样，
  与主程序里编译写入的 SHA-256 一致（Linux TUN 服务安装时会校验）。
- **数据与配置在用户目录**：Linux 上 `app.json` / `profiles/` 在 `~/.config/pure-clash`，
  geodata 缓存与 runtime 数据在 `~/.local/share/pure-clash`，日志在 `~/.local/state/pure-clash/log`，
  首次启动会把随包 Geo 数据复制到可写数据目录（Nix store 只读不影响）。
- **别用应用内的自更新**：Nix 下 store 只读，且上游按当前 exe 是否等于 `/opt/pure-clash/pure-clash`
  判断安装形态，store 路径会被认成源码 / 未知来源，只会退回浏览器下载。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **Linux TUN 是命令式安装**：首次开启 TUN 时应用会用 `pkexec` 把自己和随包内核复制到
  `/usr/libexec/pure-clash-service`、`/usr/lib/pure-clash` 并写 `/etc/systemd/system/pure-clash-service.service`
  （需系统有 polkit 与 systemd；这部分不经过 NixOS 声明式配置，卸载包也不会自动清理）。
  普通代理模式（不启用 TUN）不需要它；系统代理通过 `gsettings` / `kwriteconfig` 设置。
- **许可证**：GPL-3.0（`gpl3Only`，自由软件）。随包 Mihomo 内核与 Geo 数据同样是 GPL-3.0，
  上游在 `kernel/1.19.34/` 与 `geodata/` 里附带了 LICENSE 与 NOTICE。

## clashlite-bin 备注

- **双架构**：上游每个 release 同时发 `ClashLite-<版本>-linux-x64.deb` 与
  `ClashLite-<版本>-linux-arm64.deb`，包内按 `stdenv.hostPlatform` 选资产，两份 sha256
  各自钉住（与上游 `SHA256SUMS.txt` 一致）；`update.sh` 会一起重算。
- **包里内容**：`libexec/clashlite/` 下是 deb 的整个 `/opt/clashlite` 树：
  `clashlite`（Rust + NSH/GTK4 主程序，约 20MB）、`concord`（随包 Concord 内核，约 39MB，
  GPL-3.0-or-later）、`GeoSite.dat`、`Country.mmdb`、`assets/fonts/MiSansVF.ttf`、
  `icon.png` 与 LICENSE / NOTICE；`bin/clashlite` 是包装器（不是 ELF），
  `share/applications/clashlite.desktop`、`share/icons/hicolor/*`、
  `share/metainfo/io.github.clashlite.clashlite.appdata.xml` 与 `share/doc/clashlite/`。
  构建时把 desktop 里 Debian 的 `Exec=/usr/bin/clashlite` 改成 store 绝对路径。
- **资源按 current_exe 同级查找**：上游 Linux 在 `current_exe()` 的父目录找 `concord`、
  `GeoSite.dat`、`Country.mmdb`（与 `assets/fonts/`），所以真实 ELF 与它们一起放进
  `libexec/clashlite/`；`/proc/self/exe` 解析到真实路径后仍能找齐资源，不用 wrapper 的
  LD_LIBRARY_PATH。
- **为什么只手动包 bin/clashlite**：`wrapGAppsHook4` 会递归包住 `$out/libexec` 下所有可执行文件，
  把 `concord` 也换成 shell 包装脚本；主程序启动内核前会按编译进去的 SHA-256 校验 `concord`，
  被包装后校验会失败。因此设了 `dontWrapGApps = true`，只在 `postFixup` 用 `makeWrapper`
  包 `bin/clashlite`，给它补上 GTK4 的 GSettings schema / gdk-pixbuf / GIO 环境，并把
  `curl`、`gsettings`（glib）、`secret-tool`（libsecret）前置到 PATH（订阅下载、检查更新、
  GNOME 系统代理、加密保存订阅链接用；上游 deb 假设这些命令由 Debian 基础系统提供）。
- **concord 被 autoPatchelf 改写后同步改写主程序内嵌哈希**：上游主程序启动内核前会用
  `verify_core` 把 `concord` 的 SHA-256 与编译进主程序的 `CONCORD_SHA256` 比对；而
  autoPatchelf 必须把 `concord` 的 interpreter 从写死的 `/lib64/ld-linux-x86-64.so.2`
  改到 nixpkgs 的 glibc，并给 `libstdc++` / `libgcc_s` 补上 RUNPATH，文件哈希会变。
  构建时在 installPhase 先记录上游原始哈希，autoPatchelf 之后在 postFixupHooks 里把
  主程序里的 64 字节哈希字面量原地替换成 patched concord 的哈希，所以校验仍能通过
  （随包 `Concord-NOTICE.txt` 里的 SHA-256 仍是上游原始资产的哈希）。
- **运行时库**：DT_NEEDED 的 `libgtk-4` / `libgraphene-1.0` / `libpango(-cairo/-ft2)` /
  `libcairo` / `libharfbuzz` / `libfontconfig` / `libglib` / `libgobject` / `libgio` /
  `libgcc_s`，以及 `concord` 的 `libstdc++` / `libgcc_s`，都由 autoPatchelfHook 写进 RPATH；
  不用 wrapper 的 LD_LIBRARY_PATH。
- **TUN 在 NixOS 上不可用（UI 里授权会失败）**：上游 Linux TUN 授权从 `/usr/bin/pkexec`
  或 `/bin/pkexec` 调 root shell，把随包 `concord` 复制到硬编码的
  `/usr/local/lib/clashlite/concord`，再 `chown 0:<用户组>`、`chmod 750`、
  `setcap cap_net_admin=ep`。NixOS 没有 `/usr/bin/pkexec`（polkit 的 pkexec 在
  `/run/wrappers/bin/`），也没有可写的 `/usr/local` 布局，所以应用内 TUN 授权在这个包里用不了；
  普通代理模式（本地混合端口 + 系统代理）不受影响。
- **系统代理**：GNOME 走 `gsettings`（已在包装器的 PATH 里）；KDE 走 `kwriteconfig6/5` /
  `kreadconfig6/5` 与 `dbus-send`（由 KDE 桌面自身提供，本包不打包，非 KDE 环境不可用）。
- **别用应用内自更新 / 安装更新**：Nix 下 store 只读；应用内更新下载 deb/rpm 后依赖
  `/usr/bin/pkexec` 与 `dpkg`/`rpm` 安装，NixOS 上装不上。升级走 `update.sh` +
  `nix flake update nix-pkgs`。
- **登录自启会在升级后失效，需要重新开关一次**：NSH 的「Launch at login」写
  `~/.config/autostart/app.clashlite.desktop`，其中 `Exec` / `TryExec` 是当前真实 ELF 的
  store 绝对路径（`.../libexec/clashlite/clashlite`）；包升级后 store 路径变化，旧条目会被
  认成「未启用」，需要在设置里重新开关一次。该自启条目直接启动真实 ELF，不经过包装器，
  所以拿不到上面 PATH / GSettings schema 环境（一般启动不受影响；若自启时异常，可删掉该文件、
  在桌面环境里改为启动 `bin/clashlite` 包装器）。
- **可选组件不打包**：KDE 系统代理所需的 kwriteconfig / kreadconfig / dbus-send、打开外链/目录的
  `xdg-utils`、原生文件对话框的 `xdg-desktop-portal`、通知守护进程、字体（系统 fontconfig；
  包内只带 Windows 用的 MiSans 子集）、GPU 驱动都由系统提供；GNOME 托盘图标需要
  AppIndicator 扩展（上游提示）。
- **许可证**：主程序 PolyForm Noncommercial 1.0.0（非自由软件，源可用但限制商用），
  nixpkgs 没有对应 license 条目，本包按 `unfree` 处理——消费方要
  `nixpkgs.config.allowUnfree = true`，独立构建要
  `NIXPKGS_ALLOW_UNFREE=1 nix build .#clashlite-bin --impure`。随包 Concord 内核是
  GPL-3.0-or-later。

## skwir-bin 备注

- **双架构、取完整 tarball**：上游每个 release 同时发 x86_64 与 aarch64 的
  `skwir-<版本>-linux-<arch>.tar.zst`，它就是 AppImage 里那棵 `usr/` 树（并额外带
  `skwird`），包含 `skwir` / `skw` 主程序、全部 helper（`lib/skwir/skwir-*-worker`）、
  随包库（FFmpeg / GStreamer / PDFium / Poppler / MuPDF / DjVuLibre / libheif 等）、
  字体、desktop / metainfo / portal 定义，相当于上游 `skwir` / `skwir-full` tier 的合集，
  不装拆分的 deb / Arch 子包。
- **布局**：tarball 的 `usr/` 平铺进 `$out`（`bin/`、`lib/`、`share/`）；原树的相对布局
  （`bin/skwir` 的 `$ORIGIN:$ORIGIN/../lib`，worker 的 `$ORIGIN:$ORIGIN/..`）保持不变，
  `autoPatchelfHook` 打开 `--preserve-origin`，随包库仍从自己的树里找。
- **宿主 ABI 库走 nixpkgs**：上游 AppImage 构建时明确不打包 libGL / libEGL / libdrm /
  libgbm / libX11 / libxcb / libasound / fontconfig / freetype / libstdc++ / glibc 等
  （要与宿主驱动、字体缓存和 glibc 匹配），这里由 `buildInputs` 提供；winit / wgpu 运行时
  dlopen 的 X11 / Wayland 库写进 `runtimeDependencies`（RPATH），不靠 wrapper 的
  `LD_LIBRARY_PATH`。
- **删掉随包的 libvulkan.so.1**：tarball 里的旧 loader 找不到 NixOS 的
  `/run/opengl-driver/share/vulkan/icd.d`；构建时删掉它，`autoPatchelfHook` 会把 wgpu
  dlopen 的 `libvulkan.so.1` 链到 nixpkgs 的 `vulkan-loader`（上游自己的 Nix 包也是这么做的）。
  显卡驱动仍由系统的 `hardware.graphics` 提供。
- **GVfs / `gio`（smb:// 等远程位置）**：`skwir` 的 remote 插件先在自己 PATH 里找 `gio`
  才会启用 GVfs 连接器（`find_program("gio")`）；找不到就一路落到 fstab，报
  「/etc/fstab 中没有指向它且您可以挂载的条目」。NixOS 的 `services.gvfs` 只提供
  gvfs 守护进程与 D-Bus 激活文件，不把 `glib` 的 `bin` 放进 PATH，所以 `bin/skwir`
  用 `wrapProgram` 把 nixpkgs 的 `glib`（`gio`）前置到 PATH（wrapper 保留 argv0，见下）；
  远程后端仍需系统开启 `services.gvfs.enable`（smb 支持已编进 nixpkgs gvfs），
  sshfs / rclone / kio-fuse / kmtpd 等其它连接器由用户按需安装。
- **`skw` 与 portal**：`bin/skw` 是指向 `bin/skwir`（shell wrapper）的软链，wrapper 用
  `exec -a "$0"` 保留调用名（按 argv[0] 走 `skwir view`）；
  desktop 的 `Exec=skwir` 与 portal service 的 `/usr/bin/skwir` 在构建时改成 store 绝对路径。
- **SMB 地址里的 share 名要写小写**：GVfs 的 SMB URI 映射会把 server 和 share 名转成小写
  （`gvfs` 的 `smb://host/Users` 挂出来桥接文件夹是 `smb-share:...,share=users,...`），
  而 skwir 0.11.0 判断「server 的路径在挂载之下」时按大小写敏感比较；地址里写 `Users/...`
  会匹配不上 `/users/`，结果打开的是共享根目录而不是所配的子路径。把地址里的 share 名
  写成小写（如 `smb://lsf@host:4415/users/lsf/Documents/...`）即可直接打开该路径。
- **随包 `skwird`**：tarball 里带了文件索引服务 `skwird`（`bin/skwird`），按需自行启动；
  skwir 的完整搜索功能会用到它。
- **上游 Nix 包**：上游仓库自带 `tools/package/nix/package.nix`（从源码编译、只装
  `base` / `skwir` / `full` tier），本仓库按既有约定只收预编译包，故未采用。
- **许可证**：主体 Apache-2.0，随包组件另含 LGPL-2.1-only（ogeom）、
  LGPL-3.0-or-later（libheif）、GPL-3.0-only（DjVuLibre / Poppler）、
  AGPL-3.0-or-later（MuPDF），与上游 Nix 包的 license 列表一致，均为自由软件。

## scoria-bin 备注

- **单架构**：上游每个 release 的 Linux 资产只有 x86_64 的
  `scoria-<版本>-x86_64-unknown-linux-gnu.tar.gz`（另有同内容、无版本号的
  `scoria-linux-x86_64.tar.gz` 别名，包里取带版本号的稳定 URL），
  没有 aarch64 Linux 资产（macOS 是 aarch64-apple-darwin，与 NixOS 无关），
  因此只有 `packages.x86_64-linux.scoria-bin`，没有 aarch64 入口。
- **包里内容**：`bin/scoria`（Rust + GPUI 主程序，约 100MB，已 strip）、
  `share/applications/scoria.desktop`、`share/icons/hicolor/{16…512,scalable}/apps/scoria.{png,svg}`、
  `share/licenses/scoria/LICENSE`。tarball 里的 `install.sh` / `README.md` 不进包
  （NixOS 上安装由 desktop / icons 的常规布局承担）；构建时把 desktop 里裸
  `Exec=scoria %u` 改成 store 绝对路径（`%u` 参数原样保留：vault 文件夹、
  vault 里的单个文件、`scoria://` URI 三种入口都可用），`Icon=scoria`、
  `StartupWMClass=scoria` 与 `MimeType=inode/directory;text/markdown;x-scheme-handler/scoria`
  原样保留，文件关联与 URI scheme 的默认应用由用户用 `xdg-mime` 自选。
- **运行时库**：DT_NEEDED 的 `libxkbcommon`(-x11) / `libxcb`（GPUI 的 X11 后端建在
  XCB 上，不经过 libX11）/ `libasound`（录音与播放走 ALSA）/ `libgcc_s` 由
  autoPatchelfHook 写进 RPATH；blade-graphics / GPUI 运行时 dlopen 的
  `libwayland-client` / `libwayland-egl`、`libEGL`、`libvulkan` 走 `runtimeDependencies`；
  `/run/opengl-driver/lib`（Vulkan / EGL 驱动）走 `appendRunpaths`。
- **字体不需要 fontconfig 库**：上游用 fontdb 直读 `/etc/fonts` 的 fontconfig
  配置（不 dlopen libfontconfig），NixOS 的 `fonts.fontconfig` 默认开启即可发现
  系统字体；KaTeX / IBM Plex 等随二进制内嵌。
- **外部命令前置进 PATH**：vault 的 Git 同步（`scoria-git:status / diff / commit /
  pull / push / sync` 命令组，上游 `crates/scoria/src/workspace/vault_git.rs`
  子进程调 `git`）与「用默认应用打开 / 下载附件」（`xdg-open`）都靠外部命令，
  NixOS 的登录 PATH 不一定有，所以 `bin/scoria` 用 `wrapProgram` 把 nixpkgs 的
  `git` 与 `xdg-utils` 前置到 PATH；通知走 notify-rust 的纯 Rust zbus
  （D-Bus 会话总线），不需要外部命令。
- **数据都在用户目录**：vault 本体与 `.obsidian` / `.workspace.json` 等在
  vault 目录里，应用自身配置在 `~/.config/scoria`（首次启动自动创建），
  Nix store 只读不影响。
- **别用应用内的检查更新**：Nix 下 store 只读，应用没法自装。升级走 `update.sh`
  + `nix flake update nix-pkgs`。
- **许可证**：MIT（自由软件），随包只附上游 LICENSE，无随包第三方二进制。

## opensidian-bin 备注

- **双架构**：上游每个 release 同时发 `opensidian-<版本>-x86_64.deb` 与
  `opensidian-<版本>-aarch64.deb`（注意资产名用的是 x86_64 / aarch64 而不是 amd64 / arm64；
  另有 rpm / AppImage / Flatpak，本仓库取 FHS 布局的 deb，deb 装的就是与 AppImage
  字节一致的同一份二进制），包内按 `stdenv.hostPlatform` 选资产，两份 sha256 各自钉住
  （与上游 release 的 SHA256SUMS / GitHub API digest 一致）；`update.sh` 会一起重算。
- **包里内容**：`bin/opensidian`（Tauri 2 主程序，约 50MB，UI 资源已内嵌；实际 ELF 是
  `wrapGAppsHook3` 包装后的 `bin/.opensidian-wrapped`）、
  `share/applications/com.madewithtea.opensidian.desktop`、
  `share/metainfo/com.madewithtea.opensidian.metainfo.xml`、hicolor 48–512 png + svg 图标。
  构建时把 desktop 里裸的 `Exec=opensidian` 改成 store 绝对路径
  （`Icon` / `StartupWMClass` / `Categories` 原样保留）。
- **glibc ≥ 2.43**：上游在 Ubuntu 26 上构建，二进制符号要求 `GLIBC_2.43`（deb control 里
  写的 `libc6 >= 2.39` 低报了）。本仓库 flake 钉的 nixos-26.11 是 glibc 2.44、消费方
  `follows = "nixpkgs"` 同源时没问题；但**拿老 nixpkgs（glibc < 2.43，如 25.11）挂这个
  overlay 会在运行时报符号缺失**，务必确认消费方 nixpkgs 的 glibc 版本。
- **运行时库与 wrapper**：DT_NEEDED 的 `libgtk-3` / `libgdk-3` / `libgdk_pixbuf` /
  `libpango(-cairo)` / `libcairo`（aarch64 还有一条 `libcairo-gobject`，同由 cairo 提供） /
  `libglib` / `libgobject` / `libgio` / `libdbus-1` / `libwebkit2gtk-4.1` /
  `libjavascriptcoregtk-4.1` / `libsoup-3` / `libgcc_s` 由 autoPatchelfHook 写进 RPATH
  （本包 DT_NEEDED 没有 `libwayland-client`，与 openidea 不同，wayland 由 webkitgtk 传递；
  无托盘、无 appindicator，不放 libayatana-appindicator）；
  GSettings schema、gdk-pixbuf loader、GIO 模块与 GStreamer 插件路径由 `wrapGAppsHook3`
  生成的包装器补齐（`bin/opensidian` 是包装器，实际 ELF 是 `bin/.opensidian-wrapped`）。
- **音视频（录音回放 WebM/Opus）**：上游 deb 的 Depends 里有 `gstreamer1.0-plugins-good`，
  包内带 `gst-plugins-base` + gstreamer；若回放异常，可在系统里加装 nixpkgs 的
  `gst-plugins-good`（写进 wrapper 的插件路径）。
- **别用应用内的检查更新 / 自动更新**：Nix 下 store 只读、也没有它期望的 dpkg / rpm
  安装布局，应用内自更新装不上。升级走 `update.sh` + `nix flake update nix-pkgs`。
- **可选组件不打包**：Agent（AI 聊天）要用户自备模型的网络访问，社区插件的系统级依赖
  由插件自身决定；原生文件对话框要 `xdg-desktop-portal`，字体由系统 fontconfig 提供。
  Templater 明确不支持用户脚本与系统命令，无外部命令需求。
- **许可证**：GPL-3.0-or-later（自由软件，非 unfree；deb 的 copyright 文件明示）。

## 加一个包

1. 在 `pkgs/<包名>.nix` 写包定义（AUR / Arch 官方仓库的 PKGBUILD 是最好的参考：源地址、sha256、
   `depends` 直接对应 `src` 与 `buildInputs`）。
2. 在 `flake.nix` 的 `overlays.default` 里加一行；`packages.x86_64-linux`（有 aarch64 资产时再加
   `packages.aarch64-linux`）各加一行。
3. `nix build .#<包名>` 验证，提交。

## 更新版本

Nix 的构建必须知道固定的 `sha256`，所以不存在「构建时自己抓最新版」——
版本号永远钉在这里的文件里，但不需要手算：

```bash
./update.sh                                    # 自动查全部包的最新 release、重算 sha256
./update.sh navop-bin                          # 只更新其中一个（navop / lamco-rdp-server / shotori / transom / kuku-remote-lite / openidea / plinth / apifox / clion / ironrdp-viewer / clashlite / skwir / opensidian 会更新两个架构的 sha256）
https_proxy=http://127.0.0.1:7897 ./update.sh  # 直连 GitHub 不通时
git diff && nix build .#navop-bin              # 验证后提交
```

`clion-bin` 在校验和上的特例：版本号取自 `data.services.jetbrains.com`（该产品的 release 接口，
不是 GitHub tag），且资产旁的 `*.tar.gz.sha256` 就是校验和，所以 `pkg_assets` 给第三列填了
校验和文件 URL、`update_one` 只取那个文件（不下载 2.1GB 的 tarball 本体），其余包照旧全量下载算哈希。
`ironrdp-viewer-bin` 也用同样的 sidecar 校验和（无需下载整包）；
它的版本号则是列出 `Devolutions/IronRDP` 的 releases 按 tag 前缀过滤取得。
`apifox-bin` 也不在 GitHub：版本号取自 AUR 的 `apifox-bin`（上游只有 latest.zip、没有 release 接口），
资产无版本号，两个架构分别下载重新算 sha256；若官网下载触发验证码，见上面的 apifox-bin 备注。

消费方（`nixos-config`）拿到新版只需 `nix flake update nix-pkgs`。
